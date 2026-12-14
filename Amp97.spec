# Local macOS build. Run Build Mac App.command from the source folder.
a = Analysis(["amp97.py"], excludes=["tkinter", "numpy"])
pyz = PYZ(a.pure)
exe = EXE(pyz, a.scripts, [], exclude_binaries=True, name="Amp97", console=False)
collection = COLLECT(exe, a.binaries, a.datas, name="Amp97")
app = BUNDLE(
    collection,
    name="Amp97.app",
    icon="build/Amp97.icns",
    bundle_identifier="co.garrick.amp97",
    version="0.6.2",
    info_plist={
        "NSHighResolutionCapable": True,
        "NSAppleEventsUsageDescription":
            "Amp97 reads track information and controls playback in Music and Spotify.",
    },
)
