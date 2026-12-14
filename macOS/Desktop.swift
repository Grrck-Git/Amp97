import AppKit
import UniformTypeIdentifiers

enum Skin: String, CaseIterable {
  case classic = "Classic"
  case day = "Daybreak"
  case night = "Nightwatch"
  var colors: [Int] {
    switch self {
    case .classic:
      return [0x454960, 0x080f12, 0xd7dbea, 0x8fff70, 0xffc155, 0x8fff70, 0x313884, 0xffc155]
    case .day:
      return [0xf0e8d6, 0x061838, 0x071b40, 0xfff4dc, 0xffac32, 0x46bfff, 0x92bbe5, 0xdf4d15]
    case .night:
      return [0x20252e, 0x070f12, 0xe0e8f0, 0x80ffac, 0xffbb39, 0x46da91, 0x242f36, 0xffbb39]
    }
  }
}

final class Panel: NSView {
  weak var owner: Desktop?
  var index = 0
  private var pressed = -1

  private func dropped(_ sender: NSDraggingInfo) -> URL? {
    guard
      let urls = sender.draggingPasteboard.readObjects(
        forClasses: [NSURL.self],
        options: [.urlReadingFileURLsOnly: true]) as? [URL]
    else { return nil }
    return urls.first { ["wsz", "zip"].contains($0.pathExtension.lowercased()) }
  }

  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    dropped(sender) == nil ? [] : .copy
  }

  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    guard let url = dropped(sender), let app = owner else { return false }
    return app.loadSkin(url)
  }

  override var isFlipped: Bool { true }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  // Leave a pixel margin for fractional scale factors and AppKit rounding.
  var meterArea: NSRect {
    index == 0
      ? NSRect(x: 13, y: 43, width: 83, height: 17)
      : NSRect(x: 13, y: 38, width: 250, height: 62)
  }

  override func draw(_ dirtyRect: NSRect) {
    guard let app = owner else { return }
    let colors = app.skin.colors.map { hex in
      NSColor(
        srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: 1)
    }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Int) {
      colors[c].setFill()
      NSBezierPath(rect: NSRect(x: x, y: y, width: w, height: h)).fill()
    }
    func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ c: Int, _ size: CGFloat = 8) {
      (s as NSString).draw(
        at: NSPoint(x: x, y: y),
        withAttributes: [
          .font: NSFont.monospacedSystemFont(ofSize: size, weight: .bold),
          .foregroundColor: colors[c],
        ])
    }
    func key(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ s: String) {
      box(x, y, width, 15, 1)
      box(x, y, width - 1, 14, 2)
      let play = s == "▶"
      box(x + 1, y + 1, width - 2, 13, play && app.skin == .day ? 7 : 0)
      text(s, x + (width - CGFloat(s.count) * 4.8) / 2, y + 2, play && app.skin != .classic ? 3 : 2)
    }
    func time(_ seconds: Int) -> String {
      String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
    func meter(_ x: CGFloat, _ bottom: CGFloat, _ step: CGFloat, _ height: CGFloat) {
      if app.meterMode == .scope {
        drawScope(
          app.trace,
          in: CGRect(x: x, y: bottom - 16 * height, width: 31 * step, height: 16 * height),
          colors: [colors[5], colors[3], colors[4]])
        return
      }
      guard let context = NSGraphicsContext.current?.cgContext else { return }
      // Submit all segments of each color together.
      let levels = (0..<31).map { app.level($0) }
      for (rows, color) in [
        (0..<6, 5), (6..<10, app.skin == .night ? 3 : 5), (10..<13, 4), (13..<15, 7),
      ] {
        context.beginPath()
        for (i, level) in levels.enumerated() where level > rows.lowerBound {
          for j in rows.prefix(level - rows.lowerBound) {
            context.addRect(
              CGRect(
                x: x + CGFloat(i) * step, y: bottom - CGFloat(j + 1) * height,
                width: step - 0.6, height: height * 0.8))
          }
        }
        colors[color].setFill()
        context.fillPath()
      }
    }
    if app.imported == nil, app.meterMode == .spectrum, index < 2, !app.shaded[index],
      meterArea.insetBy(dx: -0.9, dy: -0.9).contains(dirtyRect)
    {
      colors[1].setFill()
      NSBezierPath(rect: dirtyRect).fill()
      if index == 0 { meter(14, 59, 2.6, 1) } else { meter(14, 99, 8, 4) }
      return
    }
    let track = app.current
    let compact = app.shaded[index]
    let day = app.skin == .day
    let trim = day ? 2 : 4
    let title = (track?.title ?? app.message).uppercased()
    let loop = title + "   •   "
    let offset = title.count > 30 ? Int(app.phase) % loop.count : 0
    let song = String((loop + title).dropFirst(offset).prefix(min(30, title.count)))
    if app.imported?.draw(app, index: index, song: song, pressed: pressed) == true { return }
    box(0, 0, 275, compact ? 14 : 116, 1)
    box(1, 1, 273, compact ? 12 : 114, 0)
    if app.skin == .classic { box(2, 2, 271, 11, 1) }
    if day {
      for (i, c) in [7, 4, 5].enumerated() {
        box(compact ? 3 : 18, 3 + CGFloat(i) * 3, compact ? 11 : 52, 2, c)
      }
    }
    if !compact || !day { text("≡", 5, 2, trim) }
    text("×", 263, 2, trim)
    let panelName = "AMP97  /  " + app.windows[index].title
    if compact {
      box(16, 2, 180, 10, 1)
      text(index == 0 ? song : panelName, 18, 2, 3)
      if index == 0 {
        text(time(app.elapsed), 198, 2, 2)
        let middle = track?.playing == true ? "Ⅱ" : "▶"
        for (i, glyph) in ["|◀", middle, "▶|"].enumerated() {
          let x = 225 + CGFloat(i) * 11
          box(x, 2, 10, 10, 1)
          text(glyph, x + 1, 3, 4, 7)
        }
      }
      return
    }
    if app.skin != .classic {
      box(2, 14, 271, 1, 1)
      box(175, 10, 61, 1, 2)
      for i in 0...20 {
        let height: CGFloat = i % 5 == 0 ? 4 : 2
        box(175 + CGFloat(i) * 3, 10 - height, 1, height, 2)
      }
    }
    text(panelName, day ? 82 : (app.skin == .night ? 22 : 94), 3, 2)
    box(250, 6, 7, 2, trim)
    switch index {
    case 0:
      let pos = app.elapsed
      let total = track?.duration ?? 0
      box(10, 20, 90, 41, 1)
      text(time(pos), 23, 22, 3, 17)
      meter(14, 59, 2.6, 1)
      box(107, 20, 158, 30, 1)
      text(song, 111, 22, 3)
      text(track?.player.rawValue.uppercased() ?? "NO SESSION", 111, 37, 4)
      key(107, 54, 44, "-10 SEC")
      key(151, 54, 44, "+10 SEC")
      key(219, 54, 23, "EQ")
      key(242, 54, 23, "PL")
      box(16, 75, 248, 5, 1)
      box(16 + 219 * min(1, CGFloat(pos) / CGFloat(max(total, 1))), 73, 29, 9, 7)
      for (i, s) in ["|◀", "▶", "Ⅱ", "■", "▶|"].enumerated() {
        key(16 + CGFloat(i) * 23, 89, 23, s)
      }
      key(136, 89, 32, "SKIN")
      box(174, 89, 89, 15, 1)
      text(time(total) + "  TOTAL", 181, 91, 3)
    case 1:
      box(8, 19, 259, 83, 1)
      text(app.meterMode.rawValue.uppercased(), 15, 23, 4)
      meter(14, 99, 8, 4)
      text(
        app.meterMode.live ? "SYSTEM OUTPUT MIX" : "DISPLAY ONLY     NO AUDIO CAPTURE", 10, 103, 2)
    default:
      box(6, 18, 263, 92, 1)
      if day { box(7, 19, 261, 90, 0) }
      for (i, name) in app.sourceNames.enumerated() {
        let selected = i == 0 ? app.lock == nil : app.lock?.rawValue == name
        let y = 23 + CGFloat(i) * 16
        if selected {
          box(9, y - 2, 257, 14, app.skin == .night ? 4 : 6)
          box(10, y - 1, 255, 12, 6)
        }
        text((selected ? "> " : "  ") + name, 12, y, day ? 2 : 3)
      }
      text("SELECT SOURCE", 12, 94, trim)
    }
  }

  override func rightMouseDown(with event: NSEvent) {
    guard let app = owner, let popup = app.options.copy() as? NSMenu else { return }
    for item in popup.items where item.action != nil { item.target = app }
    for item in popup.item(withTitle: "Visualization")?.submenu?.items ?? [] { item.target = app }
    for item in popup.items where app.imported == nil && item.title == app.skin.rawValue {
      item.state = .on
    }
    if app.menuBarMode { popup.item(withTitle: "Always on top")?.isHidden = true }
    let shade = popup.insertItem(
      withTitle: "Windowshade", action: #selector(toggleShade), keyEquivalent: "", at: 0)
    shade.target = self
    shade.state = app.shaded[index] ? .on : .off
    NSMenu.popUpContextMenu(popup, with: event, for: self)
  }

  @objc func toggleShade() { owner?.shade(index) }

  override func mouseDragged(with event: NSEvent) { owner?.moveDrag() }
  override func mouseUp(with event: NSEvent) {
    if pressed >= 0 {
      pressed = -1
      needsDisplay = true
    }
    owner?.endDrag()
  }

  override func mouseDown(with event: NSEvent) {
    guard let app = owner else { return }
    let p = convert(event.locationInWindow, from: nil)
    let x = p.x
    let y = p.y
    let classic = app.imported != nil
    if y < 15 {
      if app.shaded[index] && index == 0 && app.imported?.hasShade == true
        && (164..<219).contains(x)
      {
        if x >= 211 {
          app.openSkin()
        } else {
          let actions: [Command] = [.previous, .play, .pause, .stop, .next]
          app.send(actions[min(4, Int((x - 164) / 9.4))])
        }
        return
      }
      if x < 16 {
        rightMouseDown(with: event)
      } else if x >= 260 {
        if index == 0 { app.closeRemote() } else { app.toggle(index) }
      } else if app.shaded[index] && index == 0 && app.imported?.hasShade != true
        && (225..<258).contains(x)
      {
        let middle: Command = app.current?.playing == true ? .pause : .play
        app.send([Command.previous, middle, .next][Int((x - 225) / 11)])
      } else if event.clickCount == 2 || (x >= 251 && (!app.shaded[index] || classic)) {
        app.shade(index)
      } else {
        app.beginDrag(index, solo: event.modifierFlags.contains(.shift))
      }
    } else if index == 2 && y >= 20 && y < 84 {
      let row = Int((y - 20) / (app.imported?.hasPlaylist == true ? 9 : 16))
      guard row <= app.sources.count else { return }
      app.selectSource(row == 0 ? nil : app.sources[row - 1])
    } else if index == 0 {
      if (54..<70).contains(y) {
        if x >= 219 && x < 265 {
          app.toggle(x < 242 ? 1 : 2)
        } else if x >= 107 && x < 195 {
          app.seek(app.elapsed + (x < 151 ? -10 : 10))
        }
      } else if y >= 72 && y < 84 && x >= 16 && x <= 264 {
        app.seek(Int((x - 16) / 248 * CGFloat(app.current?.duration ?? 0)))
      } else if y >= 88 && y < 105 {
        if x >= 136 && x < (classic ? 187 : 168) {
          app.openSkin()
        } else if x >= 16 && x < 131 {
          let actions: [Command] = [.previous, .play, .pause, .stop, .next]
          pressed = Int((x - 16) / 23)
          needsDisplay = true
          app.send(actions[pressed])
        }
      }
    }
  }
}

