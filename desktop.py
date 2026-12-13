"""Docking in Qt desktop coordinates, independent of skin pixels."""

from PySide6.QtCore import QPoint, QRect
from PySide6.QtWidgets import QApplication


def attached(a, b):
    return (
        (a.x() + a.width() == b.x() or b.x() + b.width() == a.x())
        and max(a.top(), b.top()) <= min(a.bottom(), b.bottom())
    ) or (
        (a.y() + a.height() == b.y() or b.y() + b.height() == a.y())
        and max(a.left(), b.left()) <= min(a.right(), b.right())
    )


def group(root, windows):
    result = [root]
    for w in result:
        result.extend(
            v
            for v in windows
            if v not in result
            and v.isVisible()
            and attached(w.geometry(), v.geometry())
        )
    return result


def snap(moving, others, area):
    xs, ys = [], []
    for a in moving:
        xs.extend([area.left() - a.left(), area.right() - a.right()])
        ys.extend([area.top() - a.top(), area.bottom() - a.bottom()])
        for b in others:
            if a.adjusted(-12, -12, 12, 12).intersects(b):
                xs.extend(
                    [
                        b.left() - a.right() - 1,
                        b.right() + 1 - a.left(),
                        b.left() - a.left(),
                        b.right() - a.right(),
                    ]
                )
                ys.extend(
                    [
                        b.top() - a.bottom() - 1,
                        b.bottom() + 1 - a.top(),
                        b.top() - a.top(),
                        b.bottom() - a.bottom(),
                    ]
                )

    def nearest(values):
        return min((n for n in values if abs(n) <= 12), key=abs, default=0)

    return QPoint(nearest(xs), nearest(ys))


def reflow(windows, scale):
    old = {w: w.geometry() for w in windows}
    for w in windows:
        w.resize_panel(scale)
    placed = set()
    for root in windows:
        if root in placed:
            continue
        queue = [root]
        placed.add(root)
        for w in queue:
            a = old[w]
            for v, b in old.items():
                if v in placed or not attached(a, b):
                    continue
                dx = round((b.x() - a.x()) * w.width() / a.width())
                dy = round((b.y() - a.y()) * w.width() / a.width())
                if b.top() == a.bottom() + 1:
                    dy = w.height()
                elif a.top() == b.bottom() + 1:
                    dy = -v.height()
                elif a.bottom() == b.bottom():
                    dy = w.height() - v.height()
                v.move(w.pos() + QPoint(dx, dy))
                placed.add(v)
                queue.append(v)
    for w in windows:
        title = QRect(w.x(), w.y(), w.width(), round(14 * scale))
        if not any(
            s.availableGeometry().intersected(title).width() >= 60
            for s in QApplication.screens()
        ):
            area = root.screen().availableGeometry()
            w.move(
                area.left(),
                area.bottom()
                - round(14 * scale)
                + 1
                - windows.index(w) * round(14 * scale),
            )
