import plistlib
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import mac_desktop as mac


class DesktopTests(unittest.TestCase):
    def test_login(self):
        with TemporaryDirectory() as root, patch.object(
            Path, "home", return_value=Path(root)
        ), patch("sys.executable", "/My Apps/Amp97.app/Contents/MacOS/Amp97"):
            self.assertFalse(mac.login())
            self.assertTrue(mac.login(True))
            self.assertTrue(mac.login())
            path = Path(root) / "Library/LaunchAgents" / (mac.LABEL + ".plist")
            item = plistlib.loads(path.read_bytes())
            self.assertEqual(
                item["ProgramArguments"], ["/usr/bin/open", "-g", "/My Apps/Amp97.app"]
            )
            self.assertTrue(item["RunAtLoad"])
            self.assertFalse(mac.login(False))
            self.assertFalse(path.exists())
            path.write_bytes(plistlib.dumps({"Label": "another.app"}))
            with self.assertRaises(OSError):
                mac.login(False)
            self.assertTrue(path.exists())

    @patch("mac_desktop.subprocess.check_output")
    def test_memory(self, ps):
        ps.return_value = b"  76800"
        self.assertEqual(mac.resident(), "75.0 MiB")
        ps.side_effect = OSError()
        self.assertEqual(mac.resident(), "Unavailable")