@MainActor
final class Desktop: NSObject, NSApplicationDelegate, NSPopoverDelegate {
  var windows: [NSWindow] = []
  var imported: ClassicSkin?

  func openSkin() {
    let picker = NSOpenPanel()
    picker.allowedContentTypes = [UTType(filenameExtension: "wsz") ?? .data, .zip]
    picker.allowsMultipleSelection = false
    if picker.runModal() == .OK, let url = picker.url { _ = loadSkin(url) }
  }

  func loadSkin(_ url: URL, restoring: Bool = false) -> Bool {
    do {
      let skin = try ClassicSkin(url: url)
      imported = skin
      for item in options.items where Skin(rawValue: item.title) != nil { item.state = .off }
      UserDefaults.standard.set(url.path, forKey: "archivePath")
      refresh()
      return true
    } catch {
      if restoring {
        UserDefaults.standard.removeObject(forKey: "archivePath")
      } else {
        NSAlert(error: error).runModal()
      }
      return false
    }
  }

  private var preferences: Preferences?
  let options = NSMenu()
  var skin = Skin(rawValue: UserDefaults.standard.string(forKey: "skin") ?? "") ?? .classic
  private var safariEnabled = UserDefaults.standard.bool(forKey: "safariEnabled")
  private var sourceRevision = 0
  var sources: [Player] { Player.sources(safariEnabled: safariEnabled) }
  var sourceNames: [String] { ["Automatic"] + sources.map { $0.rawValue } }
  private func toggleSafari() {
    if !safariEnabled {
      let alert = NSAlert()
      alert.messageText = "Control YouTube in Safari?"
      alert.informativeText = """
        Amp97 checks the selected tab URL in Safari’s front window and controls standard YouTube watch pages.

        In Safari Settings → Advanced, show features for web developers. Enable Allow JavaScript from Apple Events in Developer settings or the Develop menu. This setting is browser-wide. Other apps with Safari Automation access can run scripts on other sites.

        Allow Amp97 to control Safari when macOS asks. Review access in Privacy & Security → Automation.
        """
      alert.addButton(withTitle: "Cancel")
      alert.addButton(withTitle: "Enable")
      guard alert.runModal() == .alertSecondButtonReturn else { return }
    }
    safariEnabled.toggle()
    sourceRevision += 1
    UserDefaults.standard.set(safariEnabled, forKey: "safariEnabled")
    options.item(withTitle: "YouTube in Safari")?.state = safariEnabled ? .on : .off
    if !safariEnabled {
      if lock == .safari { lock = nil }
      tracks.removeAll { $0.player == .safari }
      pending.removeAll { $0.0 == .safari }
      message = "Start Music or Spotify"
    }
    refresh()
    poll()
  }

