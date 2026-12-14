import AppKit
import ImageIO

final class ClassicSkin {
  private var sheets = [String: NSImage]()
  private var palette = [String: NSColor]()
  private var spectrum = [NSColor]()
  private var letters = [Character: CGPoint]()
  var hasPlaylist: Bool { sheets["pledit"] != nil }
  var hasShade: Bool {
    (sheets["titlebar"]?.size.height ?? 0) >= 43 && (sheets["titlebar"]?.size.width ?? 0) >= 302
  }

  init(url: URL) throws {
    let files = try SkinArchive.load(url)
    var budget = 4_000_000
    for (key, data) in files where key.hasSuffix(".bmp") {
      guard data.starts(with: [66, 77]),
        let source = CGImageSourceCreateWithData(data as CFData, nil),
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
        let width = props[kCGImagePropertyPixelWidth as String] as? Int,
        let height = props[kCGImagePropertyPixelHeight as String] as? Int,
        (1...2048).contains(width), (1...2048).contains(height),
        width * height <= budget,
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
      else { throw SkinArchive.Problem.invalid }
      budget -= width * height
      sheets[String(key.dropLast(4))] = NSImage(
        cgImage: image, size: NSSize(width: width, height: height))
    }
    guard let main = sheets["main"], main.size.width >= 275, main.size.height >= 116 else {
      throw SkinArchive.Problem.missing
    }
    if let sheet = sheets["pledit"], sheet.size.width < 276 || sheet.size.height < 110 {
      sheets["pledit"] = nil
    }
    func rgb(_ r: Int, _ g: Int, _ b: Int) -> NSColor {
      NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
    }
    for line in String(decoding: files["pledit.txt"] ?? Data(), as: UTF8.self).split(
      whereSeparator: { $0.isNewline })
    {
      let halves = line.split(separator: "=", maxSplits: 1)
      guard halves.count == 2 else { continue }
      let value = halves[1].trimmingCharacters(in: .whitespaces)
      if value.hasPrefix("#"), value.count >= 7,
        let color = Int(value.dropFirst().prefix(6), radix: 16)
      {
        palette[halves[0].trimmingCharacters(in: .whitespaces).lowercased()] = rgb(
          color >> 16, (color >> 8) & 255, color & 255)
      }
    }
    for line in String(decoding: files["viscolor.txt"] ?? Data(), as: UTF8.self).split(
      whereSeparator: { $0.isNewline })
    {
      let values = line.prefix(while: { $0 != "/" }).split(separator: ",").prefix(3).compactMap {
        UInt8($0.trimmingCharacters(in: .whitespaces))
      }
      if values.count == 3 { spectrum.append(rgb(Int(values[0]), Int(values[1]), Int(values[2]))) }
      if spectrum.count == 24 { break }
    }
    let rows = ["ABCDEFGHIJKLMNOPQRSTUVWXYZ\"@", "0123456789..:()-'!_+\\/[]^&%,=$#", "ÄÖÅ?*"]
    for (y, row) in rows.enumerated() {
      for (x, c) in row.enumerated() where letters[c] == nil {
        letters[c] = CGPoint(x: x * 5, y: y * 6)
      }
    }
    letters[" "] = CGPoint(x: 145, y: 0)
  }

