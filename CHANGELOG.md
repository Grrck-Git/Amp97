# Amp97 development notes

## 0.1.0 — First desktop prototype

- Added separate remote, simulated display and media source windows with saved layouts.
- Added playback controls, seeking, source locking and a demo session.
- Added Windows media session and macOS Music and Spotify adapters. Live playback on both systems still needs testing.
- Started classic Winamp skin support with seven bitmap sheets. The loader test uses a synthetic archive. Real skin compatibility remains unverified.
- Tested on Linux with Qt offscreen. The smoke tests cover demo playback, seeking, panel rendering, visibility and valid and invalid skin bitmaps.

Next up is checking classic skins against their original appearance and filling in missing bitmap controls.
