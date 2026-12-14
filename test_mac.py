import unittest
from unittest.mock import Mock, patch

from media import Worker


def result(text="", error=""):
    return Mock(stdout=text, stderr=error, returncode=int(bool(error)))


@patch("media.subprocess.run")
class MacTests(unittest.TestCase):
    def test_closed_players(self, run):
        run.return_value = result("/Applications/Spotify Helper\n")
        self.assertEqual(Worker().mac("", "", 0), [])
        run.assert_called_once()

    def test_both_players(self, run):
        run.side_effect = [
            result("/System/Applications/Music.app/Contents/MacOS/Music\nSpotify\n"),
            result("paused\t2,5\t220,5\tArtist - Track\n"),
            result("playing\t32\t180000\tSong\n"),
        ]
        rows = Worker().mac("Spotify", "seek", 32)
        self.assertEqual(rows, [
            ("Music", "Artist - Track", False, 2.5, 220.5),
            ("Spotify", "Song", True, 32, 180),
        ])
        self.assertNotIn("set player position", run.call_args_list[1].args[0][-1])
        self.assertIn("set player position to 32", run.call_args.args[0][-1])

    def test_permission_isolation(self, run):
        run.side_effect = [
            result("Music\nSpotify"), result(error="Denied (-1743)"),
            result("playing\t0\t0\tRadio"),
        ]
        worker = Worker()
        notices = []
        worker.notice.connect(notices.append)
        self.assertEqual(worker.mac("", "", 0)[0][0], "Spotify")
        self.assertIn("Automation", notices[0])

    def test_permission_denied(self, run):
        run.side_effect = [result("Music"), result(error="Denied (-1743)")]
        with self.assertRaisesRegex(RuntimeError, "Automation"):
            Worker().mac("", "", 0)
