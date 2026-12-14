"""Worker-side bridge to the optional ScreenCaptureKit meter."""

import ctypes as ct
from pathlib import Path
import platform
import sys
from time import monotonic

from visual import EMPTY, analyze

LIB = (
    Path(__file__).parent
    / ("." if getattr(sys, "frozen", False) else "build")
    / "AmpAudio.dylib"
)


def available():
    return LIB.is_file() and int(platform.mac_ver()[0].split(".")[0] or 0) >= 13


def library():
    lib = ct.CDLL(str(LIB))
    lib.amp_start.argtypes = []
    lib.amp_start.restype = ct.c_void_p
    lib.amp_read.argtypes = [ct.c_void_p, ct.POINTER(ct.c_int16)]
    lib.amp_read.restype = ct.c_int
    lib.amp_stop.argtypes = [ct.c_void_p]
    lib.amp_stop.restype = None
    return lib


def capture(worker):
    lib = library()
    samples = (ct.c_int16 * 2048)()
    last = started = monotonic()
    handle = lib.amp_start()
    if not handle:
        raise RuntimeError("Audio unavailable")
    try:
        while not worker.stop.wait(0.05):
            status = lib.amp_read(handle, samples)
            if status == -1:
                raise RuntimeError("Check Screen Recording access")
            if status == -3:
                raise RuntimeError("Unsupported audio format")
            if status < 0 or (status == 0 and monotonic() - started > 45):
                raise RuntimeError("System audio unavailable")
            if status == 2:
                worker.latest = analyze(samples, 1, 48000)
                last = monotonic()
            elif monotonic() - last > 0.2:
                worker.latest = EMPTY
    finally:
        lib.amp_stop(handle)
