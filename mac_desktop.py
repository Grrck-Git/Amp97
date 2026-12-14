"""macOS desktop helpers. No shell interpolation or administrator access."""

import os
from pathlib import Path
import plistlib
import subprocess
import sys

LABEL = "co.garrick.amp97.login"


def login(enabled=None):
    folder = Path.home() / "Library/LaunchAgents"
    path = folder / (LABEL + ".plist")
    if path.is_symlink():
        raise OSError("Unexpected login item link")
    if path.exists():
        try:
            data = plistlib.loads(path.read_bytes())
        except (ValueError, plistlib.InvalidFileException) as exc:
            raise OSError("Invalid login item") from exc
        if not isinstance(data, dict) or data.get("Label") != LABEL:
            raise OSError("Another login item uses this filename")
        if enabled is False:
            path.unlink()
            return False
        return True
    if not enabled:
        return False
    bundle = Path(sys.executable).resolve().parents[2]
    if bundle.name != "Amp97.app" or "AppTranslocation" in bundle.parts:
        raise OSError("Move Amp97.app to Applications and reopen it first.")
    folder.mkdir(parents=True, exist_ok=True)
    payload = plistlib.dumps(
        {
            "Label": LABEL,
            "ProgramArguments": ["/usr/bin/open", "-g", str(bundle)],
            "RunAtLoad": True,
        }
    )
    with path.open("xb") as file:
        file.write(payload)
    return True


def resident():
    try:
        output = subprocess.check_output(
            ["/bin/ps", "-o", "rss=", "-p", str(os.getpid())], timeout=2
        )
        return f"{int(output)/1024:.1f} MiB"
    except (OSError, subprocess.SubprocessError, ValueError):
        return "Unavailable"
