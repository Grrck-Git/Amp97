from collections import deque
from dataclasses import dataclass
import time
import integration
from PySide6.QtCore import QEvent
import visual
import desktop
import classic
import sys, zipfile, math
from pathlib import Path
from PySide6.QtWidgets import QApplication, QWidget, QFileDialog, QMessageBox, QMenu
from PySide6.QtCore import Qt, QTimer, QSettings
from PySide6.QtGui import QColor, QPainter, QFont, QImage
from media import Worker


def skin(path):
    images = {}
    with zipfile.ZipFile(path) as z:
        if len(z.infolist()) > 512:
            raise ValueError("Too many entries")
        for item in z.infolist():
            key = item.filename.replace("\\", "/").split("/")[-1].lower()
            if key in ("pledit.txt", "viscolor.txt") and item.file_size <= 65536:
                images[key] = classic.read_colors(key, z.read(item))
                continue
            if key == "nums_ex.bmp" and "numbers.bmp" not in images:
                key = "numbers.bmp"
            if (
                key
                not in (
                    "main.bmp",
                    "playpaus.bmp",
                    "text.bmp",
                    "shufrep.bmp",
                    "cbuttons.bmp",
                    "numbers.bmp",
                    "posbar.bmp",
                    "eqmain.bmp",
                    "pledit.bmp",
                    "titlebar.bmp",
                )
                or key in images
            ):
                continue
            if item.file_size > 4000000:
                raise ValueError("Oversized bitmap")
            img = QImage.fromData(z.read(item), "BMP")
            if img.isNull() or max(img.width(), img.height()) > 2048:
                raise ValueError(key)
            images[key] = img
    if (
        "main.bmp" not in images
        or images["main.bmp"].width() < 275
        or images["main.bmp"].height() < 116
    ):
        raise ValueError("Expected classic MAIN.BMP (275 × 116)")
    return images


@dataclass(frozen=True)
class Finish:
    face: str
    edge: str
    highlight: str
    lettering: str
    screen: str
    digits: str
    accent: str
    selected: str
    bars: tuple = ()


DEFAULT = Finish(
    "#454960", "#111424", "#a8aabd", "#d7dbea",
    "#080f12", "#8fff70", "#ffc155", "#313884",
)
DAYBREAK = Finish(
    "#f0e8d6", "#564f47", "#fffdf5", "#071b40",
    "#061838", "#fff4dc", "#ffb438", "#92bbe5",
    ("#061838", "#061838") + ("#ff6725",) * 2 + ("#ffb438",) * 3
    + ("#83e3ff",) * 4 + ("#46bfff",) * 4 + ("#2594ee",) * 3 + ("#83e3ff",) * 5,
)
NIGHTWATCH = Finish(
    "#20252e", "#080a0f", "#808b99", "#e0e8f0",
    "#070f12", "#80ffac", "#ffbb39", "#242f36",
    ("#070f12", "#070f12") + ("#ff8327",) * 2 + ("#ffbb39",) * 3
    + ("#80ffac",) * 6 + ("#46da91",) * 5 + ("#80ffac",) * 5,
)
ORBITAL = {"builtin:Daybreak": DAYBREAK, "builtin:Nightwatch": NIGHTWATCH}
SCALES = (1, 1.5, 2, 2.5, 3, 3.5, 4)
actions = ["previous", "play", "pause", "stop", "next"]