  @MainActor
  func draw(_ app: Desktop, index: Int, song: String, pressed: Int) -> Bool {
    let track = app.current
    let pos = track?.position ?? 0
    let length = track?.duration ?? 0
    let bg = spectrum.first ?? NSColor.black
    let fg = spectrum.count > 2 ? spectrum[2] : NSColor.green
    NSGraphicsContext.current?.imageInterpolation = .none
    @discardableResult
    func sprite(_ key: String, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ sx: Int = 0, _ sy: Int = 0)
      -> Bool
    {
      guard let image = sheets[key], CGFloat(sx + w) <= image.size.width,
        CGFloat(sy + h) <= image.size.height
      else { return false }
      image.draw(
        in: NSRect(x: x, y: y, width: w, height: h),
        from: NSRect(x: sx, y: Int(image.size.height) - sy - h, width: w, height: h),
        operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
      return true
    }
    func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: NSColor) {
      color.setFill()
      NSBezierPath(rect: NSRect(x: x, y: y, width: w, height: h)).fill()
    }
    func label(_ s: String, _ x: Int, _ y: Int, _ color: NSColor, _ size: CGFloat = 8) {
      (s as NSString).draw(
        at: NSPoint(x: x, y: y),
        withAttributes: [
          .foregroundColor: color, .font: NSFont.monospacedSystemFont(ofSize: size, weight: .bold),
        ])
    }
    func text(_ s: String, _ x: Int, _ y: Int, _ width: Int) {
      let value = String(s.uppercased().prefix(width))
      box(x, y, width * 5, 8, bg)
      guard let sheet = sheets["text"], sheet.size.width >= 155, sheet.size.height >= 18,
        value.allSatisfy({ letters[$0] != nil })
      else {
        label(value, x, y - 1, fg)
        return
      }
      for (i, c) in value.enumerated() {
        if let p = letters[c] { sprite("text", x + i * 5, y, 5, 6, Int(p.x), Int(p.y)) }
      }
    }
    func scope(_ rect: CGRect) {
      let colors = spectrum.count >= 23 ? Array(spectrum[18...22]) : [fg]
      drawScope(app.trace, in: rect, colors: colors)
    }
    if app.shaded[index] {
      if index == 0 && hasShade {
        sprite("titlebar", 0, 0, 275, 14, 27, 29)
        text(String(format: "%02d:%02d", pos / 60, pos % 60), 79, 4, 6)
        text(String(song.prefix(6)), 125, 4, 6)
        return true
      }
      if index == 1 && sprite("eq_ex", 0, 0, 275, 14) { return true }
      if index == 2 && hasPlaylist {
        sprite("pledit", 0, 0, 25, 14, 72, 42)
        for x in stride(from: 25, to: 250, by: 25) { sprite("pledit", x, 0, 25, 14, 97, 42) }
        sprite("pledit", 250, 0, 25, 14, 124, 42)
        text("SOURCES", 16, 3, 7)
        return true
      }
      sprite("main", 0, 0, 275, 14)
      text(index == 0 ? song : app.windows[index].title, 17, 3, 34)
      if index == 0 { text("|<   >  >|", 212, 3, 10) }
      label("×", 263, 1, fg)
      return true
    }
    if index == 2 {
      guard hasPlaylist else { return false }
      box(0, 0, 275, 116, palette["normalbg"] ?? bg)
      sprite("pledit", 0, 0, 25, 20)
      for x in [25, 50, 75, 200, 225] { sprite("pledit", x, 0, 25, 20, 127, 0) }
      sprite("pledit", 100, 0, 100, 20, 26, 0)
      sprite("pledit", 250, 0, 25, 20, 153, 0)
      for y in [20, 49] {
        sprite("pledit", 0, y, 12, 29, 0, 42)
        sprite("pledit", 255, y, 20, 29, 31, 42)
      }
      sprite("pledit", 0, 78, 125, 38, 0, 72)
      sprite("pledit", 125, 78, 150, 38, 126, 72)
      for (i, name) in ["Automatic", "Music", "Spotify"].enumerated() {
        let selected = i == 0 ? app.lock == nil : app.lock?.rawValue == name
        let active = track?.player.rawValue == name
        let y = 20 + i * 9
        if selected { box(12, y, 243, 9, palette["selectedbg"] ?? .darkGray) }
        label((active ? "> " : "  ") + name, 14, y, palette[active ? "current" : "normal"] ?? fg)
      }
      return true
    }
    if index == 1 {
      guard sprite("eqmain", 0, 0, 275, 116) else { return false }
      sprite("eqmain", 0, 0, 275, 14, 0, 134)
      if app.meterMode == .scope {
        box(14, 36, 248, 64, bg)
        scope(CGRect(x: 14, y: 36, width: 248, height: 64))
        return true
      }
      for i in 0..<11 {
        let x = i == 0 ? 21 : 78 + (i - 1) * 18
        let frame =
          (i == 0 || app.meterMode == .off) ? 14 : max(0, 27 - app.level((i - 1) * 30 / 9) * 2)
        sprite("eqmain", x, 38, 14, 63, 13 + 15 * (frame % 14), 164 + 65 * (frame / 14))
        sprite("eqmain", x + 1, 38 + frame * 52 / 27, 11, 11, 0, 164)
      }
      return true
    }
    sprite("main", 0, 0, 275, 116)
    sprite("titlebar", 0, 0, 275, 14, 27, 0)
    text(song, 111, 27, 31)
    text(track?.player.rawValue ?? "NO SESSION", 111, 43, 30)
    sprite("playpaus", 24, 28, 9, 9, track == nil ? 18 : (track?.playing == true ? 0 : 9), 0)
    let digits = String(format: "%02d%02d", pos / 60, pos % 60).suffix(4)
    for (x, d) in zip([48, 60, 78, 90], digits) {
      let sx = (d.wholeNumberValue ?? 0) * 9
      if !sprite("numbers", x, 26, 9, 13, sx) && !sprite("nums_ex", x, 26, 9, 13, sx) {
        label(String(d), x, 25, fg, 14)
      }
    }
    box(24, 43, 76, 16, bg)
    if app.meterMode == .scope {
      scope(CGRect(x: 24, y: 43, width: 76, height: 16))
    } else {
      for i in 0..<19 {
        for j in 0..<app.level(i * 30 / 18) {
          box(24 + i * 4, 58 - j, 3, 1, spectrum.count > 17 - j ? spectrum[17 - j] : fg)
        }
      }
    }
    text("-10 SEC", 108, 61, 8)
    text("+10 SEC", 153, 61, 8)
    for i in 0...1 {
      let x = 219 + i * 23
      if !sprite("shufrep", x, 58, 23, 12, i * 23, app.panelVisible(i + 1) ? 73 : 61) {
        text(i == 0 ? "EQ" : "PL", x, 61, 3)
      }
    }
    if !sprite("posbar", 16, 72, 248, 10) { box(16, 74, 248, 6, bg) }
    let thumb = 16 + (length > 0 ? 219 * min(pos, length) / length : 0)
    if !sprite("posbar", thumb, 72, 29, 10, 248) { box(thumb, 73, 29, 8, fg) }
    for (i, glyph) in ["|◀", "▶", "Ⅱ", "■", "▶|"].enumerated() {
      let x = 16 + i * 23
      if !sprite("cbuttons", x, 88, i == 4 ? 22 : 23, 18, i * 23, pressed == i ? 18 : 0) {
        box(x, 88, 22, 18, bg)
        label(glyph, x + 5, 91, fg, 10)
      }
    }
    if !sprite("cbuttons", 136, 89, 22, 16, 114) { text("SKIN", 136, 94, 4) }
    text(String(format: "SKIN   %02d:%02d", length / 60, length % 60), 166, 94, 15)
    return true
  }
}
