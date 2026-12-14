"""Sounds of the proving ground, synthesised with numpy. Run: python tools/audio/field_sounds.py"""
import os
import wave

import numpy as np

R = 32000
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
rng = np.random.default_rng(7)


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
    """Noise between two frequencies. Built in the frequency domain, so it also loops without a click."""
    f = np.fft.rfftfreq(n, 1 / R)
    a = 1 / (1 + (f / hi) ** 6) * (f / lo) ** 2 / (1 + (f / lo) ** 2)
    a *= np.maximum(f, 20) ** -tilt
    x = np.fft.irfft(a * np.exp(2j * np.pi * rng.random(len(f))), n)
    return x / np.abs(x).max()


def env(x, attack, *decays):
    """Sum of exponential decays: (weight, seconds)."""
    e = sum(w * np.exp(-x / d) for w, d in decays)
    return e * np.clip(x / attack, 0, 1)


def sweep(x, f0, f1, d):
    f = f1 + (f0 - f1) * np.exp(-x / d)
    return np.sin(2 * np.pi * np.cumsum(f) / R)


def echo(x, taps, size):
    out = np.zeros(len(x) + int(size * R))
    out[:len(x)] += x
    for d, g in taps:
        i = int(d * R)
        k = np.convolve(x, np.ones(6) / 6, "same")
        out[i:i + len(x)] += k[:len(out) - i] * g
    return out


def shot(n, crack, body, boom, length, tail):
    x = t(length)
    s = band(len(x), 1800, 9000) * env(x, 0.0004, (1.0, crack)) * 1.2
    s += band(len(x), 300, 2600, 0.3) * env(x, 0.001, (1.0, body), (0.12, body * 5)) * 1.3
    s += sweep(x, boom * 2.4, boom, 0.02) * env(x, 0.001, (1.0, body * 1.4)) * 1.1
    s += band(len(x), 120, 900, 0.5) * env(x, 0.02, (0.25, tail)) * 0.8
    save(n, np.tanh(echo(s, [(0.09, 0.12), (0.17, 0.08), (0.31, 0.05)], 0.4) * 1.7))


shot("rifle", 0.007, 0.03, 95, 0.55, 0.16)
shot("autocannon", 0.011, 0.055, 62, 0.8, 0.25)

for n, boom, length in (("tank_gun", 44, 2.2), ("howitzer_gun", 33, 2.8)):
    x = t(length)
    s = band(len(x), 900, 7000) * env(x, 0.0005, (1.0, 0.02)) * 1.0
    s += band(len(x), 60, 1400, 0.4) * env(x, 0.002, (1.0, 0.11), (0.3, 0.5)) * 1.6
    s += sweep(x, boom * 3, boom, 0.05) * env(x, 0.002, (1.0, 0.28)) * 1.8
    s += band(len(x), 40, 500, 0.7) * env(x, 0.05, (0.5, 0.7)) * 1.0
    save(n, np.tanh(echo(s, [(0.16, 0.2), (0.34, 0.14), (0.6, 0.08)], 0.7) * 2.0))

x = t(3.0)
s = band(len(x), 500, 5000) * env(x, 0.001, (1.0, 0.03))
s += band(len(x), 50, 900, 0.5) * env(x, 0.004, (1.0, 0.22), (0.4, 0.8)) * 1.8
s += sweep(x, 110, 28, 0.09) * env(x, 0.003, (1.0, 0.35)) * 1.7
s += band(len(x), 1500, 8000) * env(x, 0.25, (0.12, 0.5)) * (rng.random(len(x)) > 0.985) * 2  # falling dirt
save("explosion", np.tanh(echo(s, [(0.2, 0.2), (0.45, 0.12)], 0.6) * 2.0))

x = t(1.1)
s = band(len(x), 300, 4500) * env(x, 0.001, (1.0, 0.04), (0.2, 0.2)) + sweep(x, 150, 55, 0.03) * env(x, 0.001, (1.0, 0.1)) * 1.3
save("blast_small", np.tanh(echo(s, [(0.12, 0.16)], 0.3) * 1.8))


def click(x, at, fs, d, g=1.0):
    y = np.clip(x - at, 0, None)
    on = x >= at
    out = np.zeros(len(x))
    for f, a in fs:
        out += np.sin(2 * np.pi * f * y) * a * np.exp(-y / d)
    return (out + band(len(x), 1500, 8000) * np.exp(-y / (d * 0.5)) * 1.2) * on * g


