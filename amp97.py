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


green = "#8fff70"
ink = "#080f12"
silver = "#d7dbea"
gold = "#ffc155"
actions = ["previous", "play", "pause", "stop", "next"]


class Panel(QWidget):
    def __init__(self, c, k):
        super().__init__(None, Qt.WindowType.Window | Qt.WindowType.FramelessWindowHint)
        self.c, self.k = c, k
        self.setWindowTitle("Amp97 • " + k)
        self.setAcceptDrops(True)
        self.setFixedSize(550, 232)
        self.offset = 0
        self.down = -1

    def paintEvent(self, event):
        p = QPainter(self)
        p.scale(2, 2)
        c = self.c

        def box(x, y, w, h, color):
            p.fillRect(x, y, w, h, QColor(color))

        def bevel(x, y, w, h):
            box(x, y, w, h, "#111424")
            box(x, y, w - 1, h - 1, "#a8aabd")
            box(x + 1, y + 1, w - 2, h - 2, "#454960")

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

        if c.images and classic.draw(self, sprite, box, label):
            p.end()
            return
        bevel(0, 0, 275, 116)
        if self.k == "REMOTE":
            sprite("main", 0, 0, 275, 116)
        if self.k == "DISPLAY":
            sprite("eqmain", 0, 0, 275, 116)
        box(3, 3, 269, 11, "#242740")
        for y in range(5, 13, 3):
            box(16, y, 240, 1, "#9296ae")
        box(91, 3, 93, 11, "#242740")
        label(102, 12, "AMP97 " + self.k)
        label(5, 12, "≡", gold, 10)
        label(259, 12, "×", gold, 11)
        if self.k == "REMOTE":
            sprite("titlebar", 0, 0, 275, 14, 27, 0)
        name, title, playing, pos, length = c.current
        if self.k == "SOURCES":
            box(5, 15, 265, 96, ink)
            sprite("pledit", 0, 0, 25, 20)
            sprite("pledit", 250, 0, 25, 20, 153, 0)
            sprite("pledit", 0, 100, 125, 16, 0, 56)
            sprite("pledit", 125, 100, 150, 16, 126, 56)
            for i, r in enumerate(
                [("", "Automatic", False)] + c.rows[self.offset : self.offset + 5]
            ):
                y = 20 + i * 13
                if r[0] == c.lock:
                    box(9, y, 257, 12, "#313884")
                label(12, y + 9, ("> " if r[2] else "  ") + (r[0] or r[1])[:48], green)
            if not c.images.get("pledit.bmp"):
                label(12, 108, "CLICK TO LOCK   /   SCROLL FOR MORE", gold)
        elif self.k == "DISPLAY":
            box(9, 19, 257, 83, ink)
            label(16, 31, "SIMULATED SPECTRUM   /   CLICK TO TOGGLE", gold)
            for i in range(31):
                for j in range(c.level(i)):
                    box(
                        16 + i * 8,
                        95 - j * 4,
                        6,
                        3,
                        green if j < 9 else gold if j < 12 else "#ff6547",
                    )
            label(12, 112, "DISPLAY ONLY     NO AUDIO CAPTURE")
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
            for i in range(19):
                for j in range(c.level(i) // 2):
                    box(15 + i * 4, 57 - j * 2, 3, 1, green if j < 5 else gold)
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
                box(x, 73, 29, 8, gold)
            for i, s in enumerate(["|◀", "▶", "Ⅱ", "■", "▶|"]):
                x = 16 + i * 23
                if not sprite(
                    "cbuttons", x, 88, 23, 18, i * 23, 18 if self.down == i else 0
                ):
                    bevel(x, 88, 23, 18)
                    label(x + 6, 101, s, gold if i == self.down else silver, 10)
            bevel(136, 89, 31, 16)
            label(139, 100, "SKIN", gold)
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
        x, y = int(e.position().x() / 2), int(e.position().y() / 2)
        c = self.c
        if e.button() == Qt.MouseButton.RightButton or (x < 16 and y < 15):
            menu = QMenu(self)
            for s, fn in [
                ("Open classic skin…", c.choose),
                ("Restore Amp97", lambda: c.load("")),
                ("Display", lambda: c.toggle(1)),
                ("Sources", lambda: c.toggle(2)),
                ("Quit", c.quit),
            ]:
                menu.addAction(s, fn)
            menu.exec(e.globalPosition().toPoint())
        elif y < 15:
            if x >= 262:
                self.close()
            elif self.k == "REMOTE" and 242 <= x < 252:
                self.showMinimized()
            else:
                self.windowHandle().startSystemMove()
        elif self.k == "SOURCES":
            i = (y - 20) // (9 if "pledit.bmp" in c.images else 13)
            if i == 0:
                c.lock = ""
            elif 1 <= i <= 5 and self.offset + i <= len(c.rows):
                c.lock = c.rows[self.offset + i - 1][0]
            c.select()
        elif self.k == "DISPLAY":
            c.sim = not c.sim
        elif 58 <= y < 70:
            if 219 <= x < 265:
                c.toggle(1 if x < 242 else 2)
            elif 107 <= x < 194:
                c.jump(-10 if x < 151 else 10)
        elif 72 <= y < 83:
            c.seek((x - 30) / 219 * c.current[4])
        elif 88 <= y < 107:
            if 16 <= x < 131:
                self.down = (x - 16) // 23
                c.send(actions[self.down])
            elif 136 <= x < (188 if c.images else 167):
                c.choose()

    def mouseReleaseEvent(self, e):
        self.down = -1

    def wheelEvent(self, e):
        self.offset = max(
            0,
            min(
                len(self.c.rows) - 5,
                self.offset + (-1 if e.angleDelta().y() > 0 else 1),
            ),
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
    def __init__(self, demo):
        self.settings = QSettings("Amp97", "Demo" if demo else "Remote")
        self.images = {}
        self.frame = 0
        self.notice_until = 0
        self.sim = True
        self.lock = ""
        self.rows = []
        self.select()
        self.panels = [Panel(self, k) for k in ["REMOTE", "DISPLAY", "SOURCES"]]
        for i, w in enumerate(self.panels):
            w.move(80, 40 + i * 232)
            if self.settings.contains(w.k):
                w.restoreGeometry(self.settings.value(w.k))
            if not i or self.settings.value(w.k + "Open", True, type=bool):
                w.show()
        path = self.settings.value("skin", "")
        if path and Path(path).is_file():
            self.load(path)
        self.worker = Worker(demo)
        self.worker.notice.connect(self.show_notice)
        self.worker.changed.connect(self.receive)
        self.worker.start()
        self.timer = QTimer()
        self.timer.timeout.connect(self.tick)
        self.timer.start(80)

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

    def tick(self):
        self.frame += 1
        for w in self.panels:
            w.update()

    def level(self, i):
        return (
            int(
                8
                + 4 * math.sin(i * 0.5 + self.frame * 0.4)
                + 3 * math.cos(i * 4 - self.frame * 0.23)
            )
            if self.sim and self.current[2]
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
            self.images = skin(path) if path else {}
        except Exception as exc:
            QMessageBox.warning(None, "Cannot load skin", str(exc))
            return
        self.settings.setValue("skin", path)

    def quit(self):
        for w in self.panels:
            self.settings.setValue(w.k, w.saveGeometry())
            self.settings.setValue(w.k + "Open", w.isVisible())
        QApplication.quit()


if __name__ == "__main__":
    app = QApplication(sys.argv)
    controller = Controller("--demo" in sys.argv)
    app.exec()
    controller.worker.requestInterruption()
    controller.worker.wait()