  func selectSource(_ source: Player?) {
    lock = source
    sourceRevision += 1
    pending.removeAll()
    message = "Checking source"
    refresh()
    poll()
  }

  var lock = UserDefaults.standard.string(forKey: "source").flatMap { Player(rawValue: $0) } {
    didSet { UserDefaults.standard.set(lock?.rawValue, forKey: "source") }
  }
  var tracks: [Track] = []
  var phase = 0.0
  var message = "Start Music or Spotify"
  var current: Track? {
    if let player = lock { return tracks.first { $0.player == player } }
    return tracks.first { $0.playing } ?? tracks.first
  }
  private var sampledAt = ProcessInfo.processInfo.systemUptime
  private var displayedSecond = 0
  var elapsed: Int {
    current?.elapsed(after: ProcessInfo.processInfo.systemUptime - sampledAt) ?? 0
  }

  private func panel(_ i: Int) -> Panel? {
    if menuBarMode { return dropdownPanels[i] }
    return windows[i].contentView as? Panel
  }

  private func exposed(_ i: Int) -> Bool {
    panelVisible(i) && panel(i)?.window?.occlusionState.contains(.visible) == true
  }

  private let queue = DispatchQueue(label: "co.garrick.amp97.players")
  private var busy = false
  private var nextPoll = Date.distantPast
  private var pending: [(Player, Command, String?)] = []

