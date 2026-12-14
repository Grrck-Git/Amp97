import Foundation

enum Player: String, CaseIterable {
    case music = "Music", spotify = "Spotify"

    var bundleID: String {
        self == .music ? "com.apple.Music" : "com.spotify.client"
    }

    // Called on a serial worker. Only fixed commands and integers enter the script.
    func read(_ command: Command? = nil) throws -> Track? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.arguments = ["-e", """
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
        """]
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.fileReadUnknown) }
        return Track(self, String(decoding: data, as: UTF8.self))
    }
}

enum Command {
    case previous, play, pause, stop, next, seek(Int)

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

    init?(_ player: Player, _ line: String) {
        let parts = line.trimmingCharacters(in: .newlines).split(separator: "\t", maxSplits: 3)
        guard parts.count == 4 else { return nil }
        func seconds(_ part: Substring, divisor: Double = 1) -> Int {
            let value = (Double(part.replacingOccurrences(of: ",", with: ".")) ?? 0) / divisor
            return value.isFinite && value >= 0 && value < 1e9 ? Int(value) : 0
        }
        self.player = player
        title = String(parts[3])
        playing = parts[0] == "playing"
        position = seconds(parts[1])
        duration = seconds(parts[2], divisor: player == .spotify ? 1000 : 1)
    }
}
