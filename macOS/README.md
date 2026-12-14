# Amp97 for macOS · Swift preview 7

The `swift-native` branch develops a Swift and AppKit client alongside the working Python and Qt implementation. The comparison baseline is [v0.7.2](https://github.com/Grrck-Git/Amp97/tree/46986b1). Keep the Python client available until compatibility and resource use have been compared on the same Mac.

## Run from Xcode

1. On macOS 13 or later with full Xcode installed, open **macOS/Amp97.xcodeproj**. Select **Amp97 → My Mac** and press **⌘R**. The target uses local signing and its own preferences domain, `co.garrick.amp97.native`.
2. Start a song in Music or the Spotify desktop app. Approve Automation access for the players you want to control. Check System Settings → Privacy & Security → Automation if necessary.
3. Use PL to select a player. Try pause, play, ±10 seconds, the seek strip and track changes. Spotify uses pause for stop. Use EQ and PL to toggle panels. Drag a title bar to move connected windows. Right-click for skins, layout reset or quit.

## Preferences and resource use

Open **Amp97 → Preferences…** with **⌘,** or right-click the waveform in menu bar mode. Select scaling, visualization, window behavior and Safari support. **About Amp97** shows the version and credits.

While Preferences is open, the monitor samples every two seconds. CPU uses one logical core as 100%. Helper CPU counts completed child processes, including AppleScript calls, so it can arrive in bursts. Resident memory covers the Amp97 process alone. Hide Amp97 with **⌘H** or close the menu bar popover to suspend display updates, media polling and live capture. Use Activity Monitor to check hidden usage. Compare idle and playing with the same source and meter mode.

### Preview 7 MacBook playback readings

| Visualization | Amp97 CPU | Helper CPU | Combined CPU | Resident memory |
| --- | ---: | ---: | ---: | ---: |
| Live Spectrum | 7.8% | 3.7% | 11.5% | 117.1 MiB |
| Off | 2.5% | 3.7% | 6.2% | 118.5 MiB |

With playback continuing, switching off visualization reduced observed CPU by 5.3 percentage points. Helper CPU stayed level. These readings alone cannot distinguish audio capture, analysis and drawing costs or establish a memory trend.

## Export a standalone app

Preview 6 built successfully in Xcode on a MacBook. If Terminal points to standalone Command Line Tools, the exporter now tries `/Applications/Xcode.app` for this build only. For a custom installation, select Xcode under **Xcode → Settings → Locations → Command Line Tools**.

1. With full Xcode installed, run `bash "macOS/Export Amp97.command"` from the repository root. The script builds Release, verifies its local signature, icon and license, then reveals **Amp97 Native.app** beside a ZIP under `macOS/build/`.
2. Quit the Xcode copy. Drag **Amp97 Native.app** to **Applications** and launch it there. The distinct filename lets you keep the Python app installed. This local build uses ad hoc signing and has no Apple notarization. macOS may ask for permissions again after a rebuild.
3. Optionally enable **Launch at login** in Preferences. It starts off disabled. Use **Login Items…** to review macOS approval or disable an older Amp97 startup entry. Test by logging out and back in. Turn it off before removing the app.

## YouTube in Safari

This optional source is off by default. You can use the live meters without enabling it.

1. In Safari → Settings → Advanced, show features for web developers. Look for **Allow JavaScript from Apple Events** in Developer settings or the Develop menu. This permission is browser-wide. Other apps with Safari Automation permission can run scripts on other sites. Only enable it if you accept that access.
2. Start a standard YouTube watch video in the selected tab of Safari’s front window. Safari can be in the background.
3. Right-click an Amp97 panel → **YouTube in Safari** → **Enable**. Select **PL → YouTube · Safari**. Allow Automation when prompted. Check System Settings → Privacy & Security → Automation if you previously denied access. The Swift preview has a separate identity from the Python app.
4. Check the title and elapsed time, play/pause and ±10 seconds. Next and previous depend on YouTube displaying those buttons. Stop pauses and requests a rewind. Live streams may lack a duration. Safari can block playback. Shorts, embeds and YouTube Music are unsupported.

The lock follows Safari’s selected watch tab. A queued command for an old video ID is skipped if the selected video has changed. Automatic mode polls enabled running players. Locking a source limits polling to that player. When included, Safari checks the front tab URL before running the YouTube script. Disable **YouTube in Safari** to remove the source and clear its lock. Turn off the Safari developer setting too if you no longer need it.

## Classic Winamp skins

Click **SKIN**, press **⌘O**, or drop a trusted `.wsz` or `.zip` on any panel. Amp97 remembers the local path. Keep the archive in place. Right-click and select Classic, Daybreak or Nightwatch to return to a built-in theme. Browse the [Winamp Skin Museum](https://skins.webamp.org/) for compatible skins. Third-party artwork and branding belong to their owners.

The reader uses system zlib and ImageIO. It accepts unencrypted stored or deflated ZIP entries, reads selected files in memory and requires a 275 × 116 MAIN.BMP. It limits archive size to under 16 MiB and uses bounded bitmap and text sizes. Missing optional artwork uses fallback controls or panels. Modern WAL skins and custom window shapes are unsupported. EQ sliders reflect simulated or live levels. They do not change sound. The playlist selects sources. Skin artwork may show inactive controls such as volume or shuffle.

## Visualization

Right-click any panel and open **Visualization**. **Simulated** is the default. **Live spectrum** shows 31 frequency bands and **Live oscilloscope** shows the waveform. **Off** stops capture and the meters. Selecting a live mode saves that choice for future launches.

On first use, macOS may request **Screen & System Audio Recording** access (called **Screen Recording** on older systems). Review it under System Settings → Privacy & Security. Quit and reopen Amp97 if prompted, then reselect a live mode. A failed start returns the app to Simulated.

ScreenCaptureKit supplies the system mix, including other apps, even if you lock a single player. Only audio output is registered. Amp97 never requests a microphone or receives screen frames. Samples stay in memory. Protected media may appear silent. Both live modes suspend when the app hides, the menu bar dropdown closes or neither the remote nor display meter is expanded and visible.

To check the Mac build, try an unprotected track, switch between live modes, then choose Off. Repeat with an imported skin. Check the system capture indicator when closing the dropdown and when collapsing both panels.

## Menu bar mode

Right-click a panel and choose **Menu bar mode**. The desktop windows and Dock icon hide. Click the waveform in the Mac menu bar to open the full skinned remote, display and source selector. Click outside or use the remote’s close button to dismiss it. Right-click the waveform for **Return to desktop** or **Quit**.

The mode persists between launches. The dropdown stacks the panels and reduces the scale if needed to fit the active display. You can use EQ, PL and windowshade in the dropdown. Desktop positions, scale and panel visibility are restored when you switch back. The dropdown suspends periodic playback checks and meter animation while closed.

## Desktop controls

- Drag a title bar within 12 points of a panel or screen edge to snap. Hold **Shift** when starting a drag to detach one window.
- Double-click the middle of a title bar or choose **Windowshade** to collapse or expand a panel. The compact remote keeps the title, timer, previous, play/pause and next controls.
- Right-click to choose **Always on top**, Classic, Daybreak, Nightwatch or a scale from 1× to 4× in half steps. Large scales can exceed the screen height. **Reset layout** expands and centers the stack at the largest half step up to 2.5× that fits.
- The app remembers positions, open and shaded panels, scale, pinning, skin and source selection. Choose Automatic under PL if a locked player is offline.

It invokes macOS osascript on a serial queue. It requires no Python installation or third-party packages.

## Migration log

- **Preview 7** — Built-in Live Spectrum now requests redraws of the meter areas and batches segments by color. Live capture pauses when both meter windows are fully obscured. Normal playback checks move from 0.8 to 2 seconds with faster checks near track end. The remote estimates elapsed time locally at normal speed for up to three seconds. Amp97 commands still trigger an immediate check, while changes made in other apps can take a polling interval to appear. Swift clock and regression checks passed on Linux. MacBook playback with Live Spectrum and a built-in skin yielded 7.8% app CPU, 3.7% helper CPU and 117.1 MiB resident memory. Combined CPU was 11.5% of one logical core, down 52.5% from the Preview 6 reading of 24.2%. These are reported readings from one Mac. Sampling durations were unconfirmed.
- **Preview 6 baseline** — One MacBook reading during playback with Live Spectrum and a built-in skin showed 16.7% app CPU, 7.5% helper CPU and 117.5 MiB resident memory. Compare exported builds using the same source, visible panels, scale and skin. Leave Preferences beside the meters, allow playback to settle, then average 15 consecutive two-second readings including zeros. Check that meters resume after uncovering the windows. Test external pause, track changes and seeking.

- **Preview 6** — Added native Preferences, optional launch at login, resource monitoring, About, the Daybreak icon and a standalone export script. Reduced idle redraws and suspended polling while hidden. Swift logic checks passed on Linux. MacBook testing confirmed the Xcode build and export. Login verification remains open.

- **Preview 5** — Added optional Safari playback, video metadata and source locking to both desktop and menu bar interfaces. Swift parser tests and a simulated JavaScript player passed on Linux. MacBook testing confirmed the Xcode build and YouTube playback control in Safari. Multi-player switching remains to be verified.

- **Preview 4 build fix** — Moved app startup and the desktop controller onto the main actor in Desktop.swift. The display timer runs on the main run loop. Audio analysis remains on a serial worker queue. The corrected Preview 4 built successfully in Xcode on a MacBook.

- **Preview 4** — Added optional ScreenCaptureKit system audio, an Accelerate FFT, spectrum and waveform rendering, classic skin colors and capture suspension. On Linux the Swift tests use a reference Fourier transform for silence and tone checks. Run `bash macOS/check.sh` on a Mac to exercise Accelerate and build the Xcode target. Native testing of capture, permissions and energy use is pending.

- **Preview 3** — Added an optional menu bar popover using the same skinned panels. Popover geometry passed Swift tests. MacBook testing confirmed that Preview 3 built and ran in Xcode. Detailed menu bar checks remain open. Added classic bitmap panels, compact bars, playback sprites, fonts, palette parsing, file selection and drag-and-drop. The Swift archive tests passed on Linux with Green Dimension V2, MacOSX Aqua and TopazAmp archives plus synthetic and damaged ZIPs. Mac rendering and interaction checks remain pending. No skin archives are included.

- **Preview 2 build fix** — Assign context menu targets only to items with actions. Disable legacy user header search paths in Debug and Release. The corrected Preview 2 built successfully in Xcode on a MacBook.

- **Preview 2** — Added docking, compact controls, half-step scaling, saved layouts and pinning. Updated Orbital title bars, meters, controls and source highlights. Swift geometry and player checks passed on Linux. Dragging, Retina rendering and preference restoration still need testing on Mac.
- **Preview 1** — Added the app target, remote, display, source selector, theme preference and Music/Spotify adapters. Swift syntax and project references checked on Linux. MacBook testing confirmed that the preview built and ran in Xcode and controlled Apple Music. Spotify and multi-player testing remain pending.
- **Native checks** — Run `bash macOS/check.sh` from the repository root. It checks geometry, the parser and command mapping, then builds the app. Verify both players individually and together. Check the Automation denial path, smaller displays and Retina scaling.
- **Required before switching defaults** — Mac validation of original Winamp 2.x skins and bitmap rendering, native layout verification, live meter verification, Safari source switching, menu bar and login preferences.
- **Release gate** — Compare CPU including helpers, memory, energy use, launch time and app size with the Python build. Record results and signing status before recommending migration.
