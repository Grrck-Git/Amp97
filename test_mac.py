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
        self.assertEqual(
            rows,
            [
                ("Music", "Artist - Track", False, 2.5, 220.5),
                ("Spotify", "Song", True, 32, 180),
            ],
        )
        self.assertNotIn("set player position", run.call_args_list[1].args[0][-1])
        self.assertIn("set player position to 32", run.call_args.args[0][-1])

    def test_permission_isolation(self, run):
        run.side_effect = [
            result("Music\nSpotify"),
            result(error="Denied (-1743)"),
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

    def test_discovery_cache_and_targeted_command(self, run):
        worker = Worker()
        run.side_effect = [
            result("Music\nSpotify"),
            result("playing\t10\t100\tOne"),
            result("paused\t20\t200000\tTwo"),
            result("playing\t20\t200000\tTwo"),
            result("Music"),
            result("paused\t11\t100\tOne"),
        ]
        with patch("media.time.monotonic", side_effect=[0, 1, 4]):
            worker.mac("", "", 0)
            rows = worker.mac("Spotify", "play", 0)
            self.assertEqual(run.call_count, 4)
            self.assertEqual([r[0] for r in rows], ["Music", "Spotify"])
            self.assertTrue(rows[1][2])
            self.assertIn('tell application "Spotify"', run.call_args.args[0][-1])
            self.assertEqual(len(worker.mac("", "", 0)), 1)

    def test_idle_intervals(self, run):
        worker = Worker()
        self.assertEqual(worker.mac_delay([]), 2)
        self.assertEqual(worker.mac_delay([("Music", "", True, 0, 0)]), 0.8)
        worker.hidden = True
        self.assertEqual(worker.mac_delay([]), 6)

    def test_command_wakes_hidden_worker(self, run):
        from threading import Event

        worker = Worker()
        worker.hidden = True
        ready, received = Event(), Event()

        def poll(source, action, value):
            (received if action == "play" else ready).set()
            return []

        with patch("media.sys.platform", "darwin"), patch.object(worker, "mac", poll):
            worker.start()
            try:
                self.assertTrue(ready.wait(1))
                worker.commands.put(("Music", "play", 0))
                self.assertTrue(received.wait(1))
            finally:
                worker.requestInterruption()
                self.assertTrue(worker.wait(1000))