  private let audio = SystemAudio()
  private(set) var meterMode =
    MeterMode(rawValue: UserDefaults.standard.string(forKey: "meterMode") ?? "") ?? .simulated
  var trace: [Float] { audio.frame.trace }

  func level(_ i: Int) -> Int {
    switch meterMode {
    case .off: return 0
    case .spectrum, .scope: return audio.frame.bars[i]
    case .simulated:
      guard current?.playing == true else { return 0 }
      return 7 + Int(4 * sin(Double(i) * 0.5 + phase) + 3 * cos(Double(i) * 4 - phase))
    }
  }

  private func syncAudio() {
    guard windows.count == 3 else { return }
    func expanded(_ i: Int) -> Bool { exposed(i) && !shaded[i] }
    let showing = interfaceActive
    audio.request(
      meterMode.shouldCapture(visible: showing, remote: expanded(0), display: expanded(1)))
  }

  private func selectMeter(_ mode: MeterMode) {
    meterMode = mode
    UserDefaults.standard.set(mode.rawValue, forKey: "meterMode")
    for item in options.item(withTitle: "Visualization")?.submenu?.items ?? [] {
      item.state = item.title == mode.rawValue ? .on : .off
    }
    syncAudio()
    refresh()
  }

  private var interfaceActive: Bool { !NSApp.isHidden && (!menuBarMode || dropdown.isShown) }

  func applicationDidHide(_ notification: Notification) {
    audio.request(false)
    displayTimer?.fireDate = .distantFuture
  }
  func applicationDidUnhide(_ notification: Notification) {
    guard interfaceActive else { return }
    syncAudio()
    displayTimer?.fireDate = Date()
    poll()
  }
  func applicationWillTerminate(_ notification: Notification) {
    displayTimer?.invalidate()
    audio.request(false)
  }

