import Foundation

enum Player: String, CaseIterable {
  case music = "Music"
  case spotify = "Spotify"
  case safari = "YouTube · Safari"

  var bundleID: String {
    switch self {
    case .music: return "com.apple.Music"
    case .spotify: return "com.spotify.client"
    case .safari: return "com.apple.Safari"
    }
  }

  static func sources(safariEnabled: Bool) -> [Player] {
    safariEnabled ? allCases : [.music, .spotify]
  }

  // Called on a serial worker. Only fixed commands and integers enter the script.
  func read(_ command: Command? = nil, videoID: String? = nil) throws -> Track? {
    let process = Process()
    let output = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    if self == .safari {
      guard UserDefaults.standard.bool(forKey: "safariEnabled") else { return nil }
      process.arguments = [
        "-e", YouTube.appleScript, try YouTube.script(command, expected: videoID),
      ]
    } else {
      process.arguments = [
        "-e",
        """
        if application "\(rawValue)" is running then
            tell application "\(rawValue)"
                with timeout of 5 seconds
                    \(command?.script(for: self) ?? "")
                    set statusText to player state as text
                    if statusText is "stopped" then return ""
                    set trackTitle to name of current track as text
                    try
                        set performer to artist of current track
                        if performer is not missing value and performer is not "" then set trackTitle to performer & " - " & trackTitle
                    end try
                    set elapsedSeconds to 0
                    set trackLength to 0
                    try
                        set elapsedSeconds to player position as real
                    end try
                    try
                        set trackLength to duration of current track as real
                    end try
                    return statusText & tab & (elapsedSeconds as text) & tab & (trackLength as text) & tab & trackTitle
                end timeout
            end tell
        end if
        """,
      ]
    }
    try process.run()
    let data = output.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw CocoaError(.fileReadUnknown) }
    if self == .safari { return try Track.youtube(data) }
    return Track(self, String(decoding: data, as: UTF8.self))
  }
}

enum Command {
  case previous, play, pause, stop, next
  case seek(Int)

  func script(for player: Player) -> String {
    switch self {
    case .previous: return "previous track"
    case .play: return "play"
    case .pause: return "pause"
    case .stop: return player == .spotify ? "pause" : "stop"
    case .next: return "next track"
    case .seek(let value): return "set player position to \(max(0, value))"
    }
  }
}

struct Track: Equatable {
  let player: Player
  let title: String
  let playing: Bool
  let position: Int
  let duration: Int
  let videoID: String?

  private init(video: YouTube.Metadata) {
    player = .safari
    title = String(video.title.prefix(512))
    playing = video.playing
    videoID = video.id
    func seconds(_ number: Double?) -> Int {
      guard let n = number, n.isFinite, n >= 0, n < 1e9 else { return 0 }
      return Int(n)
    }
    position = seconds(video.position)
    duration = seconds(video.duration)
  }

  static func youtube(_ data: Data) throws -> Track? {
    if data.allSatisfy({ $0 == 10 || $0 == 13 || $0 == 32 }) { return nil }
    let video = try JSONDecoder().decode(YouTube.Metadata.self, from: data)
    guard !video.id.isEmpty, video.id.count <= 128 else { return nil }
    return Track(video: video)
  }

  init?(_ player: Player, _ line: String) {
    let parts = line.trimmingCharacters(in: .newlines).split(separator: "\t", maxSplits: 3)
    guard parts.count == 4 else { return nil }
    func seconds(_ part: Substring, divisor: Double = 1) -> Int {
      let value = (Double(part.replacingOccurrences(of: ",", with: ".")) ?? 0) / divisor
      return value.isFinite && value >= 0 && value < 1e9 ? Int(value) : 0
    }
    self.player = player
    videoID = nil
    title = String(parts[3])
    playing = parts[0] == "playing"
    position = seconds(parts[1])
    duration = seconds(parts[2], divisor: player == .spotify ? 1000 : 1)
  }
}

enum YouTube {
  struct Metadata: Decodable {
    let id, title: String
    let playing: Bool
    let position, duration: Double?
  }

  // The URL is checked before scripting and checked again inside the page.
  static let appleScript = """
    on run argv
        set jsCode to item 1 of argv
        if application "Safari" is not running then return ""
        tell application "Safari"
            if (count of windows) is 0 then return ""
            set targetTab to current tab of front window
            set addressText to URL of targetTab
            if addressText is missing value then return ""
            if addressText starts with "https://www.youtube.com/watch?" or addressText starts with "https://youtube.com/watch?" then
                with timeout of 5 seconds
                    return do JavaScript jsCode in targetTab
                end timeout
            end if
            return ""
        end tell
    end run
    """
  static let playerScript = #"""
    ((action, position, expected) => {
      if (!['https://www.youtube.com','https://youtube.com'].includes(location.origin)) return '';
      const video = document.querySelector('#movie_player video.html5-main-video');
      if (!video || !video.readyState) return '';
      const id = new URL(location.href).searchParams.get('v');
      if (!id || id.length > 128 || location.pathname !== '/watch') return '';
      if (action && expected === id) {
        switch (action) {
          case 'play': video.play().catch(() => {}); break;
          case 'pause': video.pause(); break;
          case 'stop': video.pause(); video.currentTime = 0; break;
          case 'seek': if (Number.isFinite(video.duration))
            video.currentTime = Math.min(position, video.duration);
            break;
          case 'next': case 'previous':
            const button = document.querySelector('#movie_player .ytp-' +
              (action === 'next' ? 'next' : 'prev') + '-button');
            if (button && button.offsetWidth && button.getAttribute('aria-disabled') !== 'true')
              button.click();
            break;
        }
      }
      const title = document.querySelector('ytd-watch-metadata h1')?.textContent.trim()
        || document.title.replace(/ - YouTube$/, '');
      return JSON.stringify({id, title:title.slice(0,512), playing:!video.paused && !video.ended,
        position:video.currentTime, duration:video.duration});
    })
    """#

  static func script(_ command: Command?, expected: String?) throws -> String {
    var position = 0
    let action: String
    switch command {
    case .play: action = "play"
    case .pause: action = "pause"
    case .stop: action = "stop"
    case .next: action = "next"
    case .previous: action = "previous"
    case .seek(let value):
      action = "seek"
      position = max(0, value)
    case nil: action = ""
    }
    // Never interpolate unescaped page content into executable code.
    let args = try JSONSerialization.data(
      withJSONObject: [action, position, expected ?? ""] as [Any])
    return playerScript + "(..." + String(decoding: args, as: UTF8.self) + ")"
  }
}

extension Track {
  // Keep the source snapshot immutable. A fresh response resets the time anchor.
  func elapsed(after interval: TimeInterval) -> Int {
    guard playing, duration > 0 else { return position }
    return min(duration, position + Int(max(0, min(3, interval))))
  }

  var pollDelay: TimeInterval {
    guard playing else { return 2 }
    return duration > 0 && duration - position <= 3 ? 0.8 : 2
  }
}
