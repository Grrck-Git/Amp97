import AppKit

enum Skin: String, CaseIterable {
    case classic = "Classic", day = "Daybreak", night = "Nightwatch"
    var colors: [Int] {
        switch self {
        case .classic: return [0x454960, 0x080f12, 0xd7dbea, 0x8fff70, 0xffc155]
        case .day: return [0xf0e8d6, 0x061838, 0x071b40, 0xfff4dc, 0xff9238]
        case .night: return [0x20252e, 0x070f12, 0xe0e8f0, 0x80ffac, 0xffbb39]
        }
    }
}

final class Panel: NSView {
    weak var owner: Desktop?
    var index = 0
    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let app = owner else { return }
        let track = app.current
        let colors = app.skin.colors.map { hex in
            NSColor(srgbRed: CGFloat(hex >> 16)/255, green: CGFloat((hex >> 8) & 255)/255,
                    blue: CGFloat(hex & 255)/255, alpha: 1)
        }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: Int) {
            colors[c].setFill()
            NSBezierPath(rect: NSRect(x: x, y: y, width: w, height: h)).fill()
        }
        func text(_ s: String, _ x: CGFloat, _ y: CGFloat, _ c: Int, _ size: CGFloat = 8) {
            (s as NSString).draw(at: NSPoint(x: x, y: y), withAttributes: [
                .font: NSFont.monospacedSystemFont(ofSize: size, weight: .bold),
                .foregroundColor: colors[c]
            ])
        }
        func key(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ s: String) {
            box(x, y, width, 15, 1)
            box(x, y, width-1, 14, 2)
            box(x+1, y+1, width-2, 13, 0)
            text(s, x + (width - CGFloat(s.count)*4.8)/2, y+2, 2)
        }
        func time(_ seconds: Int) -> String {
            String(format: "%02d:%02d", seconds/60, seconds%60)
        }
        func meter(_ x: CGFloat, _ bottom: CGFloat, _ step: CGFloat, _ height: CGFloat) {
            guard track?.playing == true else { return }
            for i in 0..<31 {
                let level = 7 + Int(4*sin(Double(i)*0.5 + app.phase) + 3*cos(Double(i)*4 - app.phase))
                for j in 0..<level {
                    box(x + CGFloat(i)*step, bottom - CGFloat(j+1)*height, step-0.6,
                        height*0.8, j > 10 ? 4 : 3)
                }
            }
        }
        box(0,0,275,116,0)
        box(2,2,271,12,1)
        text("≡",5,2,4)
        text("AMP97  /  " + app.windows[index].title,94,3,3)
        text("×",263,2,4)
        if app.skin == .day {
            for (i, color) in [NSColor.systemRed, .systemOrange, .systemBlue].enumerated() {
                color.setFill()
                NSBezierPath(rect: NSRect(x: 18, y: CGFloat(4+i*3), width: 49, height: 2)).fill()
            }
        }
        switch index {
        case 0:
            let pos = track?.position ?? 0
            let total = track?.duration ?? 0
            box(10,20,90,41,1)
            text(time(pos), 23,22,3,17)
            meter(14,59,2.6,1)
            box(107,20,158,30,1)
            let title = (track?.title ?? app.message).uppercased()
            let loop = title + "   •   "
            let offset = title.count > 30 ? Int(app.phase) % loop.count : 0
            text(String((loop + title).dropFirst(offset).prefix(min(30,title.count))),111,22,3)
            text(track?.player.rawValue.uppercased() ?? "NO SESSION",111,37,4)
            key(107,54,44,"-10 SEC")
            key(151,54,44,"+10 SEC")
            key(219,54,23,"EQ")
            key(242,54,23,"PL")
            box(16,75,248,5,1)
            box(16 + 219 * min(1,CGFloat(pos)/CGFloat(max(total,1))),73,29,9,4)
            for (i, s) in ["|◀","▶","Ⅱ","■","▶|"].enumerated() {
                key(16+CGFloat(i)*23,89,23,s)
            }
            key(136,89,32,"SKIN")
            box(174,89,89,15,1)
            text(time(total) + "  TOTAL",181,91,3)
        case 1:
            box(8,19,259,83,1)
            text("SIMULATED",15,23,4)
            meter(14,99,8,4)
            text("DISPLAY ONLY     NO AUDIO CAPTURE",10,103,2)
        default:
            box(6,18,263,92,1)
            for (i,name) in ["Automatic","Music","Spotify"].enumerated() {
                let selected = i == 0 ? app.lock == nil : app.lock?.rawValue == name
                text((selected ? "> " : "  ") + name,12,23+CGFloat(i)*16,selected ? 4 : 3)
            }
            text("SELECT SOURCE",12,94,4)
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if let menu = owner?.options { NSMenu.popUpContextMenu(menu, with: event, for: self) }
    }

    override func mouseDown(with event: NSEvent) {
        guard let app = owner else { return }
        let p = convert(event.locationInWindow, from: nil)
        let x = p.x, y = p.y
        if y < 15 {
            if x < 16 { rightMouseDown(with: event) }
            else if x >= 260 {
                if index == 0 { NSApp.terminate(nil) } else { window?.orderOut(nil) }
            } else { window?.performDrag(with: event) }
        } else if index == 2 && y >= 20 && y < 68 {
            let row = Int((y-20)/16)
            app.lock = row == 0 ? nil : Player.allCases[row-1]
            app.refresh()
        } else if index == 0 {
            if (54..<69).contains(y) {
                if x >= 219 && x < 265 { app.toggle(x < 242 ? 1 : 2) }
                else if x >= 107 && x < 195 { app.seek((app.current?.position ?? 0) + (x < 151 ? -10 : 10)) }
            } else if y >= 72 && y < 84 && x >= 16 && x <= 264 {
                app.seek(Int((x-16)/248 * CGFloat(app.current?.duration ?? 0)))
            } else if y >= 88 && y < 105 {
                if x >= 136 && x < 168 { rightMouseDown(with: event) }
                else if x >= 16 && x < 131 {
                    let actions: [Command] = [.previous,.play,.pause,.stop,.next]
                    app.send(actions[Int((x-16)/23)])
                }
            }
        }
    }
}

