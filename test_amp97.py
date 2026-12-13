import unittest, tempfile, zipfile
from pathlib import Path
import time
from PySide6.QtGui import QImage
from PySide6.QtWidgets import QApplication
from amp97 import Controller, skin


class Tests(unittest.TestCase):
    def test_skin(self):
        with tempfile.TemporaryDirectory() as d:
            bmp = Path(d) / "main.bmp"
            img = QImage(275, 116, QImage.Format.Format_RGB32)
            img.fill(0xFF112233)
            assert img.save(str(bmp))
            path = Path(d) / "test.wsz"
            with zipfile.ZipFile(path, "w") as z:
                z.write(bmp, "Test/MAIN.BMP")
            self.assertEqual(skin(path)["main.bmp"].pixel(1, 1), 0xFF112233)
            with zipfile.ZipFile(path, "w") as z:
                z.writestr("MAIN.BMP", b"bad")
            with self.assertRaises(ValueError):
                skin(path)

    def test_demo(self):
        app = QApplication.instance() or QApplication([])
        c = Controller(True)
        try:
            for _ in range(100):
                app.processEvents()
                if c.current[2]:
                    break
                time.sleep(0.02)
            self.assertTrue(c.current[2])
            for i, p in enumerate(c.panels):
                self.assertEqual(p.grab().width(), 550)
            c.send("pause")
            c.seek(100)
            for _ in range(100):
                app.processEvents()
                if c.current[2:4] == (False, 100):
                    break
                time.sleep(0.02)
            self.assertEqual(c.current[2:4], (False, 100))
            c.panels[1].show()
            c.toggle(1)
            self.assertFalse(c.panels[1].isVisible())
        finally:
            c.worker.requestInterruption()
            c.worker.wait()