  private func configureAudio() {
    let menu = NSMenu(title: "Visualization")
    for mode in MeterMode.allCases {
      let item = menu.addItem(
        withTitle: mode.rawValue, action: #selector(choose(_:)), keyEquivalent: "")
      item.state = meterMode == mode ? .on : .off
      item.target = self
    }
    let parent = options.insertItem(
      withTitle: "Visualization", action: nil, keyEquivalent: "", at: 1)
    parent.submenu = menu
    audio.onFrame = { [weak self] in
      guard let self else { return }
      guard self.interfaceActive else { return }
      for i in 0...1 where self.exposed(i) && !self.shaded[i] {
        guard let view = self.panel(i) else { continue }
        if self.imported == nil && self.meterMode == .spectrum {
          view.setNeedsDisplay(view.meterArea)
        } else {
          view.needsDisplay = true
        }
      }
    }
    audio.onFailure = { [weak self] reason in
      self?.selectMeter(.simulated)
      DispatchQueue.main.async {
        let alert = NSAlert()
        alert.messageText = "Live meters unavailable"
        alert.informativeText =
          reason
          + "\n\nAmp97 switched to Simulated. Check Privacy & Security → Screen & System Audio Recording (Screen Recording on older Macs), then reopen Amp97 and select a live mode."
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Open Settings")
        if alert.runModal() == .alertSecondButtonReturn,
          let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
        {
          NSWorkspace.shared.open(url)
        }
      }
    }
  }

  private var statusItem: NSStatusItem?
  private let dropdown = NSPopover()
  private var displayTimer: Timer?

  func popoverDidClose(_ notification: Notification) {
    if menuBarMode {
      audio.request(false)
      displayTimer?.fireDate = .distantFuture
    }
  }
  private var dropdownPanels: [Panel] = []
  private var dropdownVisible: Set<Int> = [0, 1, 2]
  var menuBarMode: Bool { statusItem != nil }
  func panelVisible(_ index: Int) -> Bool {
    menuBarMode ? dropdownVisible.contains(index) : windows[index].isVisible
  }

  func closeRemote() {
    if menuBarMode { dropdown.performClose(nil) } else { NSApp.terminate(nil) }
  }

  private func setMenuBarMode(_ enabled: Bool) {
    guard enabled != menuBarMode else { return }
    if enabled {
      let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
      guard let button = item.button else {
        NSStatusBar.system.removeStatusItem(item)
        return
      }
      button.image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Amp97")
      button.toolTip = "Amp97"
      button.target = self
      button.action = #selector(toggleDropdown(_:))
      button.sendAction(on: [.leftMouseUp, .rightMouseUp])
      let controller = NSViewController()
      controller.view = NSView(frame: .zero)
      for i in windows.indices {
        let panel = Panel(frame: .zero)
        panel.owner = self
        panel.index = i
        panel.registerForDraggedTypes([.fileURL])
        controller.view.addSubview(panel)
        dropdownPanels.append(panel)
      }
      dropdown.contentViewController = controller
      dropdown.delegate = self
      dropdown.behavior = .transient
      dropdown.animates = false
      statusItem = item
      audio.request(false)
      windows.forEach { $0.orderOut(nil) }
      displayTimer?.fireDate = .distantFuture
      NSApp.setActivationPolicy(.accessory)
    } else if let item = statusItem {
      dropdown.close()
      dropdown.contentViewController = nil
      dropdownPanels.removeAll()
      NSStatusBar.system.removeStatusItem(item)
      statusItem = nil
      displayTimer?.fireDate = Date()
      NSApp.setActivationPolicy(.regular)
      restore()
      NSApp.activate(ignoringOtherApps: true)
    }
    options.item(withTitle: "Menu bar mode")?.state = enabled ? .on : .off
    UserDefaults.standard.set(enabled, forKey: "menuBarMode")
  }

  @objc private func toggleDropdown(_ button: NSStatusBarButton) {
    if NSApp.currentEvent?.type == .rightMouseUp {
      dropdown.close()
      let menu = NSMenu()
      for name in ["Return to desktop", "Preferences…", "About Amp97", "Quit"] {
        let item = menu.addItem(withTitle: name, action: #selector(choose(_:)), keyEquivalent: "")
        item.target = self
      }
      menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY), in: button)
    } else if dropdown.isShown {
      dropdown.performClose(nil)
    } else {
      layoutDropdown()
      NSApp.activate(ignoringOtherApps: true)
      displayTimer?.fireDate = Date()
      dropdown.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
      syncAudio()
      poll()
    }
  }

