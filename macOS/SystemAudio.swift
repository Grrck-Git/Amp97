import AppKit
import CoreMedia
import ScreenCaptureKit

// Only the audio output is attached. No microphone or screen frame callbacks.
private final class AudioSink: NSObject, SCStreamOutput, SCStreamDelegate {
  let queue = DispatchQueue(label: "co.garrick.amp97.meters", qos: .utility)
  private let analyzer = Analyzer()
  private var samples = [Float](repeating: 0, count: Analyzer.count)
  private var nextFrame: TimeInterval = 0
  private var badFormat = false
  let deliver: (MeterFrame) -> Void
  let failed: (String) -> Void

  init(deliver: @escaping (MeterFrame) -> Void, failed: @escaping (String) -> Void) {
    self.deliver = deliver
    self.failed = failed
    super.init()
  }

  func stream(_ stream: SCStream, didStopWithError error: Error) {
    failed(error.localizedDescription)
  }

  func stream(
    _ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType
  ) {
    guard type == .audio, !badFormat else { return }
    let n = amp_append_pcm(buffer, &samples, Int32(Analyzer.count))
    if n < 0 {
      badFormat = true
      failed("Unexpected audio format. Try selecting the live mode again.")
      return
    }
    let now = ProcessInfo.processInfo.systemUptime
    guard n > 0, now >= nextFrame else { return }
    nextFrame = now + 0.05
    deliver(analyzer.process(samples))
  }
}

@MainActor
final class SystemAudio {
  private var stream: SCStream?
  private var sink: AudioSink?
  private var changing = false
  private var wanted = false
  private var generation = 0
  private var lastSample: TimeInterval = 0
  private(set) var frame = MeterFrame.silent
  var onFrame: (@MainActor () -> Void)?
  var onFailure: (@MainActor (String) -> Void)?

  func request(_ active: Bool) {
    if active != wanted {
      wanted = active
      if !active { frame = .silent }
      reconcile()
    }
    if active && frame != .silent && ProcessInfo.processInfo.systemUptime - lastSample > 0.24 {
      frame = .silent
      onFrame?()
    }
  }

  private func fail(_ message: String, id: Int) {
    guard generation == id && wanted else { return }
    request(false)
    onFailure?(message)
  }

  // Serialize starts and stops, including a close during the permission prompt.
  private func reconcile() {
    guard !changing, wanted != (stream != nil) else { return }
    changing = true
    generation += 1
    let id = generation
    Task { @MainActor in
      defer {
        changing = false
        reconcile()
      }
      if let current = stream {
        try? await current.stopCapture()
        stream = nil
        sink = nil
        return
      }
      do {
        let content = try await SCShareableContent.excludingDesktopWindows(
          true, onScreenWindowsOnly: true)
        guard wanted else { return }
        guard let display = content.displays.first else {
          fail("No display available for system audio.", id: id)
          return
        }
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let config = SCStreamConfiguration()
        config.capturesAudio = true
        config.excludesCurrentProcessAudio = true
        config.sampleRate = 48000
        config.channelCount = 1
        config.width = 2
        config.height = 2
        config.minimumFrameInterval = CMTime(value: 1, timescale: 1)
        let output = AudioSink(
          deliver: { [weak self] next in
            DispatchQueue.main.async {
              guard let self, self.wanted, self.generation == id else { return }
              self.lastSample = ProcessInfo.processInfo.systemUptime
              if next != self.frame {
                self.frame = next
                self.onFrame?()
              }
            }
          },
          failed: { [weak self] message in
            DispatchQueue.main.async { self?.fail(message, id: id) }
          })
        let next = SCStream(filter: filter, configuration: config, delegate: output)
        try next.addStreamOutput(output, type: .audio, sampleHandlerQueue: output.queue)
        try await next.startCapture()
        sink = output
        stream = next
      } catch {
        fail(error.localizedDescription, id: id)
      }
    }
  }
}

@MainActor
func drawScope(_ trace: [Float], in rect: CGRect, colors: [NSColor]) {
  guard !colors.isEmpty else { return }
  let paths = colors.map { _ in NSBezierPath() }
  var previous: CGPoint?
  for x in 0..<Int(rect.width) {
    let value = CGFloat(trace[x * (trace.count - 1) / (Int(rect.width) - 1)])
    let point = CGPoint(
      x: rect.minX + CGFloat(x) + 0.5, y: rect.midY - value * (rect.height / 2 - 1))
    if let previous {
      let path = paths[Int((abs(value) * CGFloat(colors.count - 1)).rounded())]
      path.move(to: previous)
      path.line(to: point)
    }
    previous = point
  }
  for (path, color) in zip(paths, colors) {
    color.setStroke()
    path.lineWidth = 1
    path.stroke()
  }
}
