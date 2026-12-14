import Foundation

// All distances are screen points. AppKit's screen y axis points upward.
enum Dock {
  static let scales: [CGFloat] = [1, 1.5, 2, 2.5, 3, 3.5, 4]

  static func size(_ scale: CGFloat, _ shaded: Bool) -> CGSize {
    CGSize(width: (275 * scale).rounded(), height: (shaded ? 14 : 116) * scale)
  }

  static func attached(_ a: CGRect, _ b: CGRect) -> Bool {
    let horizontal = a.maxX == b.minX || b.maxX == a.minX
    let vertical = a.maxY == b.minY || b.maxY == a.minY
    return (horizontal && max(a.minY, b.minY) < min(a.maxY, b.maxY))
      || (vertical && max(a.minX, b.minX) < min(a.maxX, b.maxX))
  }

  static func group(_ root: Int, _ frames: [CGRect], _ visible: Set<Int>) -> Set<Int> {
    var members: Set<Int> = [root]
    var todo = [root]
    while let i = todo.popLast() {
      for j in visible.subtracting(members) where attached(frames[i], frames[j]) {
        members.insert(j)
        todo.append(j)
      }
    }
    return members
  }

  static func snap(_ moving: [CGRect], to fixed: [CGRect], in screen: CGRect) -> CGPoint {
    var xs: [CGFloat] = []
    var ys: [CGFloat] = []
    for a in moving {
      xs += [screen.minX - a.minX, screen.maxX - a.maxX]
      ys += [screen.minY - a.minY, screen.maxY - a.maxY]
      for b in fixed where a.insetBy(dx: -13, dy: -13).intersects(b) {
        xs += [b.minX - a.maxX, b.maxX - a.minX, b.minX - a.minX, b.maxX - a.maxX]
        ys += [b.minY - a.maxY, b.maxY - a.minY, b.minY - a.minY, b.maxY - a.maxY]
      }
    }
    func nearest(_ values: [CGFloat]) -> CGFloat {
      values.filter { abs($0) <= 12 }.min { abs($0) < abs($1) } ?? 0
    }
    return CGPoint(x: nearest(xs), y: nearest(ys))
  }

  // Keep each group's first panel anchored at its upper left. Reconstruct
  // shared edges from the original frames before applying any new sizes.
  static func reflow(_ old: [CGRect], sizes: [CGSize]) -> [CGRect] {
    var frames = old.indices.map { i in
      CGRect(
        x: old[i].minX, y: old[i].maxY - sizes[i].height,
        width: sizes[i].width, height: sizes[i].height)
    }
    var placed = Set<Int>()
    for root in old.indices where !placed.contains(root) {
      placed.insert(root)
      var todo = [root]
      while let i = todo.popLast() {
        let a = old[i]
        let next = frames[i]
        let ratio = next.width / a.width
        for j in old.indices where !placed.contains(j) && attached(a, old[j]) {
          let b = old[j]
          let size = sizes[j]
          var x = next.minX + ((b.minX - a.minX) * ratio).rounded()
          var top = next.maxY + ((b.maxY - a.maxY) * ratio).rounded()
          if b.minX == a.maxX { x = next.maxX }
          if b.maxX == a.minX { x = next.minX - size.width }
          if b.maxY == a.minY {
            top = next.minY
          } else if b.minY == a.maxY {
            top = next.maxY + size.height
          } else if b.minY == a.minY && b.maxY != a.maxY {
            top = next.minY + size.height
          }
          frames[j].origin = CGPoint(x: x, y: top - size.height)
          placed.insert(j)
          todo.append(j)
        }
      }
    }
    return frames
  }

  // Shift a resized group as one unit if it still fits on its display.
  static func fit(_ frames: [CGRect], screens: [CGRect]) -> [CGRect] {
    var result = frames
    var remaining = Set(frames.indices)
    while let i = remaining.min() {
      let members = group(i, frames, remaining)
      remaining.subtract(members)
      let bounds = members.reduce(CGRect.null) { $0.union(frames[$1]) }
      if screens.contains(where: { $0.contains(bounds) }) { continue }
      guard
        let area = screens.max(by: {
          let a = $0.intersection(bounds)
          let b = $1.intersection(bounds)
          return a.width * a.height < b.width * b.height
        }), area.intersects(bounds)
      else { continue }
      let left = max(area.minX, min(bounds.minX, area.maxX - bounds.width))
      let top = min(area.maxY, max(bounds.maxY, area.minY + bounds.height))
      for j in members {
        result[j] = frames[j].offsetBy(dx: left - bounds.minX, dy: top - bounds.maxY)
      }
    }
    return result
  }

  static func recover(_ frames: [CGRect], screens: [CGRect]) -> [CGRect] {
    guard let first = screens.first else { return frames }
    return frames.enumerated().map { i, frame in
      let title = CGRect(x: frame.minX, y: frame.maxY - 14, width: frame.width, height: 14)
      if screens.contains(where: {
        $0.intersection(title).width >= 60 && $0.intersection(title).height >= 10
      }) {
        return frame
      }
      let area = screens.first { $0.intersects(frame) } ?? first
      let top = area.maxY - CGFloat(i) * 40
      return CGRect(x: area.minX, y: top - frame.height, width: frame.width, height: frame.height)
    }
  }

  // Popover coordinates use a bottom-left origin. Keep the remote on top.
  static func dropdown(scale: CGFloat, shaded: [Bool], shown: Set<Int>, area: CGRect) -> [CGRect] {
    let total = shown.reduce(CGFloat.zero) { $0 + (shaded[$1] ? 14 : 116) }
    let fit = min(scale, max(1, area.width - 40) / 275, max(1, area.height - 60) / max(1, total))
    var frames = Array(repeating: CGRect.null, count: shaded.count)
    var y: CGFloat = 0
    for i in shaded.indices.reversed() where shown.contains(i) {
      let h = ((shaded[i] ? 14 : 116) * fit).rounded()
      frames[i] = CGRect(x: 0, y: y, width: (275 * fit).rounded(), height: h)
      y += h
    }
    return frames
  }
}
