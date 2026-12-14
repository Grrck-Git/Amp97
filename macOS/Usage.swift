import Foundation

struct UsageSample {
  let time: Double
  let cpu: Double
  let helpers: Double

  func percent(since old: UsageSample?, helpers child: Bool) -> String {
    guard let old, time > old.time else { return "Sampling…" }
    let before = child ? old.helpers : old.cpu
    let after = child ? helpers : cpu
    guard before >= 0, after >= before else { return "Unavailable" }
    return String(format: "%.1f%%", 100 * (after - before) / (time - old.time))
  }
}
