"""Water sounds for Paradise Island (T-060, own synthesis, CC0), 16-bit mono WAV, seamless loops:
`surf_loop.wav` (12 s: three waves breaking and drawing back over sand), `waterfall_loop.wav` (3 s).

Run via: ./scripts/build-assets.sh surf_sfx
"""
import os
import sys
import wave

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

import bpy  # noqa: F401 (must load before the shared Blender helpers)
import numpy as np

from _blender_common import out_dir

RATE = 22050
rng = np.random.default_rng(60)


def band(seconds, low, high, tilt):
    """Looping noise between two frequencies, spectrum f^-tilt (built in the frequency domain)."""
    n = int(seconds * RATE)
    f = np.fft.rfftfreq(n, 1.0 / RATE)
    amp = np.where(f > 1.0, np.maximum(f, 1.0) ** -tilt, 0.0)
    amp *= 1.0 / (1.0 + (low / np.maximum(f, 1.0)) ** 4) / (1.0 + (f / high) ** 4)
    out = np.fft.irfft(amp * np.exp(1j * rng.uniform(0, 2 * np.pi, len(f))), n)
    return out / out.std()


def save(name, x, peak):
    data = (np.clip(x / np.abs(x).max() * peak, -1, 1) * 32767).astype("<i2")
    path = os.path.join(out_dir(), name)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    print("generated " + path)


def surf(seconds=12.0):
    t = np.arange(int(seconds * RATE)) / RATE
    out = 0.16 * band(seconds, 60, 500, 0.8)
    for start, power in ((0.6, 1.0), (4.9, 0.7), (8.4, 0.88)):
        u = (t - start) % seconds
        crash = np.clip(u / 0.9, 0, 1) ** 2 * np.exp(-np.clip(u - 0.9, 0, None) / 1.0)
        wash = np.clip((u - 0.7) / 0.9, 0, 1) * np.exp(-np.clip(u - 1.6, 0, None) / 1.5)
        out += power * (crash * band(seconds, 90, 1400, 0.7) + 0.42 * wash * band(seconds, 1200, 7000, 0.3))
    return out


save("surf_loop.wav", surf(), 0.8)
save("waterfall_loop.wav", band(3.0, 180, 4200, 0.45) + 0.5 * band(3.0, 60, 400, 0.6), 0.6)
