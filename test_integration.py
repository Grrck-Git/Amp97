import unittest
from unittest.mock import MagicMock, patch
from PySide6.QtWidgets import QApplication, QWidget
from integration import Integration, Hotkeys, startup


class IntegrationTests(unittest.TestCase):
    def test_conflict(self):
        api = MagicMock()
        api.RegisterHotKey.side_effect = [True, False]
        keys = Hotkeys({"J": print, "K": print}, api)
        self.assertEqual(keys.register(), "K")
        self.assertFalse(keys.active)
        api.UnregisterHotKey.assert_called_once_with(None, 0x4100)

    def test_tray_restore(self):
        app = QApplication.instance() or QApplication([])
        c = MagicMock()
        c.panels = [QWidget() for _ in range(3)]
        for w in c.panels[:2]:
            w.show()
        with patch("integration.QSystemTrayIcon"):
            service = Integration(c)
            service.hide()
            self.assertFalse(any(w.isVisible() for w in c.panels))
            service.toggle()
            self.assertEqual([w.isVisible() for w in c.panels], [True, True, False])
            service.shutdown()
        for w in c.panels:
            w.hide()

    def test_startup(self):
        reg = MagicMock()
        with patch.dict("sys.modules", {"winreg": reg}), patch(
            "pathlib.Path.exists", return_value=True
        ):
            reg.QueryValueEx.side_effect = FileNotFoundError
            self.assertFalse(startup())
            reg.SetValueEx.assert_not_called()
            startup(True)
            command = reg.SetValueEx.call_args.args[-1]
            self.assertIn('pythonw.exe" "', command)
            reg.QueryValueEx.side_effect = None
            reg.QueryValueEx.return_value = ("different command", 1)
            startup(False)
            reg.DeleteValue.assert_not_called()
            reg.QueryValueEx.return_value = (command, 1)
            self.assertTrue(startup())
            startup(False)
            reg.DeleteValue.assert_called_once()
