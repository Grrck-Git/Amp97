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

// Synthetic ZIP with one compressed bitmap payload, stored playlist text and an unrelated file.
let fixture = Data(
  base64Encoded:
    "UEsDBBQAAAAIAKRgjl3Drl8gEwAAAIwAAAANAAAAVGVzdC9NQUlOLkJNUEvKLMlNLFBIy6woKS1KTRpQHgBQSwMEFAAAAAAApGCOXb3+ejYOAAAADgAAAA8AAAB0ZXN0L1BMRURJVC5UWFROb3JtYWw9I2FhZmZhYVBLAwQUAAAAAACkYI5d144pIgcAAAAHAAAACwAAAGlnbm9yZWQuZXhlbm90aGluZ1BLAQIUAxQAAAAIAKRgjl3Drl8gEwAAAIwAAAANAAAAAAAAAAAAAACAAQAAAABUZXN0L01BSU4uQk1QUEsBAhQDFAAAAAAApGCOXb3+ejYOAAAADgAAAA8AAAAAAAAAAAAAAIABPgAAAHRlc3QvUExFRElULlRYVFBLAQIUAxQAAAAAAKRgjl3XjikiBwAAAAcAAAALAAAAAAAAAAAAAACAAXkAAABpZ25vcmVkLmV4ZVBLBQYAAAAAAwADALEAAACpAAAAAAA="
)!
let files = try SkinArchive.read(fixture)
precondition(
  files.count == 2 && files["main.bmp"] == Data(String(repeating: "bitmap fixture", count: 10).utf8)
)
precondition(files["pledit.txt"] == Data("Normal=#aaffaa".utf8))
var damaged = fixture
damaged[43] ^= 1
for invalid in [Data(), damaged, Data(fixture.dropLast())] {
  precondition((try? SkinArchive.read(invalid)) == nil)
}
for path in CommandLine.arguments.dropFirst() {
  let assets = try SkinArchive.load(URL(fileURLWithPath: path))
  precondition(assets["main.bmp"]?.starts(with: [66, 77]) == true)
  print("Read", assets.count, "assets from", path)
}
print("Skin archive checks passed")

let dropdown = Dock.dropdown(
  scale: 4, shaded: [false, false, false], shown: [0, 1, 2], area: screen)
precondition(dropdown[0].maxY < screen.height)
precondition(dropdown[0].minY == dropdown[1].maxY && dropdown[1].minY == dropdown[2].maxY)
let small = Dock.dropdown(scale: 2.5, shaded: [true, false, false], shown: [0, 2], area: screen)
precondition(small[0].height == 35 && small[1].isNull && small[0].minY == small[2].maxY)
print("Popover checks passed")

let analyzer = Analyzer()
precondition(analyzer.process([Float](repeating: 0, count: 2048)) == .silent)
var lastPeak = -1
for hz in [150, 1000, 8000] {
  let samples = (0..<2048).map { Float(0.6 * sin(2 * Double.pi * Double(hz * $0) / 48000)) }
  let frame = analyzer.process(samples)
  let peak = frame.bars.firstIndex(of: frame.bars.max()!)!
  precondition(peak > lastPeak && frame.bars[peak] >= 13)
  precondition(frame.trace.count == 248 && frame.trace.max()! > 0.8 && frame.trace.min()! < -0.8)
  lastPeak = peak
}
for mode in MeterMode.allCases {
  precondition(!mode.shouldCapture(visible: false, remote: true, display: true))
  precondition(!mode.shouldCapture(visible: true, remote: false, display: false))
  precondition(mode.shouldCapture(visible: true, remote: false, display: true) == mode.live)
  precondition(mode.shouldCapture(visible: true, remote: true, display: false) == mode.live)
}
print("Audio analysis and capture visibility checks passed")

precondition(Player.sources(safariEnabled: false) == [.music, .spotify])
precondition(Player.sources(safariEnabled: true).last == .safari)
let youtube = try Track.youtube(
  Data(#"{"id":"sample","title":"Music 🎵","playing":true,"position":23.4,"duration":201.9}"#.utf8))
precondition(youtube?.player == .safari && youtube?.videoID == "sample")
precondition(youtube?.position == 23 && youtube?.duration == 201 && youtube?.playing == true)
let liveVideo = try Track.youtube(
  Data(#"{"id":"stream","title":"Radio","playing":false,"position":90,"duration":null}"#.utf8))
precondition(liveVideo?.duration == 0 && liveVideo?.playing == false)
let emptyTab = try Track.youtube(Data("\n".utf8))
precondition(emptyTab == nil)
precondition((try? Track.youtube(Data("invalid".utf8))) == nil)
let js = try YouTube.script(.seek(-5), expected: "sample")
precondition(js.hasSuffix(#"(...["seek",0,"sample"])"#))
print("Safari source and metadata checks passed")

let baseline = UsageSample(time: 1, cpu: 0, helpers: 1)
let measured = UsageSample(time: 3, cpu: 0.25, helpers: 1.5)
precondition(baseline.percent(since: nil, helpers: false) == "Sampling…")
precondition(measured.percent(since: baseline, helpers: false) == "12.5%")
precondition(measured.percent(since: baseline, helpers: true) == "25.0%")
precondition(
  UsageSample(time: 4, cpu: -1, helpers: 0).percent(since: measured, helpers: false)
    == "Unavailable")
print("Resource sampling checks passed")

precondition(music.elapsed(after: 1.9) == 11 && music.pollDelay == 2)
precondition(music.elapsed(after: 200) == 13 && music.elapsed(after: -1) == 10)
precondition(spotify.elapsed(after: 2) == 2)
let ending = Track(.music, "playing\t239\t240\tArtist - Song")!
precondition(ending.elapsed(after: 2) == 240 && ending.pollDelay == 0.8)
print("Playback clock checks passed")