class Panel(QWidget):
    def __init__(self, c, k):
        super().__init__(None, Qt.WindowType.Window | Qt.WindowType.FramelessWindowHint)
        self.c, self.k = c, k
        self.setWindowTitle("Amp97 • " + k)
        self.setAcceptDrops(True)
        self.shaded = False
        self.drag = None
        self.resize_panel(2)
        self.offset = 0
        self.down = -1

    def resize_panel(self, scale):
        self.zoom = scale
        self.setFixedSize(
            math.ceil(275 * scale), round((14 if self.shaded else 116) * scale)
        )

    def shade(self):
        self.shaded = not self.shaded
        desktop.reflow(self.c.panels, self.zoom)

    def paintEvent(self, event):
        p = QPainter(self)
        p.scale(self.zoom, self.zoom)
        c = self.c

        finish = c.finish
        day = finish is DAYBREAK
        green, ink = finish.digits, finish.screen
        silver, gold = finish.lettering, finish.accent
        trim = silver if day else gold

        def box(x, y, w, h, color):
            p.fillRect(x, y, w, h, QColor(color))

        def bevel(x, y, w, h):
            box(x, y, w, h, finish.edge)
            box(x, y, w - 1, h - 1, finish.highlight)
            box(x + 1, y + 1, w - 2, h - 2, finish.face)

        def label(x, y, s, color=silver, size=8):
            f = QFont(
                "Consolas"
                if sys.platform == "win32"
                else "Monaco" if sys.platform == "darwin" else "DejaVu Sans Mono"
            )
            f.setPixelSize(size)
            f.setBold(True)
            p.setFont(f)
            p.setPen(QColor(color))
            p.drawText(x, y, s)

        def sprite(key, x, y, w, h, a=0, b=0):
            img = c.images.get(key + ".bmp")
            if img is None or a + w > img.width() or b + h > img.height():
                return False
            p.drawImage(x, y, img, a, b, w, h)
            return True

        def stripes(x, width):
            for i, color in enumerate(("#ec4c18", "#ffa52b", "#24569a")):
                box(x, 3 + 3 * i, width, 2, color)

        if self.shaded:
            bevel(0, 0, 275, 14)
            if day:
                stripes(3, 11)
            else:
                label(5, 10, "≡", trim, 10)
            box(16, 2, 180, 10, ink)
            _, track, playing, pos, _ = c.current
            title = track or "AMP97"
            if self.k != "REMOTE":
                title = "AMP97   /   " + self.k
            if len(title) > 35:
                title += "   ***   "
                title = (title * 2)[c.frame // 3 % len(title) :]
            label(18, 10, title[:35].upper(), green)
            if self.k == "REMOTE":
                label(199, 10, f"{int(pos)//60:02}:{int(pos)%60:02}")
                for i, t in enumerate(("|<", "Ⅱ" if playing else "▶", ">|")):
                    bevel(226 + i * 11, 2, 11, 10)
                    label(227 + i * 11, 10, t, trim, 7)
            label(263, 11, "×", trim, 10)
            p.end()
            return
        if c.images and classic.draw(self, sprite, box, label, p):
            p.end()
            return
        bevel(0, 0, 275, 116)
        if self.k == "REMOTE":
            sprite("main", 0, 0, 275, 116)
        if self.k == "DISPLAY":
            sprite("eqmain", 0, 0, 275, 116)
        if finish is DEFAULT:
            box(3, 3, 269, 11, "#242740")
            for y in range(5, 13, 3):
                box(16, y, 240, 1, "#9296ae")
            box(91, 3, 93, 11, "#242740")
            label(102, 12, "AMP97 " + self.k)
        else:
            if day:
                stripes(18, 52)
            label(82 if day else 22, 11, "AMP97 " + self.k, silver, 9)
            box(3, 14, 269, 1, finish.edge)
            box(175, 10, 61, 1, silver)
            for i in range(21):
                h = 4 if i % 5 == 0 else 2
                box(175 + 3 * i, 10 - h, 1, h, silver)
            box(254, 6, 6, 2, trim)
        label(5, 12, "≡", trim, 10)
        if self.k == "REMOTE":
            label(243, 10, "_", trim, 10)
        label(263, 12, "×", trim, 11)
        if self.k == "REMOTE":
            sprite("titlebar", 0, 0, 275, 14, 27, 0)
        name, title, playing, pos, length = c.current
        if self.k == "SOURCES":
            if day:
                box(4, 15, 267, 97, silver)
            box(5, 15, 265, 96, finish.face if day else ink)
            sprite("pledit", 0, 0, 25, 20)
            sprite("pledit", 250, 0, 25, 20, 153, 0)
            sprite("pledit", 0, 100, 125, 16, 0, 56)
            sprite("pledit", 125, 100, 150, 16, 126, 56)
            for i, r in enumerate(
                [("", "Automatic", False)] + c.rows[self.offset : self.offset + 5]
            ):
                y = 20 + i * 13
                if r[0] == c.lock:
                    box(9, y, 257, 12, finish.selected)
                    if finish is NIGHTWATCH:
                        box(9, y, 257, 12, gold)
                        box(10, y + 1, 255, 10, finish.selected)
                label(12, y + 9, ("> " if r[2] else "  ") + (r[0] or r[1])[:48], silver if day else green)
            if not c.images.get("pledit.bmp"):
                label(12, 108, "CLICK TO LOCK   /   SCROLL FOR MORE", trim)
        elif self.k == "DISPLAY":
            box(9, 19, 257, 83, ink)
            label(16, 31, c.mode.upper() + "   /   CLICK TO TOGGLE", gold)
            visual.draw(c, box, 16, 34, 248, 64, p, finish.bars)
            label(
                12,
                112,
                (
                    "SYSTEM OUTPUT MIX"
                    if c.capture
                    else "DISPLAY ONLY     NO AUDIO CAPTURE"
                ),
            )
        else:
            box(10, 21, 90, 40, ink)
            box(110, 22, 156, 13, ink)
            text = (
                c.notice if c.frame < c.notice_until else title
            ).upper() or "WAITING FOR MEDIA"
            if len(text) > 26:
                text += "   ***   "
                n = c.frame // 3 % len(text)
                text = (text + text)[n:]
            label(113, 32, text[:27], green, 9)
            label(14, 37, "▶" if playing else "Ⅱ", green, 10)
            digits = f"{int(pos)//60:02}{int(pos)%60:02}"[-4:]
            for i, d in enumerate(digits):
                x = [36, 48, 66, 78][i]
                if not sprite("numbers", x, 26, 9, 13, int(d) * 9, 0):
                    label(x, 39, d, green, 16)
            label(58, 37, ":", green, 12)
            visual.draw(c, box, 15, 43, 76, 16, p, finish.bars)
            box(110, 38, 156, 13, ink)
            label(113, 48, name[:30] or "NO SESSION", gold)
            for x, w, s in [
                (107, 43, "-10 SEC"),
                (151, 43, "+10 SEC"),
                (219, 23, "EQ"),
                (242, 23, "PL"),
            ]:
                bevel(x, 58, w, 12)
                label(x + 5, 67, s)
            if not sprite("posbar", 16, 72, 248, 10):
                box(16, 74, 248, 6, ink)
            x = 16 + int(219 * min(1, max(0, pos / length))) if length else 16
            if not sprite("posbar", x, 72, 29, 10, 248):
                box(x, 73, 29, 8, "#ec4c18" if day else gold)
            for i, s in enumerate(["|◀", "▶", "Ⅱ", "■", "▶|"]):
                x = 16 + i * 23
                if not sprite(
                    "cbuttons", x, 88, 23, 18, i * 23, 18 if self.down == i else 0
                ):
                    bevel(x, 88, 23, 18)
                    color = silver
                    if day and i == 1:
                        box(x + 1, 89, 21, 16, "#da4911")
                        color = "#ffffff"
                    elif finish is NIGHTWATCH and i == 1:
                        color = green
                    if i == self.down:
                        color = gold
                        if day:
                            box(x + 1, 89, 21, 16, ink)
                    label(x + 6, 101, s, color, 10)
            bevel(136, 89, 31, 16)
            label(139, 100, "SKIN", trim)
            box(174, 89, 89, 16, ink)
            label(
                178,
                100,
                (
                    "REMOTE • 97"
                    if not length
                    else f"{int(length)//60:02}:{int(length)%60:02}  TOTAL"
                ),
                green,
            )
        p.end()

    def mousePressEvent(self, e):
        x, y = int(e.position().x() / self.zoom), int(e.position().y() / self.zoom)
        c = self.c
        if e.button() == Qt.MouseButton.RightButton or (x < 16 and y < 15):
            menu = QMenu(self)
            menu.addAction("Resource usage", c.resources)
            if c.services:
                c.services.populate(menu)
            modes = menu.addMenu("Visualization")
            for mode in visual.MODES:
                action = modes.addAction(mode)
                action.setCheckable(True)
                action.setChecked(c.mode == mode)
                action.setEnabled(
                    not mode.startswith("Live") or visual.supported()
                )
                action.triggered.connect(lambda checked, m=mode: c.set_mode(m))
            for title, checked, fn in [
                ("Windowshade", self.shaded, self.shade),
                ("Always on top", c.pinned, c.pin),
            ]:
                action = menu.addAction(title)
                action.setCheckable(True)
                action.setChecked(checked)
                action.triggered.connect(fn)
            sizes = menu.addMenu("Scale")
            for size in SCALES:
                action = sizes.addAction(f"{size}×")
                action.setCheckable(True)
                action.setChecked(size == self.zoom)
                action.triggered.connect(
                    lambda checked, n=size: desktop.reflow(c.panels, n)
                )
            menu.addAction("Reset layout", c.reset_layout)
            menu.addSeparator()
            orbital = menu.addMenu("Orbital Series")
            for key, finish in ORBITAL.items():
                action = orbital.addAction(key.split(":")[1])
                action.setCheckable(True)
                action.setChecked(c.finish is finish)
                action.triggered.connect(lambda checked, path=key: c.load(path))
            for s, fn in [
                ("Open classic skin…", c.choose),
                ("Restore Amp97", lambda: c.load("")),
                ("Display", lambda: c.toggle(1)),
                ("Sources", lambda: c.toggle(2)),
                ("Quit", c.quit),
            ]:
                menu.addAction(s, fn)
            menu.exec(e.globalPosition().toPoint())
            menu.deleteLater()
        elif y < 15:
            if x >= 262:
                self.close()
            elif self.shaded and self.k == "REMOTE" and 226 <= x < 259:
                c.send(
                    ("previous", "pause" if c.current[2] else "play", "next")[
                        (x - 226) // 11
                    ]
                )
            elif not self.shaded and 252 <= x < 262:
                self.shade()
            elif not self.shaded and self.k == "REMOTE" and 242 <= x < 252:
                self.showMinimized()
            else:
                solo = e.modifiers() & Qt.KeyboardModifier.ShiftModifier
                members = [self] if solo else desktop.group(self, c.panels)
                self.drag = (
                    e.globalPosition().toPoint(),
                    {w: w.geometry() for w in members},
                )
        elif self.k == "SOURCES":
            i = (y - 20) // (9 if "pledit.bmp" in c.images else 13)
            if i == 0:
                c.lock = ""
            elif 1 <= i <= 5 and self.offset + i <= len(c.rows):
                c.lock = c.rows[self.offset + i - 1][0]
            c.select()
        elif self.k == "DISPLAY" or (15 <= x < 100 and 43 <= y < 59):
            c.set_mode(c.last_mode if c.mode == "Off" else "Off")
        elif 58 <= y < 70:
            if 219 <= x < 265:
                c.toggle(1 if x < 242 else 2)
            elif 107 <= x < 194:
                c.jump(-10 if x < 151 else 10)
        elif 72 <= y < 83:
            c.seek((x - 30) / 219 * c.current[4])
        elif 88 <= y < 107:
            if 16 <= x < 131:
                self.update()
                self.down = (x - 16) // 23
                c.send(actions[self.down])
            elif 136 <= x < (188 if c.images else 167):
                c.choose()

    def mouseDoubleClickEvent(self, e):
        if (
            e.button() == Qt.MouseButton.LeftButton
            and e.position().y() < 14 * self.zoom
            and 16 <= e.position().x() / self.zoom < 226
        ):
            self.drag = None
            self.shade()

    def mouseMoveEvent(self, e):
        if self.drag and e.buttons() & Qt.MouseButton.LeftButton:
            origin, rects = self.drag
            point = e.globalPosition().toPoint()
            delta = point - origin
            if not e.modifiers() & Qt.KeyboardModifier.AltModifier:
                area = (
                    QApplication.screenAt(point) or self.screen()
                ).availableGeometry()
                delta += desktop.snap(
                    [r.translated(delta) for r in rects.values()],
                    [
                        w.geometry()
                        for w in self.c.panels
                        if w.isVisible() and w not in rects
                    ],
                    area,
                )
            for w, r in rects.items():
                w.move(r.topLeft() + delta)

    def mouseReleaseEvent(self, e):
        self.update()
        self.drag = None
        self.down = -1

    def wheelEvent(self, e):
        self.offset = max(
            0,
            min(
                len(self.c.rows) - 5,
                self.offset + (-1 if e.angleDelta().y() > 0 else 1),
            ),
        )

    def changeEvent(self, e):
        super().changeEvent(e)
        if (
            e.type() == QEvent.Type.WindowStateChange
            and self.k == "REMOTE"
            and self.isMinimized()
        ):
            service = self.c.services
            if service and service.tray and service.auto:
                QTimer.singleShot(
                    0, lambda: service.hide() if self.isMinimized() else None
                )

    def closeEvent(self, e):
        if self.k == "REMOTE":
            self.c.quit()
        else:
            self.hide()

    def dragEnterEvent(self, e):
        if e.mimeData().hasUrls():
            e.acceptProposedAction()

    def dropEvent(self, e):
        self.c.load(e.mimeData().urls()[0].toLocalFile())


class Controller:
    def __init__(self, demo, minimal=False):
        self.minimal = minimal
        self.services = None
        self.settings = QSettings("Amp97", "Demo" if demo else "Remote")
        self.finish = DEFAULT
        self.images = {}
        self.frame = 0
        self.epoch = time.monotonic()
        self.cpu_samples = deque([(self.epoch, time.process_time())], maxlen=11)
        self.previous = {}
        self.retiring = None
        self.notice_until = 0
        self.capture = None
        self.mode = self.last_mode = "Simulated"
        self.bars, self.trace = visual.EMPTY
        self.lock = ""
        self.rows = []
        self.select()
        self.pinned = self.settings.value("pinned", False, type=bool)
        self.panels = [Panel(self, k) for k in ["REMOTE", "DISPLAY", "SOURCES"]]
        for i, w in enumerate(self.panels):
            w.shaded = self.settings.value(w.k + "Shade", False, type=bool)
            zoom = self.settings.value("zoom", 2, type=float)
            w.resize_panel(zoom if zoom in SCALES else 2)
            w.setWindowFlag(Qt.WindowType.WindowStaysOnTopHint, self.pinned)
            w.move(80, 40 + i * w.height())
            saved = self.settings.value(w.k + "Position")
            if saved is not None and QApplication.screenAt(saved) is not None:
                w.move(saved)
            elif self.settings.contains(w.k):
                w.restoreGeometry(self.settings.value(w.k))
            if not i or self.settings.value(w.k + "Open", True, type=bool):
                w.show()
        path = self.settings.value("skin", "")
        if path in ORBITAL or (path and Path(path).is_file()):
            self.load(path)
        self.worker = Worker(demo)
        self.worker.minimal = minimal
        if sys.platform == "darwin" and not (minimal or demo):
            self.worker.safari_enabled = self.settings.value("safariYouTube", False, type=bool)
        self.worker.notice.connect(self.show_notice)
        self.worker.changed.connect(self.receive)
        self.worker.start()
        self.timer = QTimer()
        self.timer.timeout.connect(self.tick)
        self.timer.start(80)
        default = (
            "Off" if self.settings.value("visualOff", False, type=bool) else "Simulated"
        )
        mode = self.settings.value("visualMode", default)
        if minimal:
            self.mode = "Off"
        elif mode in visual.MODES and (
            not mode.startswith("Live") or visual.supported()
        ):
            self.set_mode(mode)

    def show_notice(self, message):
        self.notice = message
        self.notice_until = self.frame + 100

    def receive(self, rows, error):
        if error:
            self.notice = error
            self.notice_until = self.frame + 50
        self.rows = rows
        self.select()
        if error:
            self.current = ("", error, False, 0, 0)
        for w in self.panels:
            w.setToolTip(error or self.current[1])

    def select(self):
        self.current = next(
            (
                (r for r in self.rows if r[0] == self.lock)
                if self.lock
                else (r for r in self.rows if r[2])
            ),
            (
                ("", "Locked source offline", False, 0, 0)
                if self.lock
                else self.rows[0] if self.rows else ("", "", False, 0, 0)
            ),
        )

    def send(self, action, value=0):
        if self.current[0]:
            self.worker.commands.put((self.current[0], action, value))

    def jump(self, delta):
        if sys.platform == "win32" and not self.worker.demo:
            self.send("relative", delta)
        else:
            self.seek(self.current[3] + delta)

    def seek(self, value):
        if self.current[4] > 0:
            self.send("seek", max(0, min(value, self.current[4])))

    def set_mode(self, mode):
        if self.minimal:
            self.show_notice("Minimal mode")
            return
        if mode.startswith("Live"):
            self.sync_capture(any(
                w.isVisible() and not w.isMinimized() and not w.shaded and w.k != "SOURCES"
                for w in self.panels
            ))
            self.show_notice(mode)
        else:
            self.sync_capture(False)
            self.bars, self.trace = visual.EMPTY
        self.mode = mode
        if mode != "Off":
            self.last_mode = mode
        self.settings.setValue("visualMode", mode)
        self.timer.setInterval(60 if self.capture else 80)
        self.previous.clear()

    def sync_capture(self, needed):
        if not needed and self.capture:
            self.capture.stop.set()
            self.retiring, self.capture = self.capture, None
            self.bars, self.trace = visual.EMPTY
        elif needed and not self.capture:
            if self.retiring and self.retiring.is_alive():
                return
            self.retiring = None
            self.capture = visual.Capture()
            self.capture.start()

    def resources(self):
        integration.resources(self)

    def tick(self):
        now = time.monotonic()
        if now - self.cpu_samples[-1][0] >= 1:
            self.cpu_samples.append((now, time.process_time()))
        shown = [w for w in self.panels if w.isVisible() and not w.isMinimized()]
        restored = self.worker.hidden and bool(shown)
        self.worker.hidden = not shown
        if restored:
            self.worker.refresh_mac()
        visible_meter = any(not w.shaded and w.k != "SOURCES" for w in shown)
        self.sync_capture(visible_meter and self.mode.startswith("Live"))
        if self.capture and self.capture.error:
            error = self.capture.error
            print("Loopback unavailable:", error, flush=True)
            self.set_mode("Simulated")
            self.show_notice(error if sys.platform == "darwin" else "No output - simulated")
        if self.capture:
            values, self.trace = self.capture.latest
            self.bars = tuple(max(v, b - 2) for v, b in zip(values, self.bars))
        self.frame = int((time.monotonic() - self.epoch) / 0.08)
        name, title, playing, pos, length = self.current
        notice = self.notice if self.frame < self.notice_until else ""
        scrolling = len(notice or title) > 26
        animated = visible_meter and (
            self.capture or (self.mode == "Simulated" and playing)
        )
        delay = (
            500
            if not shown
            else 60 if self.capture else 100 if animated or scrolling else 200
        )
        if self.timer.interval() != delay:
            self.timer.setInterval(delay)
        if not shown:
            return
        levels = (
            self.trace
            if self.mode == "Live oscilloscope"
            else self.bars if self.capture else self.frame if animated else None
        )
        for w in shown:
            key = (w.shaded, self.mode, w.zoom)
            if w.k == "REMOTE":
                key += (
                    name,
                    title,
                    playing,
                    int(pos),
                    length,
                    notice,
                    self.frame // 3 if scrolling else 0,
                    w.down,
                    self.panels[1] in shown,
                    self.panels[2] in shown,
                )
            elif w.k == "SOURCES":
                key += (self.lock, w.offset, tuple((r[0], r[2]) for r in self.rows))
            if not w.shaded and w.k != "SOURCES":
                key += (levels,)
            if self.previous.get(w) != key:
                self.previous[w] = key
                w.update()

    def level(self, i):
        if self.capture:
            return self.bars[i]
        return (
            int(
                8
                + 4 * math.sin(i * 0.5 + self.frame * 0.4)
                + 3 * math.cos(i * 4 - self.frame * 0.23)
            )
            if self.mode == "Simulated" and self.current[2]
            else 0
        )

    def toggle(self, i):
        w = self.panels[i]
        w.setVisible(not w.isVisible())

    def choose(self):
        path = QFileDialog.getOpenFileName(
            None, "Classic skin", "", "Skins (*.wsz *.zip *.WSZ)"
        )[0]
        if path:
            self.load(path)

    def load(self, path):
        try:
            finish = ORBITAL.get(path, DEFAULT)
            self.images = skin(path) if path and finish is DEFAULT else {}
        except Exception as exc:
            QMessageBox.warning(None, "Cannot load skin", str(exc))
            return
        self.finish = finish
        self.previous.clear()
        self.settings.setValue("skin", path)

    def pin(self):
        self.pinned = not self.pinned
        for w in self.panels:
            visible, pos = w.isVisible(), w.pos()
            w.setWindowFlag(Qt.WindowType.WindowStaysOnTopHint, self.pinned)
            w.move(pos)
            if visible:
                w.show()

    def reset_layout(self):
        area = self.panels[0].screen().availableGeometry()
        scale = 2 if area.height() >= 696 and area.width() >= 550 else 1
        for i, w in enumerate(self.panels):
            w.shaded = False
            w.resize_panel(scale)
            w.move(
                area.left() + (area.width() - w.width()) // 2,
                area.top() + i * w.height(),
            )
            w.showNormal()

    def save_layout(self):
        self.settings.setValue("zoom", self.panels[0].zoom)
        self.settings.setValue("pinned", self.pinned)
        for w in self.panels:
            self.settings.setValue(w.k + "Shade", w.shaded)
            self.settings.setValue(w.k + "Position", w.pos())
            self.settings.setValue(w.k, w.saveGeometry())
            self.settings.setValue(
                w.k + "Open",
                w.isVisible() or bool(self.services and w in self.services.hidden),
            )
        self.settings.sync()

    def quit(self):
        self.save_layout()
        QApplication.quit()


if __name__ == "__main__":
    app = QApplication(sys.argv)
    if "--check-bundle" in sys.argv:
        # Exercise Qt platform loading and all panels without contacting players.
        import os
        if os.environ.get("AMP97_AUDIO") == "1":
            import mac_audio
            mac_audio.library()
            visual.analyze(bytes(4096), 1, 48000)
        controller = Controller(True)
        try:
            app.processEvents()
            if any(w.grab().isNull() for w in controller.panels):
                raise RuntimeError("Could not render Amp97 panels")
        finally:
            controller.worker.requestInterruption()
            controller.worker.wait()
        sys.exit(0)
    if sys.platform == "win32" and "--demo" not in sys.argv:
        from PySide6.QtCore import QLockFile, QStandardPaths

        folder = (
            Path(
                QStandardPaths.writableLocation(
                    QStandardPaths.StandardLocation.AppLocalDataLocation
                )
            )
            / "Amp97"
        )
        folder.mkdir(parents=True, exist_ok=True)
        lock = QLockFile(str(folder / "instance.lock"))
        lock.setStaleLockTime(0)
        if not lock.tryLock(0):
            QMessageBox.information(
                None, "Amp97", "Cannot start a second copy. Check the tray for Amp97."
            )
            sys.exit(1)
    controller = Controller("--demo" in sys.argv, "--minimal" in sys.argv)
    if not controller.minimal:
        controller.services = integration.Integration(controller)
    app.exec()
    if controller.services:
        controller.services.shutdown()
    if controller.capture:
        controller.capture.stop.set()
        controller.capture.join(2)
    controller.worker.requestInterruption()
    controller.worker.wait()
