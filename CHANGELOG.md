# Amp97 development notes

## 0.7.2 — Lower Mac polling overhead

MacBook testing confirmed that the updated app worked. CPU use and battery life were not measured in this test.

The Mac worker waits on the command queue between polls. Commands for a known source query that player directly. Visible playback retains the 0.8-second interval. Paused or empty sessions wait 2 seconds, hidden sessions 6 seconds. Restoring the panels requests fresh data. App discovery is cached during playback.

Simulated 60-second runs with zero helper execution time counted process launches, including ps and osascript. With Music, Spotify and enabled Safari running, launches fell from 300 to 244 playing, 300 to 120 paused and 76 to 40 hidden. With no apps open, launches fell from 75 to 30. These counts exclude user commands and do not measure Mac CPU, memory or battery usage.

## 0.7.1 — Experimental YouTube controls for Safari

Enable **YouTube in Safari** from a Mac panel menu to read the selected YouTube watch tab and control playback. Requires Safari Automation and browser-wide JavaScript from Apple Events permission. Off by default. The live system audio meters work independently. Tested with simulated browser responses and a JavaScript player fixture. A MacBook user confirmed that the YouTube integration worked in Safari.

## 0.7.0 — Experimental Mac live meters

The 0.6.2 app builder worked on a MacBook. This update adds optional ScreenCaptureKit system audio for Live spectrum and Live oscilloscope on macOS 13+. Rebuild with current Apple Command Line Tools. Simulation remains the default. The menu bar includes a shortcut to capture permissions. The app stops capture when both meters are hidden or collapsed.

The build checks audio library loading and analysis without requesting permission. Linux tests cover synthetic audio, permission failure and stopping during startup. MacBook testing confirmed the build and live visualization, including YouTube audio. Version 0.7.0 has no macOS browser source for metadata or playback controls.

## 0.6.2 — Mac desktop integration

Music playback, pause, seeking and track skipping worked on a MacBook with the 0.6.1 launcher. This update adds a local app builder, Daybreak-inspired icon, Automation shortcut, optional per-user login item and Mac memory and helper CPU reporting. The menu bar retains playback and window controls.

Linux offscreen demo, Daybreak at 2.5× with three panels, three seconds per state, measured 0.28% of one core playing and 0.31% paused, both at 60.1 MiB resident. These short samples exclude macOS automation and desktop compositing. The app build, login and real Mac resource use still need native testing.

## 0.6.1 — Experimental Mac launcher

Open **Amp97.command** to set up a local Python environment and launch Amp97. Music and Spotify are queried only while running. A permission failure for one player no longer clears the other. Missing artist, elapsed time or duration can fall back to a title and basic controls. Spotify uses pause for stop.

Launcher smoke tests and simulated player responses passed on Linux. Native macOS playback and Automation prompts still need verification.

## 0.6.0 — Orbital Series

Daybreak and Nightwatch are bundled with Amp97. Right-click any panel and choose **Orbital Series**. The selection persists across launches and covers the remote, display, sources, visualizations and compact bars. The default theme and classic archive picker remain available. No new dependencies.

## 0.5.2 — Performance and diagnostics

Skip unchanged redraws, suspend invisible audio meters, reuse spectrum graphics and FFT plans, cache Windows metadata and slow hidden polling. Added a Windows single-instance guard, Minimal.cmd and a local resource readout. Hidden sessions can take about three seconds to refresh. Commands still check the queue every 80 ms between polls.

Short Linux offscreen benchmark against 0.5.1, TopazAmp at 2.5× with three panels, demo media and synthetic changing audio. CPU percentages of one core over 2.5 seconds per case fell from 4.61 to 0.78 paused, 5.88 to 3.74 simulated, 11.14 to 4.70 spectrum, 12.45 to 7.25 oscilloscope and 1.90 to 0.59 hidden. Peak RSS was essentially unchanged (76.9 vs 77.1 MiB). This does not measure Windows drivers, native session calls or long-term memory growth. Initial Windows feedback indicates normal resource use with the full app running. The cause of the earlier freezes and Explorer crashes remains unknown.

## 0.5.1 — Half-step scaling

Added 1.5×, 2.5× and 3.5× across all panels and compact bars. Existing preferences are preserved. Windows feedback confirmed half-step scaling and global shortcuts work.

