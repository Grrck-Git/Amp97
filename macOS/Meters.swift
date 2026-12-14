import Foundation

#if canImport(Accelerate)
  import Accelerate
#endif

enum MeterMode: String, CaseIterable {
  case simulated = "Simulated"
  case spectrum = "Live spectrum"
  case scope = "Live oscilloscope"
  case off = "Off"
  var live: Bool { self == .spectrum || self == .scope }

  func shouldCapture(visible: Bool, remote: Bool, display: Bool) -> Bool {
    live && visible && (remote || display)
  }
}

struct MeterFrame: Equatable {
  var bars = [Int](repeating: 0, count: 31)
  var trace = [Float](repeating: 0, count: 248)
  static let silent = MeterFrame()
}

// One instance per stream. All work stays on the serial sample queue.
final class Analyzer {
  static let count = 2048
  private let window = (0..<count).map { Float(0.5 - 0.5 * cos(2 * Double.pi * Double($0) / 2047)) }
  private let edges = (0...31).map { i in
    max(1, Int((35 * pow(18000.0 / 35, Double(i) / 31) * 2048 / 48000).rounded()))
  }
  private var real = [Float](repeating: 0, count: count)
  private var imag = [Float](repeating: 0, count: count)
  #if canImport(Accelerate)
    private let plan = vDSP_create_fftsetup(11, FFTRadix(kFFTRadix2))
    deinit { if let plan { vDSP_destroy_fftsetup(plan) } }
  #endif

  func process(_ samples: [Float]) -> MeterFrame {
    guard samples.count == Self.count else { return .silent }
    var result = MeterFrame()
    var peak: Float = 0
    for i in samples.indices {
      let v = samples[i].isFinite ? min(1, max(-1, samples[i])) : 0
      peak = max(peak, abs(v))
      real[i] = v * window[i]
      imag[i] = 0
    }
    if peak < 0.0001 { return .silent }
    let start = (0..<511).first { samples[$0] <= 0 && samples[$0 + 1] > 0 } ?? 0
    for i in result.trace.indices {
      let v = samples[start + 2 * i]
      result.trace[i] = v.isFinite ? min(1, max(-1, v / max(0.15, peak))) : 0
    }
    #if canImport(Accelerate)
      guard let plan else { return result }
      real.withUnsafeMutableBufferPointer { r in
        imag.withUnsafeMutableBufferPointer { im in
          var split = DSPSplitComplex(realp: r.baseAddress!, imagp: im.baseAddress!)
          vDSP_fft_zip(plan, &split, 1, 11, FFTDirection(FFT_FORWARD))
        }
      }
    #else
      // Reference transform for tests on platforms without Apple's Accelerate.
      let input = real
      for k in 1..<edges.last! {
        var a = 0.0
        var b = 0.0
        for n in input.indices {
          let angle = -2 * Double.pi * Double(n * k) / Double(Self.count)
          a += Double(input[n]) * cos(angle)
          b += Double(input[n]) * sin(angle)
        }
        real[k] = Float(a)
        imag[k] = Float(b)
      }
    #endif
    for i in result.bars.indices {
      var power: Float = 0
      for k in edges[i]..<max(edges[i] + 1, edges[i + 1]) {
        power = max(power, real[k] * real[k] + imag[k] * imag[k])
      }
      let amplitude = sqrt(power) * 4 / Float(Self.count)
      let db = 20 * log10(max(0.000001, amplitude))
      result.bars[i] = min(15, max(0, Int(((db + 64) / 4).rounded())))
    }
    return result
  }
}
