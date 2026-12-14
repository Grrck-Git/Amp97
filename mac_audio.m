// ScreenCaptureKit audio only. The worker reads the newest 2048 mono samples.
#import <Foundation/Foundation.h>
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <CoreMedia/CoreMedia.h>
#import <AudioToolbox/AudioToolbox.h>
#include <stdint.h>
#include <string.h>
#include <math.h>

enum { Frames = 2048 };

@interface AmpMeter : NSObject <SCStreamOutput, SCStreamDelegate> {
@public
    float samples[Frames];
    BOOL fresh, closed;
    int status;
    SCStream *stream;
}
- (void)begin;
@end

@implementation AmpMeter
- (void)begin {
    [SCShareableContent getShareableContentExcludingDesktopWindows:YES
        onScreenWindowsOnly:YES completionHandler:^(SCShareableContent *content, NSError *error) {
        @synchronized(self) {
            if (self->closed) return;
            SCDisplay *display = content.displays.firstObject;
            if (error || !display) {
                self->status = -1;
                return;
            }
            SCContentFilter *filter = [[SCContentFilter alloc]
                initWithDisplay:display excludingWindows:@[]];
            SCStreamConfiguration *config = [SCStreamConfiguration new];
            config.capturesAudio = YES;
            config.excludesCurrentProcessAudio = YES;
            config.sampleRate = 48000;
            config.channelCount = 1;
            config.width = config.height = 2;
            config.minimumFrameInterval = CMTimeMake(1, 1);
            self->stream = [[SCStream alloc] initWithFilter:filter configuration:config delegate:self];
            dispatch_queue_t queue = dispatch_queue_create("co.garrick.amp97.audio", DISPATCH_QUEUE_SERIAL);
            if (![self->stream addStreamOutput:self type:SCStreamOutputTypeAudio
                    sampleHandlerQueue:queue error:NULL]) {
                self->status = -2;
                return;
            }
            [self->stream startCaptureWithCompletionHandler:^(NSError *failure) {
                @synchronized(self) {
                    if (self->closed) {
                        if (!failure) [self->stream stopCaptureWithCompletionHandler:nil];
                        self->stream = nil;
                    }
                    else if (failure) self->status = -2;
                    else if (!self->status) self->status = 1;
                }
            }];
        }
    }];
}

- (void)stream:(SCStream *)sender didStopWithError:(NSError *)error {
    @synchronized(self) { status = -2; }
}

- (void)stream:(SCStream *)sender didOutputSampleBuffer:(CMSampleBufferRef)buffer
        ofType:(SCStreamOutputType)type {
    if (type != SCStreamOutputTypeAudio || !CMSampleBufferDataIsReady(buffer)) return;
    CMItemCount count = CMSampleBufferGetNumSamples(buffer);
    if (count <= 0) return;
    const AudioStreamBasicDescription *fmt = CMAudioFormatDescriptionGetStreamBasicDescription(
        CMSampleBufferGetFormatDescription(buffer));
    if (!fmt || fmt->mFormatID != kAudioFormatLinearPCM ||
        !(fmt->mFormatFlags & kAudioFormatFlagIsFloat) || fmt->mBitsPerChannel != 32 ||
        fmt->mChannelsPerFrame != 1 || fmt->mSampleRate != 48000) {
        @synchronized(self) { status = -3; }
        return;
    }
    int n = (int)MIN(count, Frames);
    float block[Frames];
    AudioBufferList list = { .mNumberBuffers = 1,
        .mBuffers = {{1, (UInt32)(n * sizeof(float)), block}} };
    if (CMSampleBufferCopyPCMDataIntoAudioBufferList(buffer, (int)(count-n), n, &list)) {
        @synchronized(self) { status = -3; }
        return;
    }
    @synchronized(self) {
        if (closed) return;
        memmove(samples, samples+n, (Frames-n)*sizeof(float));
        memcpy(samples+Frames-n, block, n*sizeof(float));
        fresh = YES;
    }
}
@end

void *amp_start(void) {
    @autoreleasepool {
        AmpMeter *meter = [AmpMeter new];
        [meter begin];
        return (__bridge_retained void *)meter;
    }
}

int amp_read(void *handle, int16_t *out) {
    AmpMeter *meter = (__bridge AmpMeter *)handle;
    @synchronized(meter) {
        if (meter->status <= 0) return meter->status;
        if (!meter->fresh) return 1;
        for (int i = 0; i < Frames; ++i)
            out[i] = (int16_t)(32767 * fmaxf(-1, fminf(1, meter->samples[i])));
        meter->fresh = NO;
        return 2;
    }
}

void amp_stop(void *handle) {
    @autoreleasepool {
        AmpMeter *meter = (__bridge_transfer AmpMeter *)handle;
        @synchronized(meter) {
            meter->closed = YES;
            if (meter->status != 0) {
                [meter->stream stopCaptureWithCompletionHandler:nil];
                meter->stream = nil;
            }
        }
    }
}