## 0.5.0 — Desktop integration

Added a tray icon with playback controls, minimize to tray, optional Windows sign-in launch and optional global shortcuts. The Windows launcher closes its setup console for normal playback. Use Amp97.cmd --debug for diagnostics. Visualization mode now persists, including live output capture. Tray hiding leaves capture active until turned off. Windows registry, tray and shortcut tests used mocks. Native Windows checks are pending.

## 0.4.1 — Windows launcher repair

The launcher now checks pip before installing dependencies and uses Python’s bundled ensurepip to restore missing pip inside the project virtual environment.

## 0.4.0 — Windows output visualization

Added optional WASAPI spectrum and oscilloscope views, classic skin colors, simulated fallback and Off. Tested synthetic stereo tones, silence, input rejection and fallback offscreen. Windows testing on 0.4.1 confirmed live visualization stopped promptly on pause. Both ten-second jumps and previous and next track worked. Play intermittently failed to resume Apple Music. Multiple active sources may be a factor, but the cause is unconfirmed. Investigation deferred.

## 0.3.0 — Desktop controls

Added magnetic docking, group dragging, per-panel windowshade, 1×–4× scaling, always-on-top and layout recovery. Exact panel positions now survive restart at the top edge. Nine tests passed on Linux offscreen. Render checks covered default and three classic skins at all scales. Windows testing confirmed the desktop controls work. Minor issue deferred to a future update — collapsed windows use the default Amp97 bar instead of the selected skin.

## 0.2.0 — Classic skins across three windows

Added bitmap titles, playback indicators, panel buttons, palette support, simulated EQ sliders and playlist frames. Offscreen Linux demo checks covered Green-Dimension-V2, MacOSXAqua1-5 and TopazAmp1-2 from the [Webamp demo collection](https://github.com/captbaritone/webamp/tree/master/packages/webamp-demo/skins). No skin archives are bundled. A Windows test confirmed that one classic skin loaded without visible issues and Restore Amp97 returned to the default appearance.

## 0.1.5 — Experimental Windows Apple Music seeking

Apple Music reported external seeking disabled and ignored both requests. When disabled, Amp97 now tries Windows UI Automation through local Windows PowerShell to set a unique matching Apple Music slider. Keep the full player open. No keyboard or mouse input is sent. A live Windows test confirmed both ten-second jump buttons and click-to-seek on the Amp97 progress bar in Apple Music. Seeking with Apple Music minimized remains unverified.

## 0.1.4 — Windows seek diagnostics

Apple Music playback time advances, but ten-second jumps still fail in 0.1.3. The title now shows the seek result after a short delay. The console reports seek capability and positions without track metadata. Confirmation is an estimate and may miss delayed updates. This build diagnoses the issue without adding a second playback command.

## 0.1.3 — Windows seeking

Windows testing with Apple Music confirmed all three panels, skip, play/pause and the skin picker. The display remains simulated. The ten-second controls now request a fresh timeline, account for elapsed playback, and work without a published duration when the player accepts seeking. A rejected request displays a message. Mock Windows tests and Linux smoke tests passed. Apple Music seeking still needs a live retest.

## 0.1.2 — Windows Python detection

Fixed the source launcher requiring Python 3.12. It now checks for extracted app files and prefers bundled Python, then an existing virtual environment, then installed x64 Python 3.12 through 3.10. Verified Windows 3.10 dependency resolution and Linux smoke tests. Native launch remains unverified.

## 0.1.1 — Windows launcher

Added Amp97.cmd for the portable x64 package and source checkouts. The portable build includes embedded CPython 3.12.10, Qt for Python 6.12.1 and WinRT 3.2.1. Windows launch and live media control still need native testing.

## 0.1.0 — First desktop prototype

- Added separate remote, simulated display and media source windows with saved layouts.
- Added playback controls, seeking, source locking and a demo session.
- Added Windows media session and macOS Music and Spotify adapters. Live playback on both systems still needs testing.
- Started classic Winamp skin support with seven bitmap sheets. The loader test uses a synthetic archive. Real skin compatibility remains unverified.
- Tested on Linux with Qt offscreen. The smoke tests cover demo playback, seeking, panel rendering, visibility and valid and invalid skin bitmaps.

Next up is checking classic skins against their original appearance and filling in missing bitmap controls.
