"""Sounds of the railway, synthesised with numpy. Run: python tools/audio/rail_sounds.py"""
import os
import wave

import numpy as np

R = 32000
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio")
rng = np.random.default_rng(11)


def save(name, x, peak=0.9):
    x = np.asarray(x, float)
    x = x / max(1e-6, np.abs(x).max()) * peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(R)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def t(s):
    return np.arange(int(R * s)) / R


def band(n, lo, hi, tilt=0.0):
    f = np.fft.rfftfreq(n, 1 / R)
    a = 1 / (1 + (f / hi) ** 6) * (f / lo) ** 2 / (1 + (f / lo) ** 2) * np.maximum(f, 20) ** -tilt
    x = np.fft.irfft(a * np.exp(2j * np.pi * rng.random(len(f))), n)
    return x / np.abs(x).max()


def hit(x, at, tones, d, noise, nd):
    """A blow on steel: tones that ring and a short noise."""
    y = np.clip(x - at, 0, None)
    on = x >= at
    return on * (sum(a * np.sin(2 * np.pi * f * y) * np.exp(-y / (d * k)) for f, a, k in tones) + band(len(x), 200, 2600, 0.3) * noise * np.exp(-y / nd))


# two-tone horn of a diesel, with the echo of the forest
x = t(3.4)
e = np.clip(x / 0.12, 0, 1) * np.clip((1.75 - x) / 0.16, 0, 1)
s = np.zeros(len(x))
for f, a in ((368, 1.0), (466, 0.7)):
    ph = 2 * np.pi * np.cumsum(f * (1 - 0.03 * np.exp(-x / 0.05)) * (1 + 0.0015 * np.sin(2 * np.pi * 5.3 * x))) / R
    s += a * sum(np.sin(h * ph + h) / h ** 0.8 for h in range(1, 9))
s = np.tanh(s * 0.5) * e + band(len(x), 900, 5000) * e * 0.06
far = np.convolve(s, np.ones(24) / 24, "same")
for d, g in ((0.31, 0.2), (0.62, 0.13), (1.05, 0.08), (1.5, 0.04)):
    i = int(d * R)
    s[i:] += far[:-i] * g
save("horn", s, 0.75)

# a pair of wheels runs over a joint: two dull beats
x = t(0.42)
low = ((92, 1.0, 1.6), (171, 0.7, 1.0), (430, 0.25, 0.5), (1180, 0.1, 0.35))
save("joint", hit(x, 0.0, low, 0.04, 0.7, 0.02) + hit(x, 0.13, low, 0.036, 0.6, 0.02) * 0.85, 0.6)

# couplers run up on each other
x = t(0.9)
iron = ((118, 1.0, 1.0), (267, 0.8, 0.8), (611, 0.5, 0.9), (1430, 0.28, 0.6), (2290, 0.14, 0.4))
save("coupler", hit(x, 0.0, iron, 0.12, 1.0, 0.018) + hit(x, 0.045, iron, 0.08, 0.5, 0.012) * 0.5, 0.8)

# air out of the brake valve
x = t(1.5)
save("brake_air", band(len(x), 1400, 9000) * np.clip(x / 0.03, 0, 1) * (np.exp(-x / 0.35) + 0.15 * np.exp(-x / 0.9)), 0.5)

# loops: whole numbers of cycles, so the end meets the start
x = t(1.0)
fire = 40
ph = fire * x
s = sum(a * np.sin(2 * np.pi * ph * h + p) for h, a, p in ((0.5, 0.8, 0), (1, 1.0, 0.4), (1.5, 0.3, 1.0), (2, 0.5, 1.3), (3, 0.25, 2.0)))
s += (np.exp(-((ph % 1.0) / 0.25)) - 0.24) * band(len(x), 60, 900, 0.5) * 3.0
save("diesel", np.tanh((s * (1 + 0.12 * np.sin(2 * np.pi * 5 * x)) + band(len(x), 1500, 5000) * 0.18) * 0.7), 0.8)
