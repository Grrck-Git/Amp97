import sys
import unittest
from unittest.mock import MagicMock, patch
import visual


class VisualTests(unittest.TestCase):
    def test_signal(self):
        try:
            import numpy as np
        except ImportError:
            self.skipTest("Install NumPy for DSP tests")
        self.assertEqual(visual.analyze(bytes(8192), 2, 48000), visual.EMPTY)
        peaks = []
        for hz in (150, 1000, 8000):
            tone = np.sin(np.arange(2048) * 2 * np.pi * hz / 48000) * 10000
            raw = np.column_stack((tone, -tone)).astype("<i2").tobytes()
            bars, trace = visual.analyze(raw, 2, 48000)
            peaks.append(bars.index(max(bars)))
            self.assertGreater(max(trace), 0.9)
            self.assertEqual(len(trace), 248)
        self.assertLess(peaks[0], peaks[1])
        self.assertLess(peaks[1], peaks[2])

    def test_reject_input(self):
        pa = MagicMock()
        audio = pa.PyAudio.return_value.__enter__.return_value
        audio.get_default_wasapi_loopback.return_value = {"isLoopbackDevice": False}
        with patch.dict(sys.modules, {"pyaudiowpatch": pa}):
            capture = visual.Capture()
            capture.run()
        audio.open.assert_not_called()
        self.assertTrue(capture.error)

    def test_fallback(self):
        from PySide6.QtWidgets import QApplication
        from amp97 import Controller

        app = QApplication.instance() or QApplication([])
        with patch("amp97.QSettings") as settings, patch("media.Worker.start"), patch(
            "visual.Capture"
        ) as capture:
            settings.return_value.value.side_effect = (
                lambda key, default=None, **kwargs: default
            )
            settings.return_value.contains.return_value = False
            c = Controller(True)
            c.set_mode("Live spectrum")
            capture.return_value.error = "No loopback"
            c.tick()
            self.assertEqual(c.mode, "Simulated")
            capture.return_value.stop.set.assert_called_once()
            c.set_mode("Off")
            self.assertEqual(c.level(2), 0)
            c.timer.stop()
            for w in c.panels:
                w.hide()
