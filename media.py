"""One worker owns all OS media objects."""

import asyncio
import safari
import os
import sys
import time
import subprocess
from queue import Empty, SimpleQueue
from PySide6.QtCore import QThread, Signal


def timeline(line, playing, rate, now):
    length = max(0, line.end_time.total_seconds(), line.max_seek_time.total_seconds())
    pos = line.position.total_seconds()
    if playing and line.last_updated_time.year > 1970:
        elapsed = max(0, now - line.last_updated_time.timestamp())
        pos += elapsed * (1 if rate is None else rate)
    return max(0, min(pos, length) if length else pos), length


async def windows_seek(session, relative, value, playing, rate, report=None):
    line = session.get_timeline_properties()
    pos, length = timeline(line, playing, rate, time.time())
    target = pos + value if relative else value
    upper = line.max_seek_time.total_seconds() or length
    if upper > 0:
        target = min(target, upper)
    target = max(0, line.min_seek_time.total_seconds(), target)
    if report:
        enabled = session.get_playback_info().controls.is_playback_position_enabled
        print(
            f"Seek enabled={enabled} before={pos:.2f}s target={target:.2f}s", flush=True
        )
    started = time.monotonic()
    if (
        report
        and not enabled
        and "applemusic" in session.source_app_user_model_id.lower()
    ):
        import apple_slider

        report("Checking Apple slider")
        if not apple_slider.seek(pos, length, target):
            report("No Apple seek slider")
            return False, None
        report("Apple slider requested")
        return True, (time.monotonic(), pos, target, True)
    ok = await session.try_change_playback_position_async(round(target * 10**7))
    if report:
        if not ok:
            report("Seek rejected" if enabled else "Seek unavailable")
        else:
            report("Seek requested")
            return ok, (started, pos, target, enabled)
        return ok, None
    return ok


def check_seek(pending, pos, now, speed):
    started, before, target, enabled = pending
    elapsed = now - started
    if elapsed < 1.5:
        return None
    if abs(target - before) < 3:
        return "Seek near boundary"
    if abs(pos - target - elapsed * speed) <= 2:
        return "Seek confirmed"
    return "Seek unconfirmed" if enabled else "Seek unavailable"


