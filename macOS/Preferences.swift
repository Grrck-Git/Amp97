import AppKit
import ServiceManagement

@MainActor
final class Preferences: NSObject, NSWindowDelegate {
  private weak var desktop: Desktop?
  private let window = NSWindow(
    contentRect: NSRect(x: 0, y: 0, width: 430, height: 377),
    styleMask: [.titled, .closable], backing: .buffered, defer: false)
  private let scale = NSPopUpButton(frame: .zero, pullsDown: false)
  private let mode = NSPopUpButton(frame: .zero, pullsDown: false)
  private var switches: [NSButton] = []
  private let login = NSButton(checkboxWithTitle: "Launch at login", target: nil, action: nil)
  private let usage = NSTextField(labelWithString: "")
  private var timer: Timer?
  private var previous: UsageSample?
  private var updatingLogin = false

  init(_ desktop: Desktop) {
    self.desktop = desktop
    super.init()
    window.title = "Amp97 Preferences"
    window.isReleasedWhenClosed = false
    window.delegate = self
    window.center()
    func add(_ view: NSView, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
      view.frame = NSRect(x: x, y: y, width: w, height: h)
      window.contentView?.addSubview(view)
    }
    func heading(_ title: String, _ y: Int) {
      let label = NSTextField(labelWithString: title)
      label.font = .boldSystemFont(ofSize: 13)
      add(label, 22, y, 380, 20)
    }
    heading("Interface", 340)
    for (i, title) in ["Menu bar mode", "Always on top", "YouTube in Safari"].enumerated() {
      let button = NSButton(checkboxWithTitle: title, target: self, action: #selector(toggle(_:)))
      switches.append(button)
      add(button, 22, 310 - i * 28, 177, 22)
    }
    for (i, popup) in [scale, mode].enumerated() {
      popup.target = self
      popup.action = #selector(change(_:))
      add(popup, 217, 306 - i * 40, 194, 28)
    }
    scale.addItems(withTitles: Dock.scales.map { String(format: "Scale %g×", Double($0)) })
    mode.addItems(withTitles: MeterMode.allCases.map { $0.rawValue })
    heading("Startup", 216)
    login.target = self
    login.action = #selector(changeLogin(_:))
    add(login, 22, 185, 196, 24)
    let manage = NSButton(title: "Login Items…", target: self, action: #selector(manageLogin))
    add(manage, 245, 182, 165, 30)
    heading("Resource usage", 142)
    usage.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
    usage.maximumNumberOfLines = 3
    add(usage, 22, 78, 395, 61)
    let note = NSTextField(
      wrappingLabelWithString:
        "CPU is measured per logical core. Helper CPU includes completed playback commands and media checks."
    )
    note.font = .systemFont(ofSize: 11)
    note.textColor = .secondaryLabelColor
    add(note, 22, 37, 386, 38)
    let about = NSButton(title: "About Amp97", target: self, action: #selector(showAbout))
    add(about, 257, 7, 153, 28)
  }

  func show() {
    sync()
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    if timer == nil {
      sample()
      timer = Timer.scheduledTimer(
        timeInterval: 2, target: self, selector: #selector(tick(_:)), userInfo: nil, repeats: true)
      timer?.tolerance = 0.2
    }
  }

  func windowWillClose(_ notification: Notification) {
    timer?.invalidate()
    timer = nil
    previous = nil
  }

  func windowDidBecomeKey(_ notification: Notification) { sync() }

  func sync() {
    guard let desktop else { return }
    for button in switches {
      button.state = desktop.options.item(withTitle: button.title)?.state ?? .off
    }
    switches[1].isEnabled = !desktop.menuBarMode
    scale.selectItem(
      withTitle: desktop.options.items.first {
        $0.representedObject is NSNumber && $0.state == .on
      }?.title ?? "")
    mode.selectItem(withTitle: desktop.meterMode.rawValue)
    let status = SMAppService.mainApp.status
    login.state = status == .enabled ? .on : .off
    login.title = status == .requiresApproval ? "Approve in Login Items" : "Launch at login"
    login.isEnabled = !updatingLogin
    window.level = switches[1].state == .on && !desktop.menuBarMode ? .floating : .normal
  }

  @objc private func toggle(_ button: NSButton) {
    if let item = desktop?.options.item(withTitle: button.title) { desktop?.choose(item) }
  }

  @objc private func change(_ popup: NSPopUpButton) {
    guard let desktop, let name = popup.titleOfSelectedItem else { return }
    let menu =
      popup === scale ? desktop.options : desktop.options.item(withTitle: "Visualization")?.submenu
    if let item = menu?.item(withTitle: name) { desktop.choose(item) }
  }

  @objc private func manageLogin() { SMAppService.openSystemSettingsLoginItems() }

  @objc private func changeLogin(_ sender: NSButton) {
    let service = SMAppService.mainApp
    if service.status == .requiresApproval {
      manageLogin()
      sync()
      return
    }
    let enable = sender.state == .on
    updatingLogin = true
    sender.isEnabled = false
    Task { @MainActor in
      defer {
        updatingLogin = false
        sync()
      }
      do {
        if enable {
          let parent = Bundle.main.bundleURL.deletingLastPathComponent().standardizedFileURL.path
          guard parent == "/Applications" || parent == NSHomeDirectory() + "/Applications" else {
            let alert = NSAlert()
            alert.messageText = "Install Amp97 first"
            alert.informativeText =
              "Open the exported copy in Applications to register it for login. This keeps macOS from starting an Xcode build."
            alert.runModal()
            return
          }
          try service.register()
          if service.status == .requiresApproval { manageLogin() }
        } else {
          try await service.unregister()
        }
      } catch { NSAlert(error: error).runModal() }
    }
  }

  @objc private func tick(_ timer: Timer) { sample() }

  private func sample() {
    guard window.isVisible && !NSApp.isHidden else {
      previous = nil
      return
    }
    let now = UsageSample(
      time: ProcessInfo.processInfo.systemUptime, cpu: amp_cpu_seconds(0),
      helpers: amp_cpu_seconds(1))
    let memory = amp_resident_mib()
    let ram = memory < 0 ? "Unavailable" : String(format: "%.1f MiB", memory)
    usage.stringValue =
      "Amp97 CPU     " + now.percent(since: previous, helpers: false) + "\nHelper CPU     "
      + now.percent(since: previous, helpers: true) + "\nResident memory     " + ram
    previous = now
  }

  @objc func showAbout() {
    let credits = NSAttributedString(
      string:
        "Native Mac preview by Garrick.co, built with Codex.\nMIT License · © 2026 Garrick.co\nIndependent of Winamp and Nullsoft.\nImported skins belong to their creators.\nNo llamas’ asses were harmed.",
      attributes: [.foregroundColor: NSColor.labelColor, .font: NSFont.systemFont(ofSize: 12)])
    NSApp.activate(ignoringOtherApps: true)
    NSApp.orderFrontStandardAboutPanel(options: [.credits: credits, .applicationName: "Amp97"])
  }
}
