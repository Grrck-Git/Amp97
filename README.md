# Amp97

> **Swift development branch** · [Open the native macOS preview and migration notes](macOS/README.md). The instructions below cover the Python version. [Stable branch](https://github.com/Grrck-Git/Amp97/tree/main)
**A 1997-style desktop remote for Windows and macOS.** Control music already playing in Apple Music, Spotify or a supported browser. Bring your own classic Winamp skins.

![Amp97 remote showing the demo track, elapsed time, spectrum and transport controls](docs/screenshots/remote.png)

## About

Start a song in your favorite app, minimize it, and leave Amp97 in the corner of your desktop. The scrolling title tells you what’s playing. Pause, skip a track or jump back ten seconds without hunting for the right window.

**Your music app handles all playback.** Amp97 reads the track information your player shares and sends it control requests. Amp97 has no audio player, streaming service or music library of its own. For live visualizations on Windows and supported Mac builds, it can optionally analyze a copy of the sound going to your speakers or headphones.

Amp97 is an independent project. It has no affiliation with Winamp, Nullsoft, Winamp Group or their respective owners, and none of them sponsors or endorses it.

[Get started](#get-started) · [Classic skins](#original-winamp-skins) · [Desktop controls](#desktop-controls) · [Development notes](CHANGELOG.md)

## Screenshots

These captures show the built-in Amp97 theme in demo mode. The track and spectrum are simulated.

| Display · EQ | Source selector · PL |
| --- | --- |
| ![Spectrum bars in the separate display panel](docs/screenshots/spectrum.png) | ![Source selector with Automatic and the demo session](docs/screenshots/sources.png) |
| Show or hide the visualization independently. | Choose a player to keep controlling it when another app starts playing. |

**Windowshade mode** keeps the track title, timer and playback buttons in a single strip. Double-click the title bar to switch back.

![Collapsed Amp97 remote with previous, pause and next controls](docs/screenshots/windowshade.png)

## Orbital Series

Right-click any Amp97 window and choose **Orbital Series → Daybreak** or **Nightwatch**. Amp97 remembers your choice across restarts. Choose **Restore Amp97** for the original look.

| Daybreak · ivory, navy and orange | Nightwatch · graphite, mint and amber |
| --- | --- |
| ![Daybreak panels and compact remote](docs/screenshots/Daybreak.png) | ![Nightwatch panels and compact remote](docs/screenshots/Nightwatch.png) |

Both are original built-in Amp97 skins. They cover all three windows and their compact bars. No separate skin files are needed.

## Supported players

| Platform | How Amp97 connects |
| --- | --- |
| Windows 10 and 11 | Windows media sessions expose controls for compatible apps such as Apple Music, Spotify and browsers playing YouTube. Multiple tabs can appear under the same browser name. |
| macOS · experimental | Amp97 uses AppleScript to talk to running Music and Spotify apps. Allow Automation access if prompted. Live meters require macOS 13+ and the optional audio build. Optional [YouTube in Safari](#youtube-in-safari) support is experimental. |

Players decide which commands and track details they expose. Apple Music on Windows can disable standard seeking. In that case Amp97 tries to move the playback slider through Windows UI Automation. Keep the full Apple Music window open for this feature.

## Get started

### Windows x64

1. Install 64-bit Python 3.10, 3.11 or 3.12 with the Windows Python launcher.
2. [Download the source ZIP](https://github.com/Grrck-Git/Amp97/archive/refs/heads/main.zip) and select **Extract All**.
3. Double-click **Amp97.cmd** in the extracted folder. The first run downloads dependencies into a local virtual environment. The setup console closes when the interface starts.
4. Start playback in your music app. Click **PL** and choose a source if several apps are open.

For troubleshooting, run `Amp97.cmd --debug` from a terminal to keep the console open. If you have a separate portable build, keep its bundled runtime beside the launcher.

### Build Amp97.app on your Mac

1. Install [Python 3.12](https://www.python.org/downloads/macos/) and extract the [source ZIP](https://github.com/Grrck-Git/Amp97/archive/refs/heads/main.zip). Quit any running copy of Amp97.
2. For live meters on macOS 13+, install Apple’s Command Line Tools first with `xcode-select --install` in Terminal and wait for installation to finish. Skip this for a basic build if the tools are absent. Double-click **Build Mac App.command**. If Finder blocks the script, review it and run `bash "Build Mac App.command"` from Terminal in the extracted folder. The first build needs internet access. The script installs PyInstaller in the local virtual environment, generates the icon, builds the bundle and verifies its local signature. A brief demo checks that all three panels render.
3. Finder selects **dist/Amp97.app**. Drag it to **Applications**, then launch it there. The bundle contains Python and Qt. You can close Terminal and remove the extracted folder. Rebuilding replaces the generated dist/Amp97 and dist/Amp97.app.
4. Start Music or Spotify. Allow Amp97 to control the player when prompted. The app has its own identity, so a previous Terminal approval may not carry over. Choose **Automation settings…** in the menu bar to review access. This experimental local build uses ad hoc signing and has no Apple notarization.

The menu bar icon offers playback, show/hide, resource usage and **Launch at login**. Login is opt-in and takes effect at your next sign-in. Disable it before moving or deleting the app. It uses a per-user file at `~/Library/LaunchAgents/co.garrick.amp97.login.plist`. If you move the app, toggle the option off and on again at the new location.

### macOS · run directly from source

1. Install [Python 3.12 for macOS](https://www.python.org/downloads/macos/) if needed. The launcher also looks for Python 3.10, 3.11, 3.13 and 3.14.
2. [Download the ZIP](https://github.com/Grrck-Git/Amp97/archive/refs/heads/main.zip) and extract it. Keep the files together.
3. Play a track in **Music** or the **Spotify desktop app**. Double-click **Amp97.command**. Terminal opens to set up a local Python environment on first launch. Leave it open while using Amp97.
4. Allow Automation for the players you want to control. To revisit permissions, open **System Settings → Privacy & Security → Automation** and check the requesting app (often Terminal). Use **PL** to lock a player if both are running.

If Finder blocks the downloaded launcher, review the script first. From Terminal in the extracted folder, run `bash Amp97.command`. For a test without player access, run `bash Amp97.command --demo`. Spotify’s stop button pauses playback. Other browser sessions and global shortcuts are currently Windows-only.

### YouTube in Safari

This experimental Mac source is off by default. It checks the selected tab URL in Safari’s front window and runs a fixed script only on standard YouTube watch pages. Safari’s **Allow JavaScript from Apple Events** permission applies browser-wide. Other apps with Safari Automation access could also run JavaScript on pages. Leave it disabled if you only want the system audio meters.

1. In Safari → Settings → Advanced, enable **Show features for web developers**. Look for **Allow JavaScript from Apple Events** in the Developer settings or Develop menu, depending on Safari version.
2. Start a video on `www.youtube.com/watch` and keep that tab selected in Safari’s front window. Safari itself can be in the background.
3. Right-click an Amp97 panel, enable **YouTube in Safari** and allow Automation for Safari. If other players are open, click **PL** and select **YouTube · Safari**.
4. Try play, pause, ±10 seconds and the slider. YouTube controls autoplay and seeking. Previous and next depend on available player buttons. Stop pauses and requests the beginning. Shorts, embedded videos and YouTube Music are outside this integration.

Switching to an unrelated tab removes the source. Choose **Automatic** in PL to release a source lock. To disconnect, uncheck **YouTube in Safari** and disable JavaScript from Apple Events in Safari if no longer needed.

### Manual setup on Windows or macOS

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

On macOS, external changes can take about two seconds to appear while paused and six seconds while hidden, plus player response time. During playback newly opened apps may take about three seconds to appear. Restoring Amp97 or sending a playback command wakes the waiting worker. To compare builds on a Mac, check Activity Monitor’s Energy tab under similar playback conditions and compare the increase in completed helper CPU seconds over equal intervals.

Quit older copies first. Windows prevents duplicate normal launches of this version. Run Minimal.cmd for a comparison without audio capture, tray, global shortcuts or the Apple Music slider workaround. It still uses Windows media sessions. Close it and run Amp97.cmd to restore normal functionality.

Right-click a panel and select Resource usage after about 10 seconds. CPU is the rolling process average as a percentage of one logical core. Task Manager usually divides this by logical processor count. The Windows working set includes shared pages. The Mac report shows current resident memory and separately totals CPU seconds for completed helper processes. The main process percentages exclude setup and child processes such as the short-lived PowerShell helper used for Apple Music seeks.

## Visualization

Right-click any window and choose Visualization. Simulated is the default. Live spectrum and Live oscilloscope use WASAPI loopback on Windows or ScreenCaptureKit on macOS. Both show the system mix, including sounds from other apps. Locking a player affects remote controls only. Samples stay in memory. Amp97 never selects a microphone, saves audio or sends it anywhere. Click the small visualization or display panel to toggle off and back on. Hiding EQ alone keeps the main player visualization running. Amp97 remembers the selected mode. Selecting a live mode also enables output capture on subsequent launches, including automatic launches at login. Capture pauses when neither the player nor display meter is visible, including while hidden in the tray. It resumes when a meter returns. Choose Off to stop it.

**Mac setup** — Run the app builder on macOS 13 or later with current Xcode Command Line Tools. It compiles a small audio bridge and installs NumPy in the local build environment. If compilation is unavailable, the builder prints a warning and the live modes are disabled. The app still supports Simulated and Off.

Select a live mode to request access. macOS may call this permission **Screen Recording** or **Screen & System Audio Recording**. Amp97 registers only an audio output and receives no screen frames. The system may still show a capture indicator. Use **Screen and system audio settings…** in the menu bar to review permissions. If prompted, quit and reopen Amp97, then select the live mode again.

If capture fails, Amp97 switches to simulation. Silence or protected playback may give a flat display. After changing output devices, switch Off and reselect live mode. Use the source launcher to install dependencies. Older portable runtimes lack the new libraries.

## Windows desktop integration

Run Amp97.cmd first. Right-click a panel to choose Hide in tray or toggle Minimize to tray (on by default when a tray exists). Click the tray icon to hide or restore the open panels. Right-click it for playback, visualization off or Quit. Closing the main panel still quits.

Global shortcuts are optional and off by default. Hold Ctrl+Alt with J for previous, K for play/pause, L for next or A to show/hide. If another app owns a shortcut, the set stays off.

Start at Windows sign-in is optional and off by default. It registers pythonw.exe and this copy of amp97.py in the current user's Windows Run key. Turn it off before moving or deleting this folder and enable it again from the new location. The shortcut and startup settings are unavailable in demo mode.

## Desktop controls

- Drag a title bar near another window or a screen edge to snap within 12 desktop pixels. Touching panels move together. Shift-drag moves just one panel. Hold Alt while dragging to skip snapping.
- Double-click the middle of any title bar to toggle its 14-pixel windowshade. The compact remote keeps previous, play/pause and next. Compact bars follow the selected built-in theme.
- Right-click any panel for Windowshade, Scale (1× to 4× in 0.5× steps), Always on top and Reset layout. Scale and pinning apply to all panels.
- Quit from the menu or close the main player to save positions, visibility, scale, pinning and individual shades. Reset layout restores a visible stack on the main player's screen. Large scales can exceed your desktop height.

## Controls

Start playback in another app first. Click the track bar to seek. EQ toggles the display panel. PL toggles sources. Automatic follows the first playing session or falls back to the first available session. Click a source to lock. Drag title bars to arrange windows. Right-click for the menu. Quit via the menu or main close button to save layout.

## Original Winamp skins

Still have a favorite skin from the dial-up days? Amp97 reads classic Winamp 2.x **`.wsz`** archives directly. You can also use a ZIP containing the classic bitmap files.

[Browse the Winamp Skin Museum](https://skins.webamp.org/) to preview classic skins and download a favorite. The museum is an independent archive. Check each skin’s terms before sharing it.

1. Drag a trusted skin onto any Amp97 window, or click **SKIN** and choose the archive. With a skin loaded, the eject button opens the picker.
2. Amp97 remembers the file location. Keep the archive there to reload it next time.
3. Right-click and select **Restore Amp97** to return to the built-in appearance.

The renderer uses the skin’s bitmap lettering, timer digits, playback buttons, progress bar, EQ and playlist frames, and colors from `PLEDIT.TXT` and `VISCOLOR.TXT`. Compatibility varies by skin. With imported skins, windowshade uses the default Amp97 theme, and custom window shapes and Modern `.wal` skins are unsupported.

The controls keep their Amp97 functions even when the artwork suggests otherwise. **EQ** displays levels, **PL** lists media sources, and the volume area holds the ten-second jump buttons. The playlist footer is decorative.

### Skin artwork and branding

Amp97 ships with its own default appearance and includes no third-party skin archives. If you see a Winamp name, logo or other branding after loading a skin, that artwork comes from the file you selected. It does not imply an official connection to Amp97. Trademarks and skin artwork belong to their respective rights holders. Check the creator’s terms before redistributing a skin or publishing its artwork.

## Code and licensing

Amp97’s classic skin reader and renderer are implemented in Python and Qt. The project includes no Winamp or Webamp source code. The names of third-party products identify compatible software and file formats.

Amp97 is released under the [MIT License](LICENSE). Copyright (c) 2026 Garrick.co.

You can use, modify, share and sell copies of Amp97. Include the copyright and permission notices in all copies or substantial portions of the software.

Third-party dependencies retain their own licenses. See the [third-party license guide](THIRD_PARTY_NOTICES.md) for the Python runtime, libraries and packaging considerations. If you package a build, review the applicable [Qt for Python licensing terms](https://doc.qt.io/qtforpython-6/licenses.html) and the licenses and notices for everything you distribute.

---

*No llamas’ asses were harmed in the making of this project.*
