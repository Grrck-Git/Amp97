# Amp97

A desktop remote for existing players. Optional Windows output visualization. Amp97 never plays audio.
## Windows x64 quick start

Extract the entire portable ZIP to a writable folder and double-click Amp97.cmd. Keep the runtime folder beside it. The setup console closes when the graphical app starts. Use Amp97.cmd --debug for diagnostics. Start playback in your music app. Run Amp97.cmd --demo from a terminal to test without a player. Delete the extracted folder to remove the portable files. Qt preferences remain in your Windows user profile.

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

## Performance checks

Quit older copies first. Windows prevents duplicate normal launches of this version. Run Minimal.cmd for a comparison without audio capture, tray, global shortcuts or the Apple Music slider workaround. It still uses Windows media sessions. Close it and run Amp97.cmd to restore normal functionality.

Right-click a panel and select Resource usage after about 10 seconds. CPU is the rolling process average as a percentage of one logical core. Task Manager usually divides this by logical processor count. The Windows working set includes shared pages. These numbers exclude setup and child processes such as the short-lived PowerShell helper used for Apple Music seeks.

## Visualization

Right-click any window and choose Visualization. Simulated is the default. Live spectrum and Live oscilloscope use Windows WASAPI loopback on the default output device, including audio from other apps. Samples stay in memory. Amp97 never selects a microphone, saves audio or sends it anywhere. Click the small visualization or display panel to toggle off and back on. Hiding EQ alone keeps the main player visualization running. Amp97 remembers the selected mode. Selecting a live mode also enables output capture on subsequent launches, including Windows sign-in. Capture pauses when neither the player nor display meter is visible, including while hidden in the tray. It resumes when a meter returns. Choose Off to stop it.

If capture fails, Amp97 switches to simulation. Silence or protected playback may give a flat display. After changing output devices, switch Off and reselect live mode. Use the source launcher to install dependencies. Older portable runtimes lack the new libraries.

## Windows desktop integration

Run Amp97.cmd first. Right-click a panel to choose Hide in tray or toggle Minimize to tray (on by default when a tray exists). Click the tray icon to hide or restore the open panels. Right-click it for playback, visualization off or Quit. Closing the main panel still quits.

Global shortcuts are optional and off by default. Hold Ctrl+Alt with J for previous, K for play/pause, L for next or A to show/hide. If another app owns a shortcut, the set stays off.

Start at Windows sign-in is optional and off by default. It registers pythonw.exe and this copy of amp97.py in the current user's Windows Run key. Turn it off before moving or deleting this folder and enable it again from the new location. The shortcut and startup settings are unavailable in demo mode.

## Desktop controls

- Drag a title bar near another window or a screen edge to snap within 12 desktop pixels. Touching panels move together. Shift-drag moves just one panel. Hold Alt while dragging to skip snapping.
- Double-click the middle of any title bar to toggle its 14-pixel windowshade. The compact remote keeps previous, play/pause and next. Compact bars use Amp97 styling with every skin.
- Right-click any panel for Windowshade, Scale (1× to 4× in 0.5× steps), Always on top and Reset layout. Scale and pinning apply to all panels.
- Quit from the menu or close the main player to save positions, visibility, scale, pinning and individual shades. Reset layout restores a visible stack on the main player's screen. Large scales can exceed your desktop height.

## Controls

Start playback in another app first. Click the track bar to seek. EQ toggles the display panel. PL toggles sources. Automatic follows the first playing session or falls back to the first available session. Click a source to lock. Drag title bars to arrange windows. Right-click for the menu. Quit via the menu or main close button to save layout.

Use SKIN or drop a trusted classic .wsz archive. Restore Amp97 from the menu. The loader reads nested, case-insensitive BMP names directly from ZIP. Classic mode uses bitmap text, digits, playback sprites, EQ and playlist frames, PLEDIT.TXT colors and VISCOLOR.TXT spectrum colors. Click eject or SKIN to change skins. The EQ sliders display levels and PL lists media sessions. The original playlist footer is decorative. Amp97 keeps the ten-second jump controls in the volume area. Unsupported characters use a system font. Custom regions and Modern skins are pending. No third-party artwork included.

## Platform checks still needed

- Windows 10/11 uses GSMTC. Try Spotify, then a YouTube tab that publishes a media session. Check metadata, playback, skip and seek. Session IDs are app-level so multiple tabs from one browser can be ambiguous. Position depends on player updates.
- macOS uses AppleScript for running Music and Spotify apps. Allow Automation access if prompted. Browser support is pending. A stop command can remove a session.
- Commands depend on player support. Test source locking by starting a second player. Check the original remains selected. Test a favorite skin and compare against its original appearance.
- No volume, audio EQ, queue editing or installers yet.

See [development notes](CHANGELOG.md) for changes and test coverage.
