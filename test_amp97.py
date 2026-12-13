import unittest, tempfile, zipfile
from pathlib import Path
import time
from PySide6.QtGui import QImage
from PySide6.QtWidgets import QApplication
from amp97 import Controller, skin, DEFAULT, ORBITAL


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

    def test_palette(self):
        import classic

        self.assertEqual(
            classic.read_colors("viscolor.txt", b"1,2,3, // background"), ["#010203"]
        )
        self.assertEqual(
            classic.read_colors("pledit.txt", b"[Text]\nSelectedBG=#00aaFF"),
            {"selectedbg": "#00aaFF"},
        )

    def test_orbital(self):
        from PySide6.QtCore import QSettings
        from unittest.mock import patch

        app = QApplication.instance() or QApplication([])
        with tempfile.TemporaryDirectory() as folder:
            settings = QSettings(folder + "/test.ini", QSettings.Format.IniFormat)
            with patch("amp97.QSettings", return_value=settings):
                for key, finish in ORBITAL.items():
                    settings.setValue("skin", key)
                    c = Controller(True)
                    try:
                        self.assertIs(c.finish, finish)
                        self.assertFalse(c.images)
                        for panel in c.panels:
                            for shaded in (False, True):
                                panel.shaded = shaded
                                panel.resize_panel(2.5)
                                img = panel.grab().toImage()
                                scale = panel.zoom * img.devicePixelRatio()
                                pixel = img.pixelColor(int(2 * scale), int(2 * scale))
                                self.assertEqual(pixel.name(), finish.face)
                        c.load("")
                        self.assertIs(c.finish, DEFAULT)
                        self.assertEqual(settings.value("skin"), "")
                        c.load(key)
                        self.assertEqual(settings.value("skin"), key)
                    finally:
                        c.worker.requestInterruption()
                        c.worker.wait()
                        for panel in c.panels:
                            panel.hide()

    def test_classic_controls(self):
        from PySide6.QtTest import QTest
        from PySide6.QtCore import Qt, QPoint
        from unittest.mock import Mock
        from amp97 import Panel

        app = QApplication.instance() or QApplication([])
        c = Mock(
            finish=DEFAULT,
            frame=0,
            notice_until=0,
            current=("Test", "ABC", True, 60, 180),
            lock="",
            rows=[("Test", "ABC", True, 60, 180)],
        )
        c.level.return_value = 0
        img = QImage(275, 116, QImage.Format.Format_RGB32)
        img.fill(0xFF112233)
        sheet = img.copy()
        sheet.fill(0xFFABCDEF)
        c.images = {"main.bmp": img, "text.bmp": sheet, "pledit.bmp": img}
        c.panels = [Panel(c, key) for key in ("REMOTE", "DISPLAY", "SOURCES")]
        remote = c.panels[0]
        result = remote.grab().toImage()
        factor = 2 * result.devicePixelRatio()
        self.assertEqual(result.pixel(int(112 * factor), int(28 * factor)), 0xFFABCDEF)
        for x, delta in [(120, -10), (170, 10)]:
            QTest.mouseClick(remote, Qt.MouseButton.LeftButton, pos=QPoint(2 * x, 124))
            c.jump.assert_called_with(delta)
        QTest.mouseClick(c.panels[2], Qt.MouseButton.LeftButton, pos=QPoint(60, 64))
        self.assertEqual(c.lock, "Test")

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
                self.assertEqual(
                    p.grab().width(), round(p.width() * p.devicePixelRatioF())
                )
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


class WindowsSeekTests(unittest.IsolatedAsyncioTestCase):
    async def test_relative_seek(self):
        from datetime import datetime, timedelta, timezone
        from unittest.mock import Mock, AsyncMock, patch
        from media import windows_seek

        session = Mock()
        line = session.get_timeline_properties.return_value
        line.last_updated_time = datetime(2026, 1, 1, tzinfo=timezone.utc)
        line.position = timedelta(seconds=6)
        line.min_seek_time = line.max_seek_time = line.end_time = timedelta()
        send = session.try_change_playback_position_async = AsyncMock(return_value=True)
        with patch(
            "media.time.time", return_value=line.last_updated_time.timestamp() + 4
        ):
            await windows_seek(session, True, 10, True, None)
            send.assert_awaited_with(200000000)
            await windows_seek(session, True, -10, False, None)
            send.assert_awaited_with(0)
            line.max_seek_time = timedelta(seconds=15)
            send.return_value = False
            self.assertFalse(await windows_seek(session, True, 10, True, 1))
            send.assert_awaited_with(150000000)

    def test_seek_confirmation(self):
        from media import check_seek

        jump = (0, 40, 50, True)
        self.assertIsNone(check_seek(jump, 41, 1, 1))
        self.assertEqual(check_seek(jump, 42, 2, 1), "Seek unconfirmed")
        self.assertEqual(check_seek(jump, 52, 2, 1), "Seek confirmed")
        self.assertEqual(check_seek((0, 40, 30, True), 30, 2, 0), "Seek confirmed")
        self.assertEqual(check_seek((0, 40, 50, False), 42, 2, 1), "Seek unavailable")

    async def test_apple_slider_only_when_disabled(self):
        from unittest.mock import Mock, AsyncMock, patch
        from media import windows_seek

        session = Mock(source_app_user_model_id="AppleInc.AppleMusic_test!App")
        session.try_change_playback_position_async = AsyncMock(return_value=True)
        controls = session.get_playback_info().controls
        controls.is_playback_position_enabled = False
        line = session.get_timeline_properties.return_value
        line.min_seek_time.total_seconds.return_value = 0
        line.max_seek_time.total_seconds.return_value = 240
        with patch("media.timeline", return_value=(185, 240)), patch(
            "apple_slider.seek", return_value=True
        ) as slider:
            report = Mock()
            await windows_seek(session, True, 10, True, 1, report)
            slider.assert_called_once_with(185, 240, 195)
            slider.return_value = False
            self.assertEqual(
                await windows_seek(session, True, -10, True, 1, report), (False, None)
            )
            session.try_change_playback_position_async.assert_not_awaited()
            controls.is_playback_position_enabled = True
            await windows_seek(session, True, 10, True, 1, report)
            session.try_change_playback_position_async.assert_awaited_once_with(
                1950000000
            )
