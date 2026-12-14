import unittest
from unittest.mock import patch, Mock
import safari
from media import Worker


def response(text, code=0):
    return Mock(stdout=text, stderr="", returncode=code)


@patch("media.subprocess.run")
class SafariTests(unittest.TestCase):
    def test_default_off(self, run):
        run.return_value = response("Safari")
        self.assertEqual(Worker().mac("", "", 0), [])
        run.assert_called_once()

    def test_live_and_seek(self, run):
        worker = Worker()
        worker.safari_enabled = True
        run.side_effect = [
            response("Safari"),
            response('["abc","Live",true,4,null]'),
            response("Safari"),
            response('["abc","Clip",false,25,91]'),
        ]
        self.assertEqual(worker.mac("", "", 0), [(safari.SOURCE, "Live", True, 4, 0)])
        self.assertEqual(worker.mac(safari.SOURCE, "seek", 25)[0][3], 25)
        self.assertIn('["seek", 25, "abc"]', run.call_args.args[0][-1])

    def test_disabled_events_leave_music_available(self, run):
        worker = Worker()
        worker.safari_enabled = True
        run.side_effect = [
            response("Music\nSafari"),
            response("playing\t1\t60\tSong"),
            response("", 1),
        ]
        self.assertEqual(worker.mac("Music", "pause", 0)[0][0], "Music")
        self.assertIn('["", 0, null]', run.call_args.args[0][-1])