  private func layoutDropdown() {
    guard let button = statusItem?.button, let root = dropdown.contentViewController?.view else {
      return
    }
    let area =
      button.window?.screen?.visibleFrame ?? NSScreen.main?.visibleFrame
      ?? CGRect(x: 0, y: 0, width: 900, height: 800)
    let rects = Dock.dropdown(scale: zoom, shaded: shaded, shown: dropdownVisible, area: area)
    let size = rects.reduce(CGRect.null) { $0.union($1) }.size
    root.setFrameSize(size)
    dropdown.contentSize = size
    for (i, panel) in dropdownPanels.enumerated() {
      panel.isHidden = !dropdownVisible.contains(i)
      if panel.isHidden { continue }
      panel.frame = rects[i]
      panel.bounds = NSRect(x: 0, y: 0, width: 275, height: shaded[i] ? 14 : 116)
      panel.needsDisplay = true
    }
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    let bar = NSMenu()
    let root = bar.addItem(withTitle: "Amp97", action: nil, keyEquivalent: "")
    root.submenu = options
    NSApp.mainMenu = bar
    for name in Skin.allCases.map({ $0.rawValue }) + [
      "Display", "Sources", "YouTube in Safari", "Menu bar mode", "Always on top", "Reset layout",
      "Preferences…", "About Amp97", "Quit",
    ] {
      let item = options.addItem(
        withTitle: name, action: #selector(choose(_:)),
        keyEquivalent: name == "Quit" ? "q" : (name == "Preferences…" ? "," : ""))
      item.target = self
    }
    let hide = options.insertItem(
      withTitle: "Hide Amp97", action: #selector(choose(_:)), keyEquivalent: "h",
      at: options.numberOfItems - 1)
    hide.target = self
    options.insertItem(.separator(), at: 3)
    for (i, scale) in Dock.scales.enumerated() {
      let item = options.insertItem(
        withTitle: String(format: "Scale %g×", Double(scale)),
        action: #selector(choose(_:)), keyEquivalent: "", at: 4 + i)
      item.target = self
      item.representedObject = NSNumber(value: Double(scale))
    }
    options.insertItem(.separator(), at: 4 + Dock.scales.count)
    let open = options.insertItem(
      withTitle: "Open classic skin…", action: #selector(choose(_:)), keyEquivalent: "o", at: 0)
    open.target = self
    configureAudio()
    if !safariEnabled && lock == .safari { lock = nil }
    options.item(withTitle: "YouTube in Safari")?.state = safariEnabled ? .on : .off
    for (i, name) in ["REMOTE", "DISPLAY", "SOURCES"].enumerated() {
      let w = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 275, height: 116), styleMask: .borderless,
        backing: .buffered, defer: false)
      w.title = name
      w.isReleasedWhenClosed = false
      let panel = Panel(frame: .zero)
      panel.index = i
      panel.owner = self
      panel.registerForDraggedTypes([.fileURL])
      w.contentView = panel
      windows.append(w)
    }
    if let path = UserDefaults.standard.string(forKey: "archivePath") {
      _ = loadSkin(URL(fileURLWithPath: path), restoring: true)
    }
    restore()
    if UserDefaults.standard.bool(forKey: "menuBarMode") {
      setMenuBarMode(true)
    } else {
      NSApp.activate(ignoringOtherApps: true)
    }
    if !menuBarMode { poll() }
    displayTimer = Timer.scheduledTimer(
      timeInterval: 0.12, target: self,
      selector: #selector(displayTick(_:)), userInfo: nil, repeats: true)
  }

  @objc private func displayTick(_ timer: Timer) {
    if !interfaceActive {
      timer.fireDate = .distantFuture
      return
    }
    if meterMode.live { syncAudio() }
    if Date() >= nextPoll { poll() }
    let second = elapsed
    if displayedSecond != second {
      displayedSecond = second
      panel(0)?.needsDisplay = true
    }
    let animating =
      meterMode == .simulated && current?.playing == true
      && ((panelVisible(0) && !shaded[0]) || (panelVisible(1) && !shaded[1]))
    if animating || (current?.title.count ?? message.count) > 30 {
      let oldOffset = Int(phase)
      phase += 0.42
      if animating || oldOffset != Int(phase) { panel(0)?.needsDisplay = true }
      if animating { panel(1)?.needsDisplay = true }
    } else if !meterMode.live {
      timer.fireDate = Date().addingTimeInterval(0.5)
    }
  }

  private var screens: [CGRect] { NSScreen.screens.map { $0.visibleFrame } }
  private var visible: Set<Int> { Set(windows.indices.filter { windows[$0].isVisible }) }
  private var frames: [CGRect] { windows.map { $0.frame } }
  private var sizes: [CGSize] { shaded.map { Dock.size(zoom, $0) } }
  private var zoom: CGFloat = 2.5
  var shaded = [false, false, false]
  private var pinned = UserDefaults.standard.bool(forKey: "pinned")
  private var drag: (start: CGPoint, frames: [CGRect], members: Set<Int>)?

  func beginDrag(_ index: Int, solo: Bool) {
    guard !menuBarMode else { return }
    let members: Set<Int> = solo ? [index] : Dock.group(index, frames, visible)
    drag = (NSEvent.mouseLocation, frames, members)
    for i in members { windows[i].orderFront(nil) }
    windows[index].orderFront(nil)
  }

  func moveDrag() {
    guard let drag else { return }
    let point = NSEvent.mouseLocation
    let dx = (point.x - drag.start.x).rounded()
    let dy = (point.y - drag.start.y).rounded()
    let shifted = drag.frames.map { $0.offsetBy(dx: dx, dy: dy) }
    let screen = screens.first { $0.contains(point) } ?? screens.first ?? .zero
    let snap = Dock.snap(
      drag.members.sorted().map { shifted[$0] },
      to: visible.subtracting(drag.members).sorted().map { drag.frames[$0] },
      in: screen)
    for i in drag.members {
      windows[i].setFrameOrigin(shifted[i].offsetBy(dx: snap.x, dy: snap.y).origin)
    }
  }

  func endDrag() {
    guard drag != nil else { return }
    drag = nil
    apply(frames)
  }

  func shade(_ i: Int) {
    shaded[i].toggle()
    apply(Dock.fit(Dock.reflow(frames, sizes: sizes), screens: screens))
  }

  private func save() {
    let prefs = UserDefaults.standard
    prefs.set(Double(zoom), forKey: "zoom")
    prefs.set(pinned, forKey: "pinned")
    prefs.set(shaded, forKey: "shaded")
    prefs.set(visible.sorted(), forKey: "visible")
    prefs.set(frames.map { NSStringFromRect($0) }, forKey: "frames")
  }

  private func apply(_ positions: [CGRect]) {
    if !menuBarMode {
      let safe = Dock.recover(positions, screens: screens)
      for (i, w) in windows.enumerated() {
        w.level = pinned ? .floating : .normal
        w.setFrame(safe[i], display: false)
        w.contentView?.bounds = NSRect(x: 0, y: 0, width: 275, height: shaded[i] ? 14 : 116)
        w.contentView?.needsDisplay = true
      }
    } else {
      layoutDropdown()
    }
    for item in options.items {
      if Skin(rawValue: item.title) != nil {
        item.state = imported == nil && item.title == skin.rawValue ? .on : .off
      }
      if item.title == "Always on top" { item.state = pinned ? .on : .off }
      if let value = item.representedObject as? NSNumber {
        item.state = value.doubleValue == Double(zoom) ? .on : .off
      }
    }
    if !menuBarMode { save() }
    if displayTimer != nil { syncAudio() }
  }

  func applicationDidChangeScreenParameters(_ notification: Notification) {
    if windows.count == 3 { apply(frames) }
  }

  private func restore() {
    let prefs = UserDefaults.standard
    let scale = CGFloat(prefs.double(forKey: "zoom"))
    guard Dock.scales.contains(scale),
      let states = prefs.array(forKey: "shaded") as? [Bool], states.count == 3,
      let saved = prefs.stringArray(forKey: "frames"), saved.count == 3,
      let shown = prefs.array(forKey: "visible") as? [Int]
    else {
      layout()
      return
    }
    zoom = scale
    shaded = states
    let old = saved.map { NSRectFromString($0) }
    guard old.map({ $0.size }) == sizes else {
      layout()
      return
    }
    for i in windows.indices where i == 0 || shown.contains(i) {
      windows[i].orderFrontRegardless()
    }
    apply(old)
  }

  func layout() {
    let area = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 900, height: 900)
    zoom = Dock.scales.last { $0 <= 2.5 && $0 * 348 <= area.height && $0 * 275 <= area.width } ?? 1
    shaded = [false, false, false]
    let size = Dock.size(zoom, false)
    let left = (area.midX - size.width / 2).rounded()
    let bottom = (area.midY - size.height * 1.5).rounded()
    for w in windows { w.orderFrontRegardless() }
    apply(
      windows.indices.map { i in
        CGRect(origin: CGPoint(x: left, y: bottom + CGFloat(2 - i) * size.height), size: size)
      })
  }