final class Desktop: NSObject, NSApplicationDelegate {
    var windows: [NSWindow] = []
    let options = NSMenu()
    var skin = Skin(rawValue: UserDefaults.standard.string(forKey:"skin") ?? "") ?? .classic
    var lock: Player?
    var tracks: [Track] = []
    var phase = 0.0
    var message = "Start Music or Spotify"
    var current: Track? {
        if let player = lock { return tracks.first { $0.player == player } }
        return tracks.first { $0.playing } ?? tracks.first
    }
    private let queue = DispatchQueue(label:"co.garrick.amp97.players")
    private var busy = false
    private var nextPoll = Date.distantPast
    private var pending: [(Player,Command)] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let bar = NSMenu()
        let root = bar.addItem(withTitle:"Amp97",action:nil,keyEquivalent:"")
        root.submenu = options
        NSApp.mainMenu = bar
        for name in Skin.allCases.map({ $0.rawValue }) + ["Display","Sources","Reset layout","Quit"] {
            let item = options.addItem(withTitle:name, action:#selector(choose(_:)), keyEquivalent:name == "Quit" ? "q" : "")
            item.target = self
        }
        for (i,name) in ["REMOTE","DISPLAY","SOURCES"].enumerated() {
            let w = NSWindow(contentRect:.zero,styleMask:.borderless,backing:.buffered,defer:false)
            w.title = name
            w.isReleasedWhenClosed = false
            let panel = Panel(frame:.zero)
            panel.index = i
            panel.owner = self
            w.contentView = panel
            windows.append(w)
        }
        layout()
        NSApp.activate(ignoringOtherApps:true)
        poll()
        Timer.scheduledTimer(withTimeInterval:0.12,repeats:true) { [weak self] _ in
            guard let app = self else { return }
            if Date() >= app.nextPoll { app.poll() }
            if app.current?.playing == true || (app.current?.title.count ?? 0) > 30 {
                app.phase += 0.42
                app.refresh()
            }
        }
    }

    func layout() {
        let area = NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:900,height:900)
        let zoom = min(2.5, area.height/348, area.width/275)
        for (i,w) in windows.enumerated() {
            w.setFrame(NSRect(x:area.midX-137.5*zoom,y:area.midY+(58-CGFloat(i)*116)*zoom,
                              width:275*zoom,height:116*zoom),display:false)
            w.contentView?.bounds = NSRect(x:0,y:0,width:275,height:116)
            w.orderFrontRegardless()
        }
    }

    @objc func choose(_ item: NSMenuItem) {
        switch item.title {
        case "Quit": NSApp.terminate(nil)
        case "Display": toggle(1)
        case "Sources": toggle(2)
        case "Reset layout": layout()
        default:
            skin = Skin(rawValue:item.title) ?? .classic
            UserDefaults.standard.set(skin.rawValue,forKey:"skin")
            refresh()
        }
    }

    func toggle(_ i: Int) {
        let w = windows[i]
        if w.isVisible { w.orderOut(nil) } else { w.orderFrontRegardless() }
    }

    func refresh() {
        for w in windows where w.isVisible { w.contentView?.needsDisplay = true }
    }

    func seek(_ value: Int) {
        if let track = current, track.duration > 0 { send(.seek(max(0,min(value,track.duration)))) }
    }

    func send(_ command: Command) {
        guard let player = current?.player else { return }
        pending.append((player,command))
        poll()
    }

    func poll() {
        guard !busy else { return }
        busy = true
        let request = pending.isEmpty ? nil : pending.removeFirst()
        let running = Player.allCases.filter {
            !NSRunningApplication.runningApplications(withBundleIdentifier:$0.bundleID).isEmpty
        }
        queue.async {
            var rows: [Track] = []
            var failure = false
            for player in running {
                do {
                    let command = request?.0 == player ? request?.1 : nil
                    if let track = try player.read(command) { rows.append(track) }
                } catch { failure = true }
            }
            let result = rows
            let hint = failure ? "Check Automation access" : "Start Music or Spotify"
            DispatchQueue.main.async {
                self.tracks = result
                self.message = hint
                self.nextPoll = Date().addingTimeInterval(self.current?.playing == true ? 0.8 : 2)
                self.busy = false
                self.refresh()
                if !self.pending.isEmpty { self.poll() }
            }
        }
    }
}

let app = NSApplication.shared
let desktop = Desktop()
app.setActivationPolicy(.regular)
app.delegate = desktop
app.run()
