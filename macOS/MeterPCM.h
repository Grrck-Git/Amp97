#pragma once
#include <CoreMedia/CoreMedia.h>
#include <AudioToolbox/AudioToolbox.h>
#include <string.h>

// ScreenCaptureKit is configured for 48 kHz mono Float32. Copy only the
// newest samples into a fixed window and retain no CMSampleBuffers.
static inline int amp_append_pcm(CMSampleBufferRef sample, float *window, int capacity) {
    CMItemCount frames = CMSampleBufferGetNumSamples(sample);
    if (frames <= 0 || !CMSampleBufferDataIsReady(sample)) return 0;
    CMFormatDescriptionRef desc = CMSampleBufferGetFormatDescription(sample);
    const AudioStreamBasicDescription *fmt = desc ? CMAudioFormatDescriptionGetStreamBasicDescription(desc) : NULL;
    if (!fmt || fmt->mFormatID != kAudioFormatLinearPCM ||
        !(fmt->mFormatFlags & kAudioFormatFlagIsFloat) ||
        fmt->mBitsPerChannel != 32 || fmt->mChannelsPerFrame != 1 ||
        fmt->mSampleRate != 48000 || frames > INT32_MAX) return -1;
    int n = frames > capacity ? capacity : (int)frames;
    memmove(window, window+n, (capacity-n)*sizeof(float));
    AudioBufferList list = {.mNumberBuffers = 1,
        .mBuffers = {{1, (UInt32)(n*sizeof(float)), window+capacity-n}}};
    return CMSampleBufferCopyPCMDataIntoAudioBufferList(sample, (int)frames-n, n, &list) == 0 ? n : -1;
}
