import Foundation

let music = Track(.music, "playing\t10,5\t240,6\tArtist - Song\n")!
precondition(music.position == 10 && music.duration == 240 && music.playing)
precondition(music.title == "Artist - Song")
let spotify = Track(.spotify, "paused\t2\t180000\tTrack")!
precondition(spotify.duration == 180 && !spotify.playing)
precondition(Track(.music, "") == nil)
precondition(Command.seek(-10).script(for: .music) == "set player position to 0")
precondition(Command.stop.script(for: .spotify) == "pause")
print("Player checks passed")

let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
let stack = (0..<3).map { i in
  CGRect(x: 80, y: 600 - i * 116, width: 275, height: 116)
}
precondition(Dock.group(0, stack, [0, 1, 2]) == [0, 1, 2])
precondition(Dock.group(0, stack, [0, 2]) == [0])
precondition(!Dock.attached(stack[0], stack[1].offsetBy(dx: 275, dy: 0)))
let near = stack[1].offsetBy(dx: -8, dy: -12)
precondition(Dock.snap([near], to: [stack[0]], in: screen) == CGPoint(x: 8, y: 12))
precondition(Dock.snap([stack[0].offsetBy(dx: -74, dy: 0)], to: [], in: screen).x == -6)
for scale in Dock.scales {
  let resized = Dock.reflow(stack, sizes: [false, true, false].map { Dock.size(scale, $0) })
  precondition(resized[0].maxY == stack[0].maxY)
  precondition(resized[1].height == 14 * scale)
  precondition(resized[2].maxY == resized[1].minY)
  precondition(Dock.group(2, resized, [0, 1, 2]).count == 3)
  precondition(Dock.reflow(resized, sizes: stack.map { $0.size }) == stack)
}
let right = stack[0].offsetBy(dx: 275, dy: 0)
let pair = Dock.reflow([stack[0], right], sizes: [Dock.size(2.5, true), Dock.size(2.5, false)])
precondition(pair[0].maxX == pair[1].minX && pair[0].maxY == pair[1].maxY)
let lost = stack.map { $0.offsetBy(dx: -1440, dy: 0) }
precondition(Dock.recover(lost, screens: [screen, screen.offsetBy(dx: -1440, dy: 0)]) == lost)
precondition(Dock.recover(lost, screens: [screen]).allSatisfy { screen.contains($0) })
print("Desktop checks passed")
let overflow = stack.map { $0.offsetBy(dx: 1200, dy: -450) }
let fitted = Dock.fit(overflow, screens: [screen])
precondition(fitted.allSatisfy { screen.contains($0) })
precondition(Dock.group(0, fitted, [0, 1, 2]).count == 3)
