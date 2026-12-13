# Amp97

A desktop remote for existing players. No audio playback or capture.
## Windows x64 quick start

Extract the entire portable ZIP to a writable folder and double-click Amp97.cmd. Keep the runtime folder beside it. The console stays open for diagnostics. Start playback in your music app. Run Amp97.cmd --demo from a terminal to test without a player. Delete the extracted folder to remove the portable files. Qt preferences remain in your Windows user profile.

The GitHub source archive excludes the portable runtime. Extract all files first. Amp97.cmd can use installed 64-bit Python 3.12, 3.11 or 3.10 via py and downloads dependencies with pip.


## Run from source

Use 64-bit Python 3.12. Extract the archive and open a terminal in the folder containing amp97.py.

Windows PowerShell

```powershell
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe amp97.py
```

macOS

```sh
python3.12 -m venv .venv
.venv/bin/python -m pip install -r requirements.txt
.venv/bin/python amp97.py
```

Append `--demo` for a simulated two-track session on any platform. Run the same Python executable with `-m unittest` for smoke tests.

## Controls

Start playback in another app first. Click the track bar to seek. EQ toggles a simulated display. Click inside it to disable animation. PL toggles sources. Automatic follows the first playing session or falls back to the first available session. Click a source to lock. Drag title bars to arrange windows. Right-click for the menu. Quit via the menu or main close button to save layout.

Use SKIN or drop a trusted classic .wsz archive. Restore Amp97 from the menu. The loader reads nested, case-insensitive BMP names directly from ZIP. Classic mode uses bitmap text, digits, playback sprites, EQ and playlist frames, PLEDIT.TXT colors and VISCOLOR.TXT spectrum colors. Click eject or SKIN to change skins. The EQ sliders simulate levels and PL lists media sessions. The original playlist footer is decorative. Amp97 keeps the ten-second jump controls in the volume area. Unsupported characters use a system font. Custom regions, windowshade and Modern skins are pending. No third-party artwork included.

## Platform checks still needed

- Windows 10/11 uses GSMTC. Try Spotify, then a YouTube tab that publishes a media session. Check metadata, playback, skip and seek. Session IDs are app-level so multiple tabs from one browser can be ambiguous. Position depends on player updates.
- macOS uses AppleScript for running Music and Spotify apps. Allow Automation access if prompted. Browser support is pending. A stop command can remove a session.
- Commands depend on player support. Test source locking by starting a second player. Check the original remains selected. Test a favorite skin and compare against its original appearance.
- No volume, audio EQ, queue editing, magnetic docking or installers yet.

See [development notes](CHANGELOG.md) for changes and test coverage.
