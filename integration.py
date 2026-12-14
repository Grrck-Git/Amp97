"""Optional desktop services for the running application."""

import ctypes
import mac_desktop
from ctypes import wintypes
from pathlib import Path
import sys
from PySide6.QtCore import QAbstractNativeEventFilter, QTimer
from PySide6.QtGui import QIcon, QPixmap, QColor, QPainter
from PySide6.QtWidgets import QApplication, QSystemTrayIcon, QMenu, QMessageBox

RUN_KEY = r"Software\Microsoft\Windows\CurrentVersion\Run"


def startup(enable=None):
    import winreg

    exe = Path(sys.executable).with_name("pythonw.exe")
    command = f'"{exe}" "{Path(__file__).resolve().with_name("amp97.py")}"'
    access = winreg.KEY_QUERY_VALUE
    if enable is not None:
        access |= winreg.KEY_SET_VALUE
    try:
        handle = winreg.OpenKey(winreg.HKEY_CURRENT_USER, RUN_KEY, 0, access)
    except FileNotFoundError:
        if not enable:
            return False
        handle = winreg.CreateKeyEx(winreg.HKEY_CURRENT_USER, RUN_KEY, 0, access)
    with handle as key:
        try:
            existing = winreg.QueryValueEx(key, "Amp97")[0]
        except FileNotFoundError:
            existing = None
        if enable is True:
            if not exe.exists() or len(command) > 260:
                raise OSError(
                    "Check pythonw.exe and the length of the installation path."
                )
            winreg.SetValueEx(key, "Amp97", 0, winreg.REG_SZ, command)
        elif enable is False and existing == command:
            winreg.DeleteValue(key, "Amp97")
        return existing == command


class Hotkeys(QAbstractNativeEventFilter):
    def __init__(self, actions, api):
        super().__init__()
        self.api = api
        self.actions = actions
        self.active = {}

    def clear(self):
        for key in self.active:
            self.api.UnregisterHotKey(None, key)
        self.active.clear()

    def register(self):
        self.clear()
        for key, (letter, action) in enumerate(self.actions.items(), 0x4100):
            # MOD_CONTROL | MOD_ALT | MOD_NOREPEAT
            if not self.api.RegisterHotKey(None, key, 0x4003, ord(letter)):
                self.clear()
                return letter
            self.active[key] = action

    def nativeEventFilter(self, event_type, message):
        if bytes(event_type) in (b"windows_dispatcher_MSG", b"windows_generic_MSG"):
            msg = wintypes.MSG.from_address(int(message))
            if msg.message == 0x312 and msg.wParam in self.active:
                QTimer.singleShot(0, self.active[msg.wParam])
                return True, 0
        return False, 0


def icon():
    pix = QPixmap(32, 32)
    pix.fill(QColor("#242740"))
    p = QPainter(pix)
    for x, h in enumerate((10, 18, 24, 15, 8)):
        p.fillRect(4 + x * 5, 28 - h, 4, h, QColor("#8fff70"))
        p.fillRect(4 + x * 5, 25 - h, 4, 2, QColor("#ffc155"))
    p.end()
    return QIcon(pix)


def option(menu, label, checked, callback):
    item = menu.addAction(label)
    item.setCheckable(True)
    item.setChecked(checked)
    item.triggered.connect(callback)


