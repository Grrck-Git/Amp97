# Local macOS build. Run Build Mac App.command from the source folder.
import os
audio = os.environ.get("AMP97_AUDIO") == "1"
a = Analysis(["amp97.py"],
             binaries=[("build/AmpAudio.dylib", ".")] if audio else [],
             excludes=["tkinter"] if audio else ["tkinter", "numpy"])
pyz = PYZ(a.pure)
exe = EXE(pyz, a.scripts, [], exclude_binaries=True, name="Amp97", console=False)
collection = COLLECT(exe, a.binaries, a.datas, name="Amp97")
app = BUNDLE(
    collection,
    name="Amp97.app",
    icon="build/Amp97.icns",
    bundle_identifier="co.garrick.amp97",
    version="0.7.2",
    info_plist={
        "NSAudioCaptureUsageDescription": "Amp97 analyzes system sound for live meters.",
        "NSHighResolutionCapable": True,
        "NSAppleEventsUsageDescription":
            "Amp97 reads track information and controls playback in Music, Spotify and optionally Safari.",
    },
)
