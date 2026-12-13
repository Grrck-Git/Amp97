"""In-memory analysis of Windows default output. No input-device fallback."""

from collections import deque
from threading import Event, Thread
from time import monotonic

MODES = ("Simulated", "Live spectrum", "Live oscilloscope", "Off")
EMPTY = ((0,) * 31, (0.0,) * 248)


def analyze(data, channels, rate):
    import numpy as np

    samples = (
        np.frombuffer(data, dtype="<i2").reshape(-1, channels).astype(float) / 32768
    )
    # Use the strongest channel so opposite-phase stereo cannot cancel.
    mono = samples[:, np.argmax((samples**2).mean(axis=0))]
    n = len(mono)
    freq = np.abs(np.fft.rfft(mono * np.hanning(n))) * 4 / n
    edges = np.geomspace(35, min(18000, rate / 2), 32)
    bins = np.clip(np.round(edges * n / rate).astype(int), 1, n // 2)
    peaks = [freq[a : max(a + 1, b)].max() for a, b in zip(bins, bins[1:])]
    bars = np.clip(np.round((20 * np.log10(np.maximum(peaks, 1e-6)) + 64) / 4), 0, 15)
    # Trigger the trace near a rising zero crossing.
    crossings = np.flatnonzero((mono[:511] <= 0) & (mono[1:512] > 0))
    start = int(crossings[0]) if crossings.size else 0
    trace = mono[start : start + 496 : 2]
    trace = trace / max(0.15, np.max(np.abs(trace)))
    return tuple(map(int, bars)), tuple(map(float, trace))


class Capture(Thread):
    def __init__(self):
        super().__init__(daemon=True)
        self.stop = Event()
        self.latest = EMPTY
        self.error = None

    def run(self):
        try:
            import pyaudiowpatch as pa

            with pa.PyAudio() as audio:
                device = audio.get_default_wasapi_loopback()
                if not device or not device.get("isLoopbackDevice"):
                    raise RuntimeError("No WASAPI output loopback")
                rate = int(device["defaultSampleRate"])
                channels = int(device["maxInputChannels"])
                queue = deque(maxlen=1)

                def callback(data, frames, timing, status):
                    queue.append(data)
                    return None, pa.paContinue

                with audio.open(
                    format=pa.paInt16,
                    channels=channels,
                    rate=rate,
                    input=True,
                    input_device_index=device["index"],
                    frames_per_buffer=2048,
                    stream_callback=callback,
                ) as stream:
                    last = monotonic()
                    while not self.stop.wait(0.02):
                        if not stream.is_active():
                            raise RuntimeError("Output stream stopped")
                        if queue:
                            self.latest = analyze(queue.pop(), channels, rate)
                            last = monotonic()
                        elif monotonic() - last > 0.2:
                            self.latest = EMPTY
        except Exception as exc:
            self.error = str(exc) or type(exc).__name__
        finally:
            self.latest = EMPTY


def draw(c, box, x, y, width, height):
    colors = c.images.get("viscolor.txt", [])

    def color(i, default):
        return colors[i] if i < len(colors) else default

    if c.mode == "Off":
        return
    if c.mode == "Live oscilloscope":
        prev = None
        for i in range(width):
            sample = c.trace[i * 247 // (width - 1)]
            row = round((1 - sample) * (height - 1) / 2)
            if prev is None:
                prev = row
            box(
                x + i,
                y + min(prev, row),
                1,
                abs(prev - row) + 1,
                color(18 + round(abs(sample) * 4), "#8fff70"),
            )
            prev = row
        return
    count = 19 if width == 76 else 31
    step = width // count
    for i in range(count):
        level = c.level(round(i * 30 / (count - 1)))
        for j in range(level):
            box(
                x + i * step,
                y + height - 1 - j * (height // 16),
                step - 1,
                max(1, height // 16 - 1),
                color(
                    17 - j, "#8fff70" if j < 9 else "#ffc155" if j < 12 else "#ff6547"
                ),
            )