class Integration:
    def __init__(self, c):
        self.c = c
        self.hidden = []
        self.tray = None
        self.keys = None
        self.auto = c.settings.value("trayMinimize", True, type=bool)
        app = QApplication.instance()
        if sys.platform != "darwin" or not getattr(sys, "frozen", False):
            app.setWindowIcon(icon())
        self.actions = {
            "J": lambda: c.send("previous"),
            "K": lambda: c.send("pause" if c.current[2] else "play"),
            "L": lambda: c.send("next"),
            "A": self.toggle,
        }
        if QSystemTrayIcon.isSystemTrayAvailable():
            self.tray = QSystemTrayIcon(icon(), app)
            self.menu = QMenu()
            self.menu.addAction("Show / hide Amp97", self.toggle)
            self.menu.addSeparator()
            for label, key in zip(("Previous", "Play / pause", "Next"), "JKL"):
                self.menu.addAction(label, self.actions[key])
            self.menu.addSeparator()
            self.menu.addAction("Turn visualization off", lambda: c.set_mode("Off"))
            if sys.platform == "darwin":
                self.menu.addAction("Resource usage", c.resources)
                self.mac_options(self.menu)
            self.menu.addAction("Quit", c.quit)
            self.tray.setContextMenu(self.menu)
            self.tray.setToolTip("Amp97")
            self.tray.activated.connect(self.activate)
            self.tray.show()
        if sys.platform == "win32" and not c.worker.demo:
            self.keys = Hotkeys(self.actions, ctypes.windll.user32)
            if c.settings.value("hotkeys", False, type=bool):
                self.shortcuts(True)

    def activate(self, reason):
        if (
            sys.platform != "darwin"
            and reason == QSystemTrayIcon.ActivationReason.Trigger
        ):
            self.toggle()

    def toggle(self):
        if self.hidden or self.c.panels[0].isMinimized():
            panels = self.hidden or [self.c.panels[0]]
            self.hidden = []
            for w in panels:
                w.showNormal()
                w.raise_()
            self.c.panels[0].activateWindow()
        elif self.tray:
            self.hide()
        else:
            self.c.panels[0].showMinimized()

    def hide(self):
        if self.hidden or not self.tray:
            return
        self.hidden = [w for w in self.c.panels if w.isVisible()]
        for w in self.hidden:
            w.hide()

    def shortcuts(self, on):
        if self.keys.active:
            QApplication.instance().removeNativeEventFilter(self.keys)
        if on:
            conflict = self.keys.register()
            if conflict:
                on = False
                QMessageBox.warning(
                    None,
                    "Amp97",
                    f"Ctrl+Alt+{conflict} is unavailable. Global shortcuts remain off.",
                )
        else:
            self.keys.clear()
        if on:
            QApplication.instance().installNativeEventFilter(self.keys)
        self.c.settings.setValue("hotkeys", on)

    def set_auto(self, on):
        self.auto = on
        self.c.settings.setValue("trayMinimize", on)

    def set_startup(self, on):
        try:
            startup(on)
        except OSError as exc:
            QMessageBox.warning(None, "Startup unavailable", str(exc))

    def mac_options(self, menu):
        from PySide6.QtGui import QDesktopServices
        from PySide6.QtCore import QUrl

        link = QUrl(
            "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
        )
        menu.addAction("Automation settings…", lambda: QDesktopServices.openUrl(link))
        audio_link = QUrl(
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        )
        menu.addAction(
            "Screen and system audio settings…",
            lambda: QDesktopServices.openUrl(audio_link),
        )
        if not getattr(sys, "frozen", False) or self.c.worker.demo:
            return
        try:
            checked = mac_desktop.login()
        except OSError:
            menu.addAction("Login item unavailable").setEnabled(False)
            return
        item = menu.addAction("Launch at login")
        item.setCheckable(True)
        item.setChecked(checked)

        def change(on):
            try:
                mac_desktop.login(on)
            except OSError as exc:
                item.setChecked(not on)
                QMessageBox.warning(None, "Launch at login", str(exc))

        item.triggered.connect(change)
        if menu is getattr(self, "menu", None):

            def refresh():
                try:
                    item.setChecked(mac_desktop.login())
                except OSError:
                    item.setEnabled(False)

            menu.aboutToShow.connect(refresh)

    def set_safari(self, enabled):
        self.c.worker.safari_enabled = enabled
        self.c.worker.refresh_mac()
        self.c.settings.setValue("safariYouTube", enabled)
        if not enabled:
            import safari

            if self.c.lock == safari.SOURCE:
                self.c.lock = ""
            self.c.rows = [row for row in self.c.rows if row[0] != safari.SOURCE]
            self.c.select()

    def populate(self, menu):
        if sys.platform == "darwin":
            self.mac_options(menu)
            if not self.c.worker.demo:
                option(
                    menu,
                    "YouTube in Safari",
                    self.c.worker.safari_enabled,
                    self.set_safari,
                )
        if self.tray:
            menu.addAction("Hide in tray", self.hide)
            option(menu, "Minimize to tray", self.auto, self.set_auto)
        if self.keys:
            option(
                menu,
                "Global shortcuts (Ctrl+Alt+J/K/L/A)",
                bool(self.keys.active),
                self.shortcuts,
            )
            try:
                option(menu, "Start at Windows sign-in", startup(), self.set_startup)
            except OSError:
                menu.addAction("Startup unavailable").setEnabled(False)
        menu.addSeparator()

    def shutdown(self):
        if self.keys:
            QApplication.instance().removeNativeEventFilter(self.keys)
            self.keys.clear()
        if self.tray:
            self.tray.hide()


def working_set():
    """Current process working set in MiB, queried only on demand."""
    if sys.platform != "win32":
        return mac_desktop.resident() if sys.platform == "darwin" else "Unavailable"

    class Counters(ctypes.Structure):
        _fields_ = [
            ("cb", wintypes.DWORD),
            ("faults", wintypes.DWORD),
            ("peak", ctypes.c_size_t),
            ("resident", ctypes.c_size_t),
            ("other", ctypes.c_size_t * 6),
        ]

    counters = Counters()
    counters.cb = ctypes.sizeof(counters)
    if ctypes.windll.psapi.GetProcessMemoryInfo(
        ctypes.c_void_p(-1), ctypes.byref(counters), counters.cb
    ):
        return f"{counters.resident/1048576:.1f} MiB"
    return "Unavailable"


def resources(controller):
    import os, time

    now = time.monotonic()
    start, cpu = controller.cpu_samples[0]
    elapsed = now - start
    usage = (
        f"{100*(time.process_time()-cpu)/elapsed:.1f}% of one core over {elapsed:.1f}s"
        if elapsed >= 1
        else "Still sampling"
    )
    if sys.platform == "darwin":
        import resource

        children = resource.getrusage(resource.RUSAGE_CHILDREN)
        usage += f"\nCompleted helpers   {children.ru_utime + children.ru_stime:.2f} CPU seconds since launch"
    QMessageBox.information(
        controller.panels[0],
        "Amp97 resource usage",
        f"Process ID   {os.getpid()}\nCPU   {usage}\nWorking set   {working_set()}\n"
        f"Media sessions   {len(controller.rows)}\nOutput capture   {'Active' if controller.capture else 'Inactive'}\n\n"
        "CPU percentage and memory cover the Amp97 process only.",
    )
