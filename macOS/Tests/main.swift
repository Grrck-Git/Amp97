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