  @objc func choose(_ item: NSMenuItem) {
    defer { preferences?.sync() }
    if let mode = MeterMode(rawValue: item.title) {
      selectMeter(mode)
      return
    }
    if let number = item.representedObject as? NSNumber {
      zoom = CGFloat(number.doubleValue)
      apply(Dock.fit(Dock.reflow(frames, sizes: sizes), screens: screens))
      return
    }
    switch item.title {
    case "Menu bar mode", "Return to desktop": setMenuBarMode(!menuBarMode)
    case "Always on top":
      pinned.toggle()
      apply(frames)
    case "YouTube in Safari": toggleSafari()
    case "Preferences…", "About Amp97":
      if dropdown.isShown { dropdown.close() }
      if preferences == nil { preferences = Preferences(self) }
      if item.title == "Preferences…" { preferences?.show() } else { preferences?.showAbout() }
    case "Hide Amp97": NSApp.hide(nil)
    case "Quit": NSApp.terminate(nil)
    case "Open classic skin…": openSkin()
    case "Display": toggle(1)
    case "Sources": toggle(2)
    case "Reset layout":
      if menuBarMode {
        dropdownVisible = [0, 1, 2]
        shaded = [false, false, false]
        layoutDropdown()
      } else {
        layout()
      }
    default:
      imported = nil
      UserDefaults.standard.removeObject(forKey: "archivePath")
      skin = Skin(rawValue: item.title) ?? .classic
      UserDefaults.standard.set(skin.rawValue, forKey: "skin")
      apply(frames)
    }
  }

