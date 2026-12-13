import tempfile
import unittest
from unittest.mock import patch
from PySide6.QtWidgets import QApplication
from PySide6.QtCore import QRect, QPoint, QSettings, Qt
from PySide6.QtTest import QTest
import desktop
from amp97 import Controller


class DesktopTests(unittest.TestCase):
    def test_snap(self):
        a = QRect(100, 100, 275, 116)
        screen = QRect(0, 0, 1600, 900)
        self.assertEqual(
            desktop.snap([QRect(104, 221, 275, 116)], [a], screen), QPoint(-4, -5)
        )
        self.assertEqual(
            desktop.snap([QRect(370, 98, 275, 116)], [a], screen), QPoint(5, 2)
        )
        self.assertEqual(
            desktop.snap([QRect(4, 500, 275, 116)], [], screen), QPoint(-4, 0)
        )

    def test_layout(self):
        app = QApplication.instance() or QApplication([])
        with tempfile.TemporaryDirectory() as d:
            settings = QSettings(d + "/test.ini", QSettings.Format.IniFormat)
            with patch("amp97.QSettings", return_value=settings), patch(
                "media.Worker.start"
            ):
                c = Controller(True)
                c.reset_layout()
                a, b, h = c.panels
                self.assertEqual(len(desktop.group(a, c.panels)), 3)
                for size in (1, 1.5, 2, 2.5, 3, 3.5, 4):
                    desktop.reflow([a], size)
                    self.assertEqual(a.width(), int(275 * size + 0.5))
                    with patch.object(c, "jump") as jump:
                        QTest.mouseClick(
                            a,
                            Qt.MouseButton.LeftButton,
                            pos=QPoint(round(170 * size), round(62 * size)),
                        )
                        jump.assert_called_once_with(10)
                c.reset_layout()
                desktop.reflow(c.panels, 1)
                a.shade()
                self.assertEqual(a.height(), 14)
                self.assertEqual(b.y(), a.y() + 14)
                with patch.object(c, "send") as send:
                    QTest.mouseClick(a, Qt.MouseButton.LeftButton, pos=QPoint(242, 8))
                    send.assert_called_once_with("play")
                h.hide()
                c.pin()
                self.assertFalse(h.isVisible())
                desktop.reflow(c.panels, 2.5)
                self.assertEqual(a.width(), 688)
                self.assertEqual(b.y(), a.y() + 35)
                c.save_layout()
                restored = Controller(True)
                main, display, sources = restored.panels
                self.assertTrue(main.windowFlags() & Qt.WindowType.WindowStaysOnTopHint)
                self.assertEqual(main.height(), 35)
                self.assertEqual(display.width(), 688)
                self.assertEqual(display.pos(), b.pos())
                self.assertFalse(sources.isVisible())
                for controller in (c, restored):
                    controller.timer.stop()
                    for w in controller.panels:
                        w.hide()
