import math
import unittest
from unittest.mock import Mock, patch

import mac_audio
import visual


@patch("mac_audio.library")
class MacAudioTests(unittest.TestCase):
    def test_meter(self, library):
        try:
            import numpy
        except ImportError:
            self.skipTest("DSP tests require NumPy")
        lib = library.return_value
        worker = Mock()
        worker.stop.wait.side_effect = [False, False, True]

        def read(handle, data):
            for i in range(len(data)):
                data[i] = int(22000 * math.sin(i * math.pi / 24))
            return 2

        lib.amp_read.side_effect = read
        mac_audio.capture(worker)
        bars, trace = worker.latest
        self.assertEqual((len(bars), len(trace)), (31, 248))
        self.assertGreater(max(bars), 10)
        self.assertGreater(max(trace), 0.9)
        lib.amp_stop.assert_called_once_with(lib.amp_start.return_value)

    def test_denied(self, library):
        lib = library.return_value
        lib.amp_read.return_value = -1
        worker = visual.Capture()
        with patch("visual.sys.platform", "darwin"):
            worker.run()
        self.assertIn("access", worker.error)
        self.assertEqual(worker.latest, visual.EMPTY)
        lib.amp_stop.assert_called_once()

    def test_stop_while_starting(self, library):
        lib = library.return_value
        lib.amp_read.return_value = 0
        worker = Mock()
        worker.stop.wait.side_effect = [False, True]
        mac_audio.capture(worker)
        lib.amp_stop.assert_called_once_with(lib.amp_start.return_value)