class Worker(QThread):
    changed = Signal(object, str)
    notice = Signal(str)

    def __init__(self, demo=False):
        super().__init__()
        self.demo = demo
        self.safari_enabled = False
        self.video_id = None
        self.running_apps = set()
        self.scan_at = 0
        self.mac_rows = []
        self.commands = SimpleQueue()
        self.manager = None
        self.hidden = False
        self.minimal = False
        self.metadata = {}
        self.pending = {}
        self.position = 47
        self.playing = True
        self.track = 0

    def run(self):
        if sys.platform == "darwin" and not self.demo:
            self.mac_loop()
        else:
            asyncio.run(self.loop())

    def requestInterruption(self):
        super().requestInterruption()
        self.refresh_mac()

    def refresh_mac(self):
        if sys.platform == "darwin" and not self.demo:
            self.commands.put(("", "", 0))

    def mac_delay(self, rows):
        if self.hidden:
            return 6.0
        return 0.8 if any(row[2] for row in rows) else 2.0

    def mac_loop(self):
        args = ("", "", 0)
        while not self.isInterruptionRequested():
            rows = []
            try:
                rows = self.mac(*args)
                self.changed.emit(rows, "")
            except Exception as exc:
                self.changed.emit([], str(exc))
            # A command, restore or quit wakes the thread without a periodic timer.
            try:
                args = self.commands.get(timeout=self.mac_delay(rows))
                if not args[1]:
                    self.scan_at = 0
            except Empty:
                args = ("", "", 0)

    async def loop(self):
        while not self.isInterruptionRequested():
            args = self.commands.get() if not self.commands.empty() else ("", "", 0)
            try:
                if self.demo:
                    data = self.sample(*args)
                elif sys.platform == "win32":
                    data = await self.windows(*args)
                else:
                    self.changed.emit([], "Use --demo on Linux")
                    return
                self.changed.emit(data, "")
            except Exception as exc:
                self.changed.emit([], str(exc))
            for _ in range(40 if self.hidden and not self.pending else 10):
                if not self.commands.empty() or self.isInterruptionRequested():
                    break
                await asyncio.sleep(0.08)

    def sample(self, source, action, value):
        now = time.monotonic()
        if self.playing:
            self.position += now - getattr(self, "last", now)
        self.last = now
        if action == "stop":
            self.playing = False
            self.position = 0
        if action in ("play", "pause"):
            self.playing = action == "play"
        if action in ("next", "previous"):
            self.track += 1 if action == "next" else -1
            self.position = 0
        if action == "seek":
            self.position = value
        title = ["Night Drive - Signal City", "Polaroid - Late Checkout"][
            self.track % 2
        ]
        return [("DEMO", title, self.playing, self.position % 254, 254)]

    async def windows(self, source, action, value):
        from winrt.windows.media.control import (
            GlobalSystemMediaTransportControlsSessionManager as Manager,
            GlobalSystemMediaTransportControlsSessionPlaybackStatus as Status,
        )

        if self.manager is None:
            self.manager = await Manager.request_async()
        rows = []
        fresh = {}
        for i, session in enumerate(self.manager.get_sessions()):
            name = session.source_app_user_model_id
            requested = bool(action and source == name)
            if requested:
                if action in ("seek", "relative"):
                    info = session.get_playback_info()
                    if self.minimal and not info.controls.is_playback_position_enabled:
                        raise RuntimeError("Seek unavailable in minimal mode")
                    self.pending.pop(name, None)
                    _, pending = await windows_seek(
                        session,
                        action == "relative",
                        value,
                        info.playback_status == Status.PLAYING,
                        info.playback_rate,
                        self.notice.emit,
                    )
                    if pending:
                        self.pending[name] = pending
                else:
                    verb = {"next": "skip_next", "previous": "skip_previous"}.get(
                        action, action
                    )
                    ok = await getattr(session, f"try_{verb}_async")()
                    if not ok:
                        raise RuntimeError("Command declined by player")
                action = ""
            line = session.get_timeline_properties()
            info = session.get_playback_info()
            playing = info.playback_status == Status.PLAYING
            pos, length = timeline(line, playing, info.playback_rate, time.time())
            if name in self.pending:
                speed = info.playback_rate if info.playback_rate is not None else 1
                result = check_seek(
                    self.pending[name], pos, time.monotonic(), speed if playing else 0
                )
                if result:
                    del self.pending[name]
                    print(f"{result} reported={pos:.2f}s", flush=True)
                    self.notice.emit(result)
            key = (i, name)
            now = time.monotonic()
            cached = self.metadata.get(key)
            if (
                not requested
                and cached
                and cached[0] > now
                and cached[1:3] == (playing, length)
                and pos >= cached[3] - 1
            ):
                title = cached[4]
                expires = cached[0]
            else:
                meta = await session.try_get_media_properties_async()
                title = " - ".join(filter(None, (meta.artist, meta.title)))
                expires = now + (3 if playing else 10)
            fresh[key] = (expires, playing, length, pos, title)
            rows.append(
                (
                    name,
                    title,
                    playing,
                    pos,
                    length,
                )
            )
        self.metadata = fresh
        return rows

    def mac(self, source, action, value):
        now = time.monotonic()
        if now >= self.scan_at or not self.running_apps:
            processes = subprocess.run(
                ["/bin/ps", "-x", "-o", "comm="],
                capture_output=True,
                text=True,
                errors="replace",
                timeout=3,
                check=True,
            )
            names = {
                os.path.basename(line.strip()) for line in processes.stdout.splitlines()
            }
            self.running_apps = names.intersection({"Music", "Spotify", "Safari"})
            self.scan_at = now + 3
        running = self.running_apps
        # Only contact the requested player during a command. Keep other rows
        # until the next full poll so the source list stays stable.
        targeted = action and any(row[0] == source for row in self.mac_rows)
        if targeted:
            running = running.intersection(
                {"Safari" if source == safari.SOURCE else source}
            )
        rows, errors = [], []
        for app in ("Music", "Spotify"):
            if app not in running:
                continue
            command = action if app == source else ""
            try:
                row = mac_player(app, command, value)
                if row:
                    rows.append(row)
            except subprocess.TimeoutExpired:
                errors.append(f"{app} timed out")
            except (RuntimeError, ValueError) as exc:
                errors.append(f"{app}: {exc}")
        if self.safari_enabled and "Safari" in running:
            try:
                self.video_id, row = safari.poll(
                    action if source == safari.SOURCE else "", value, self.video_id
                )
                if row and self.safari_enabled:
                    rows.append(row)
            except (ValueError, RuntimeError, subprocess.TimeoutExpired) as exc:
                self.video_id = None
                errors.append(
                    "Safari timed out"
                    if isinstance(exc, subprocess.TimeoutExpired)
                    else str(exc)
                )
        elif not action or source == safari.SOURCE:
            self.video_id = None
        if targeted:
            rows.extend(
                row
                for row in self.mac_rows
                if row[0] != source
                and (
                    row[0] in self.running_apps
                    or (
                        row[0] == safari.SOURCE
                        and self.safari_enabled
                        and "Safari" in self.running_apps
                    )
                )
            )
            order = ("Music", "Spotify", safari.SOURCE)
            rows.sort(key=lambda row: order.index(row[0]))
        self.mac_rows = rows
        if not any(row[2] for row in rows):
            self.scan_at = min(self.scan_at, now + 2)
        message = " / ".join(errors)
        if message and not rows:
            raise RuntimeError(message)
        if message and message != getattr(self, "last_mac_error", ""):
            self.notice.emit(message)
        self.last_mac_error = message
        return rows


def mac_player(app, action, value):
    command = {
        "": "",
        "play": "play",
        "pause": "pause",
        "stop": "pause" if app == "Spotify" else "stop",
        "next": "next track",
        "previous": "previous track",
        "seek": f"set player position to {max(0, int(value))}",
    }[action]
    script = f"""
    if application "{app}" is running then
        tell application "{app}"
            {command}
            set playbackStatus to player state as text
            if playbackStatus is "stopped" then return ""
            set trackTitle to name of current track as text
            try
                set performer to artist of current track
                if performer is not missing value and performer is not "" then set trackTitle to performer & " - " & trackTitle
            end try
            set elapsedSeconds to 0
            set trackLength to 0
            try
                set elapsedSeconds to player position as real
            end try
            try
                set trackLength to duration of current track as real
            end try
            return playbackStatus & tab & (elapsedSeconds as text) & tab & (trackLength as text) & tab & trackTitle
        end tell
    end if"""
    result = subprocess.run(
        ["/usr/bin/osascript", "-e", script], capture_output=True, text=True, timeout=30
    )
    if result.returncode:
        if "-1743" in result.stderr:
            raise RuntimeError("Allow access in Privacy & Security > Automation")
        raise RuntimeError(result.stderr.strip() or "Player unavailable")
    if not result.stdout.strip():
        return None
    state, pos, length, title = result.stdout.strip().split("\t", 3)
    duration = float(length.replace(",", ".")) / (1000 if app == "Spotify" else 1)
    return app, title, state == "playing", float(pos.replace(",", ".")), duration
