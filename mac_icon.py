"""Generate a macOS icon set from the Daybreak palette at build time."""

from pathlib import Path
from PySide6.QtCore import Qt
from PySide6.QtGui import QImage, QPainter, QColor


def render(size):
    img = QImage(size, size, QImage.Format.Format_ARGB32_Premultiplied)
    img.fill(Qt.GlobalColor.transparent)
    p = QPainter(img)
    p.scale(size / 128, size / 128)
    p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.setPen(Qt.PenStyle.NoPen)
    for offset, radius, color in [(10, 24, "#f0e8d6"), (18, 18, "#061838")]:
        p.setBrush(QColor(color))
        p.drawRoundedRect(
            offset, offset, 128 - 2 * offset, 128 - 2 * offset, radius, radius
        )
    for i, height in enumerate((22, 40, 54, 32, 16)):
        x = 30 + i * 14
        p.fillRect(x, 94 - height, 11, height, QColor("#83e3ff"))
        p.fillRect(x, 84 - height, 11, 7, QColor("#ff762d"))
    p.end()
    return img


if __name__ == "__main__":
    folder = Path("build/Amp97.iconset")
    folder.mkdir(parents=True, exist_ok=True)
    for n in (16, 32, 128, 256, 512):
        for scale, suffix in [(1, ""), (2, "@2x")]:
            if not render(n * scale).save(str(folder / f"icon_{n}x{n}{suffix}.png")):
                raise OSError("Unable to save icon")
