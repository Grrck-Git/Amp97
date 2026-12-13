import visual

"""Winamp 2 bitmap layout. All coordinates are unscaled skin pixels."""

import re
from PySide6.QtGui import QColor


def read_colors(key, data):
    text = data.decode("latin1")
    if key == "pledit.txt":
        return {
            k.lower(): v
            for k, v in re.findall(
                r"(?im)^\s*(normal|current|normalbg|selectedbg)\s*=\s*(#[0-9a-f]{6})",
                text,
            )
        }
    colors = []
    for line in text.splitlines():
        m = re.match(r"\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})", line)
        if m:
            colors.append(QColor(*(min(255, int(x)) for x in m.groups())).name())
            if len(colors) == 24:
                break
    return colors


ROWS = ['ABCDEFGHIJKLMNOPQRSTUVWXYZ"@', "0123456789..:()-'!_+\\/[]^&%,=$#", "ÄÖÅ?*"]


def draw(panel, sprite, box, label, p):
    c = panel.c
    images = c.images
    name, title, playing, pos, length = c.current
    colors = images.get("viscolor.txt", [])

    def color(i, default):
        return colors[i] if len(colors) > i else default

    fg = color(2, "#8fff70")
    bg = color(0, "#080f12")

    def text(x, y, value, width):
        sheet = images.get("text.bmp")
        value = value.upper()[:width]
        if (
            sheet is None
            or sheet.width() < 155
            or sheet.height() < 18
            or any(ch != " " and not any(ch in row for row in ROWS) for ch in value)
        ):
            box(x, y, width * 5, 8, bg)
            label(x, y + 7, value, fg, 8)
            return
        for i, ch in enumerate(value.ljust(width)):
            if ch == " ":
                sprite("text", x + i * 5, y, 5, 6, 145, 0)
            else:
                row = next(j for j, r in enumerate(ROWS) if ch in r)
                sprite("text", x + i * 5, y, 5, 6, ROWS[row].index(ch) * 5, row * 6)

    if panel.k == "SOURCES":
        if "pledit.bmp" not in images:
            return False
        palette = images.get("pledit.txt", {})
        box(0, 0, 275, 116, palette.get("normalbg", bg))
        sprite("pledit", 0, 0, 25, 20)
        for x in (25, 50, 75, 200, 225):
            sprite("pledit", x, 0, 25, 20, 127, 0)
        sprite("pledit", 100, 0, 100, 20, 26, 0)
        sprite("pledit", 250, 0, 25, 20, 153, 0)
        for y in (20, 49):
            sprite("pledit", 0, y, 12, 29, 0, 42)
            sprite("pledit", 255, y, 20, 29, 31, 42)
        sprite("pledit", 0, 78, 125, 38, 0, 72)
        sprite("pledit", 125, 78, 150, 38, 126, 72)
        for i, r in enumerate(
            [("", "Automatic", False)] + c.rows[panel.offset : panel.offset + 5]
        ):
            y = 20 + i * 9
            if r[0] == c.lock:
                box(12, y, 243, 9, palette.get("selectedbg", "#313884"))
            label(
                14,
                y + 8,
                ("> " if r[2] else "  ") + (r[0] or r[1])[:46],
                palette.get("current" if r[2] else "normal", fg),
            )
        return True
    if panel.k == "DISPLAY":
        if not sprite("eqmain", 0, 0, 275, 116):
            return False
        sprite("eqmain", 0, 0, 275, 14, 0, 134)
        if c.mode == "Live oscilloscope":
            box(14, 36, 248, 64, bg)
            visual.draw(c, box, 14, 36, 248, 64, p)
            return True
        for i, x in enumerate([21] + [78 + 18 * j for j in range(10)]):
            level = c.level(round((i - 1) * 30 / 9)) if i else 7
            frame = 14 if not i or c.mode == "Off" else 27 - min(27, level * 2)
            sprite(
                "eqmain",
                x,
                38,
                14,
                63,
                13 + 15 * (frame % 14),
                164 + 65 * (frame // 14),
            )
            sprite("eqmain", x + 1, 38 + round(frame * 52 / 27), 11, 11, 0, 164)
        return True
    sprite("main", 0, 0, 275, 116)
    sprite("titlebar", 0, 0, 275, 14, 27, 0)
    value = (c.notice if c.frame < c.notice_until else title) or "WAITING FOR MEDIA"
    if len(value) > 31:
        value += "   ***   "
        value = (value * 2)[c.frame // 3 % len(value) :]
    text(111, 27, value, 31)
    text(111, 43, name or "NO SESSION", 30)
    if not sprite("playpaus", 24, 28, 9, 9, 0 if playing else 9 if name else 18):
        label(24, 36, "▶" if playing else "Ⅱ", fg)
    digits = f"{int(pos)//60:02}{int(pos)%60:02}"[-4:]
    for x, d in zip((48, 60, 78, 90), digits):
        if not sprite("numbers", x, 26, 9, 13, int(d) * 9):
            label(x, 38, d, fg, 14)
    box(24, 43, 76, 16, bg)
    visual.draw(c, box, 24, 43, 76, 16, p)
    for x, s in [(108, "-10 SEC"), (153, "+10 SEC")]:
        text(x, 61, s, 8)
    for i, x in enumerate((219, 242)):
        if not sprite(
            "shufrep", x, 58, 23, 12, i * 23, 73 if c.panels[i + 1].isVisible() else 61
        ):
            text(x, 61, ("EQ", "PL")[i], 3)
    if not sprite("posbar", 16, 72, 248, 10):
        box(16, 74, 248, 6, bg)
    x = 16 + int(219 * min(1, max(0, pos / length))) if length else 16
    if not sprite("posbar", x, 72, 29, 10, 248):
        box(x, 73, 29, 8, fg)
    for i, s in enumerate(("|◀", "▶", "Ⅱ", "■", "▶|")):
        x = 16 + i * 23
        if not sprite(
            "cbuttons",
            x,
            88,
            22 if i == 4 else 23,
            18,
            i * 23,
            18 if panel.down == i else 0,
        ):
            label(x + 5, 101, s, fg, 10)
    if not sprite("cbuttons", 136, 89, 22, 16, 114, 0):
        text(136, 94, "SKIN", 4)
    text(
        166,
        94,
        "SKIN   "
        + (f"{int(length)//60:02}:{int(length)%60:02}" if length else "AMP97"),
        15,
    )
    return True