x = t(0.3)
save("mag_out", click(x, 0.0, ((1900, 0.5), (3100, 0.3)), 0.006) + click(x, 0.06, ((700, 0.6), (1300, 0.3)), 0.018, 0.8) + band(len(x), 800, 3500) * env(x, 0.05, (0.15, 0.06)), 0.6)
save("mag_in", click(x, 0.0, ((600, 0.6), (1500, 0.4)), 0.012) + click(x, 0.07, ((1100, 0.7), (2600, 0.5)), 0.014, 1.3), 0.7)
save("bolt", click(x, 0.0, ((1300, 0.5), (2900, 0.4)), 0.009, 0.8) + band(len(x), 1200, 5000) * env(x, 0.03, (0.2, 0.05)) + click(x, 0.12, ((950, 0.8), (2100, 0.6)), 0.016, 1.4), 0.75)
save("dry", click(x, 0.0, ((2400, 0.5), (4100, 0.3)), 0.005), 0.5)
save("pin", click(x, 0.0, ((3600, 0.6), (5200, 0.4)), 0.02) + click(x, 0.09, ((1800, 0.5), (2700, 0.4)), 0.015, 0.7), 0.5)
x = t(0.35)
save("throw", band(len(x), 400, 2600) * np.exp(-((x - 0.12) / 0.05) ** 2), 0.5)
for i in range(3):
    x = t(0.22)
    s = band(len(x), 120, 900 + i * 150, 0.2) * env(x, 0.004, (1.0, 0.022)) + band(len(x), 1200, 5000) * env(x, 0.012, (0.35, 0.03)) * (0.6 + 0.4 * np.sin(2 * np.pi * 45 * x + i))
    save("step%d" % (i + 1), s, 0.55)
x = t(0.9)
s = sum(a * np.sin(2 * np.pi * f * x) * np.exp(-x / d) for f, a, d in ((870, 1, 0.22), (2140, 0.8, 0.14), (3390, 0.6, 0.09), (5210, 0.4, 0.05), (1290, 0.5, 0.3)))
save("hit_metal", s + band(len(x), 2000, 9000) * env(x, 0.0004, (1.2, 0.006)), 0.7)
x = t(0.3)
save("hit_dirt", band(len(x), 150, 1600, 0.2) * env(x, 0.001, (1.0, 0.03)) + band(len(x), 2000, 7000) * env(x, 0.01, (0.2, 0.05)), 0.6)
x = t(0.35)
save("casing", sum(g * click(x, at, ((4700, 0.6), (7200, 0.5), (3300, 0.3)), 0.022) for at, g in ((0, 1), (0.1, 0.5), (0.16, 0.3))), 0.4)
x = t(1.6)
cr = np.zeros(len(x))
for k in range(26):
    cr += click(x, 0.03 + (k / 26) ** 1.6 * 0.9 + rng.random() * 0.03, ((240 + rng.random() * 500, 0.8),), 0.012, 0.4 + rng.random())
save("tree_fall", cr + band(len(x), 300, 4000) * env(np.clip(x - 0.9, 0, None), 0.08, (0.9, 0.25)) * 1.4, 0.8)

# -- loops: whole numbers of cycles, so the end meets the start ----------------
L = 1.0
x = t(L)


def engine(name, fire, rough, harmonics, hiss):
    """fire: ignitions per second at the recorded speed."""
    ph = fire * x
    s = sum(a * np.sin(2 * np.pi * ph * h + p) for h, a, p in harmonics)
    pulse = np.exp(-((ph % 1.0) / 0.22)) - 0.22
    var = 1 + rough * np.sin(2 * np.pi * x * round(fire / 8)) + rough * 0.6 * np.sin(2 * np.pi * x * round(fire / 4) + 1)
    s = (s + pulse * band(len(x), 90, 1500, 0.4) * 3.2) * var
    s += band(len(x), 800, 5000, 0.2) * hiss * (0.6 + 0.4 * pulse)
    save(name, np.tanh(s * 0.8), 0.8)


engine("engine_heavy", 64, 0.22, ((0.5, 0.7, 0), (1, 1.0, 0.4), (2, 0.5, 1.2), (3, 0.3, 2.0), (1.5, 0.35, 0.8)), 0.25)
engine("engine_light", 72, 0.12, ((0.5, 0.45, 0), (1, 0.9, 0.4), (2, 0.55, 1.7), (4, 0.25, 0.3)), 0.35)
s = np.zeros(len(x))
for k in range(16):  # links over the sprocket
    y = (x - k / 16) % 1.0
    s += (np.sin(2 * np.pi * 310 * y) * 0.5 + np.sin(2 * np.pi * 1270 * y) * 0.35 + np.sin(2 * np.pi * 2210 * y) * 0.2) * np.exp(-y / 0.012) * (0.8 + 0.4 * rng.random())
save("tracks", s + band(len(x), 300, 2400, 0.2) * 0.7, 0.7)
save("turret", sum(a * np.sin(2 * np.pi * f * x) for f, a in ((210, 0.6), (420, 0.5), (630, 0.25), (1050, 0.2))) * (1 + 0.15 * np.sin(2 * np.pi * 14 * x)) + band(len(x), 900, 3000) * 0.4, 0.5)
save("tyres", band(len(x), 80, 900, 0.5), 0.6)
