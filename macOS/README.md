# Amp97 for macOS · Swift preview 2

The `swift-native` branch develops a Swift and AppKit client alongside the working Python and Qt implementation. The comparison baseline is [v0.7.2](https://github.com/Grrck-Git/Amp97/tree/46986b1). Keep the Python client available until compatibility and resource use have been compared on the same Mac.

## Run from Xcode

1. On macOS 13 or later with full Xcode installed, open **macOS/Amp97.xcodeproj**. Select **Amp97 → My Mac** and press **⌘R**. The target uses local signing and its own preferences domain, `co.garrick.amp97.native`.
2. Start a song in Music or the Spotify desktop app. Approve Automation access for the players you want to control. Check System Settings → Privacy & Security → Automation if necessary.
3. Use PL to select a player. Try pause, play, ±10 seconds, the seek strip and track changes. Spotify uses pause for stop. Use EQ and PL to toggle panels. Drag a title bar to move connected windows. Right-click for skins, layout reset or quit.

## Desktop controls

- Drag a title bar within 12 points of a panel or screen edge to snap. Hold **Shift** when starting a drag to detach one window.
- Double-click the middle of a title bar or choose **Windowshade** to collapse or expand a panel. The compact remote keeps the title, timer, previous, play/pause and next controls.
- Right-click to choose **Always on top**, Classic, Daybreak, Nightwatch or a scale from 1× to 4× in half steps. Large scales can exceed the screen height. **Reset layout** expands and centers the stack at the largest half step up to 2.5× that fits.
- The app remembers positions, open and shaded panels, scale, pinning, skin and source selection. Choose Automatic under PL if a locked player is offline.

The preview uses built-in color palettes and simulated meters. It invokes macOS osascript on a serial queue. It requires no Python installation or third-party packages.

## Migration log

- **Preview 2 build fix** — Assign context menu targets only to items with actions. Disable legacy user header search paths in Debug and Release. The corrected Preview 2 built successfully in Xcode on a MacBook.

- **Preview 2** — Added docking, compact controls, half-step scaling, saved layouts and pinning. Updated Orbital title bars, meters, controls and source highlights. Swift geometry and player checks passed on Linux. Dragging, Retina rendering and preference restoration still need testing on Mac.
- **Preview 1** — Added the app target, remote, display, source selector, theme preference and Music/Spotify adapters. Swift syntax and project references checked on Linux. MacBook testing confirmed that the preview built and ran in Xcode and controlled Apple Music. Spotify and multi-player testing remain pending.
- **Native checks** — Run `bash macOS/check.sh` from the repository root. It checks geometry, the parser and command mapping, then builds the app. Verify both players individually and together. Check the Automation denial path, smaller displays and Retina scaling.
- **Required before switching defaults** — Original Winamp 2.x archive support, matching bitmap rendering, native layout verification, ScreenCaptureKit and Accelerate meters, optional Safari controls, menu bar and login preferences.
- **Release gate** — Compare CPU including helpers, memory, energy use, launch time and app size with the Python build. Record results and signing status before recommending migration.
