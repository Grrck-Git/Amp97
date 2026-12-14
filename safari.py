"""Opt-in control of the selected YouTube tab in Safari's front window."""

import json
import subprocess

SOURCE = "YouTube · Safari"

# Check the origin again inside the page in case navigation raced the URL check.
SCRIPT = """
((action, position, expected) => {
  if (!['https://www.youtube.com','https://youtube.com'].includes(location.origin)) return '';
  const video = document.querySelector('#movie_player video.html5-main-video');
  if (!video || !video.readyState) return '';
  const id = new URL(location.href).searchParams.get('v');
  if (!id || location.pathname !== '/watch') return '';
  if (action && expected === id) {
    switch (action) {
      case 'play': video.play().catch(() => {}); break;
      case 'pause': video.pause(); break;
      case 'stop': video.pause(); video.currentTime = 0; break;
      case 'seek': if (Number.isFinite(video.duration))
        video.currentTime = Math.min(position, video.duration);
        break;
      case 'next': case 'previous':
        const button = document.querySelector('#movie_player .ytp-' +
          (action === 'next' ? 'next' : 'prev') + '-button');
        if (button && button.offsetWidth && button.getAttribute('aria-disabled') !== 'true')
          button.click();
        break;
    }
  }
  const title = document.querySelector('ytd-watch-metadata h1')?.textContent.trim()
    || document.title.replace(/ - YouTube$/, '');
  return JSON.stringify([id, title, !video.paused && !video.ended,
    video.currentTime, video.duration]);
})
"""


def poll(action, value, expected):
    args = json.dumps([action, max(0, int(value)), expected])
    code = SCRIPT + "(..." + args + ")"
    # Pass JavaScript as an argument, separate from the AppleScript source.
    script = """
    on run argv
        set jsCode to item 1 of argv
        if application "Safari" is not running then return ""
        tell application "Safari"
            if (count of windows) is 0 then return ""
            set targetTab to current tab of front window
            set addressText to URL of targetTab
            if addressText is missing value then return ""
            if addressText starts with "https://www.youtube.com/watch?" or addressText starts with "https://youtube.com/watch?" then
                return do JavaScript jsCode in targetTab
            end if
            return ""
        end tell
    end run
    """
    result = subprocess.run(
        ["/usr/bin/osascript", "-e", script, code],
        capture_output=True,
        text=True,
        timeout=8,
    )
    if result.returncode:
        if "-1743" in result.stderr:
            raise RuntimeError("Allow Safari in Automation settings")
        raise RuntimeError("Check Safari JavaScript from Apple Events")
    if not result.stdout.strip():
        return None, None
    payload = json.loads(result.stdout)
    if not isinstance(payload, list) or len(payload) != 5:
        raise ValueError("Invalid Safari response")
    key, title, playing, pos, length = payload
    if not isinstance(key, str) or not isinstance(title, str):
        raise ValueError("Invalid Safari track")
    for number in (pos, length):
        if number is not None and (
            not isinstance(number, (float, int)) or not 0 <= number < 1e9
        ):
            raise ValueError("Invalid Safari timing")
    return key, (SOURCE, title[:512], playing is True, pos or 0, length or 0)
