"""Sprites for particles: assets/textures/smoke.png (lit puff) and flame.png (hot core).

    python tools/textures/make_smoke.py
"""
import os

import numpy as np
from PIL import Image

N = 256
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures")
R = np.random.default_rng(4)
Y, X = np.mgrid[0:N, 0:N] / N - 0.5


def noise(power):
    f = np.fft.fftfreq(N)
    k = np.hypot(*np.meshgrid(f, f)) + 1 / N
    v = np.real(np.fft.ifft2(np.fft.fft2(R.standard_normal((N, N))) / k ** power))
    return (v - v.min()) / (v.max() - v.min())


def puffs(count, lo, hi, spread):
    """Height field of overlapping balls, gives the cauliflower look."""
    h = np.zeros((N, N))
    for _ in range(count):
        a, d, r = R.uniform(0, 6.283), abs(R.normal(0, spread)), R.uniform(lo, hi)
        q = 1 - ((X - np.cos(a) * d) ** 2 + (Y - np.sin(a) * d) ** 2) / r ** 2
        h = np.maximum(h, np.sqrt(np.clip(q, 0, 1)) * r * (1 - d))
    return h


def save(name, rgb, a):
    img = np.concatenate([np.clip(rgb, 0, 1), np.clip(a, 0, 1)[..., None]], -1)
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name))


h = puffs(70, 0.07, 0.17, 0.13) + noise(1.6) * 0.06
gy, gx = np.gradient(h * N)
nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
light = 0.62 + 0.3 * (gx * 0.3 + gy * 0.75) * nz + 0.18 * nz   # the sun stands upper left
edge = np.clip((0.46 - np.hypot(X, Y)) / 0.2, 0, 1)
alpha = np.clip(h / 0.16, 0, 1) ** 1.5 * edge ** 1.2 * (0.55 + 0.6 * noise(1.8))
save("smoke.png", np.repeat(np.clip(light, 0.35, 1.0)[..., None], 3, -1), alpha)
f = np.clip(puffs(50, 0.05, 0.16, 0.12) / 0.15, 0, 1) ** 1.6 * edge * (0.4 + 0.9 * noise(1.4))
save("flame.png", np.stack([np.ones_like(f), 0.55 + 0.45 * f, 0.25 + 0.75 * f ** 2], -1), f)