  func toggle(_ i: Int) {
    if menuBarMode {
      if dropdownVisible.contains(i) {
        dropdownVisible.remove(i)
      } else {
        dropdownVisible.insert(i)
      }
      layoutDropdown()
      syncAudio()
      return
    }
    let w = windows[i]
    if w.isVisible { w.orderOut(nil) } else { w.orderFrontRegardless() }
    save()
    syncAudio()
    refresh()
  }

  func refresh() {
    if dropdown.isShown { dropdownPanels.forEach { $0.needsDisplay = true } }
    for w in windows where w.isVisible { w.contentView?.needsDisplay = true }
  }

  func seek(_ value: Int) {
    if let track = current, track.duration > 0 { send(.seek(max(0, min(value, track.duration)))) }
  }

  func send(_ command: Command) {
    guard let track = current else { return }
    pending.append((track.player, command, track.videoID))
    poll()
  }

  func poll() {
    guard !busy, interfaceActive || !pending.isEmpty else { return }
    busy = true
    let request = pending.isEmpty ? nil : pending.removeFirst()
    let revision = sourceRevision
    let selected = lock.map { [$0] } ?? sources
    let running = selected.filter {
      !NSRunningApplication.runningApplications(withBundleIdentifier: $0.bundleID).isEmpty
    }
    queue.async {
      var rows: [Track] = []
      var failure = false
      var safariFailed = false
      for player in running {
        do {
          let command = request?.0 == player ? request?.1 : nil
          if let track = try player.read(command, videoID: request?.2) { rows.append(track) }
        } catch {
          if player == .safari { safariFailed = true } else { failure = true }
        }
      }
      let result = rows
      let playerFailed = failure
      let hint = failure ? "Check Automation access" : "Start Music or Spotify"
      let safariHint =
        safariFailed
        ? "Check Safari Automation and JavaScript from Apple Events" : "Select a YouTube watch tab"
      DispatchQueue.main.async {
        self.busy = false
        guard revision == self.sourceRevision else {
          self.poll()
          return
        }
        let changed = self.tracks != result
        let previousMessage = self.message
        self.tracks = result
        self.sampledAt = ProcessInfo.processInfo.systemUptime
        if self.lock == .safari
          || (self.lock == nil && self.safariEnabled && result.isEmpty && !playerFailed)
        {
          self.message = safariHint
        } else {
          self.message = self.lock != nil && !playerFailed ? "Locked source offline" : hint
        }
        self.nextPoll = Date().addingTimeInterval(self.current?.pollDelay ?? 2)
        if changed || previousMessage != self.message { self.refresh() }
        if !self.pending.isEmpty { self.poll() }
      }
    }
  }
}

@main
enum Amp97App {
  @MainActor
  static func main() {
    let app = NSApplication.shared
    let desktop = Desktop()
    app.setActivationPolicy(.regular)
    app.delegate = desktop
    withExtendedLifetime(desktop) { app.run() }
  }
}
