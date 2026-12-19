"""Generates every surface texture of the game with numpy. All of them tile.

    python tools/textures/make_textures.py            everything
    python tools/textures/make_textures.py --preview  also writes a contact sheet

surf_*   building and vehicle surfaces. Colour is a multiplier (0.5 grey = unchanged), so one
         texture serves every paint colour. Alpha = roughness.
land_*   ground. Real colours. Alpha = roughness.
*_n      DXT5nm style: A = normal x, G = normal y, R = cavity, B = height.
Layers are stacked top to bottom; the order matches LAYERS in tools/blender/kit.py and the shaders.
"""
import os
import sys

import numpy as np
from PIL import Image

N = int(os.environ.get("TEX_N", "1024"))   # scan_surfaces.py draws at 2048
K = N / 1024   # pixel sizes below are written for 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures")
fy = np.fft.fftfreq(N)[:, None] * N
fx = np.fft.rfftfreq(N)[None, :] * N
Y, X = np.mgrid[0:N, 0:N] / N          # 0..1, Y grows downwards like image rows


# ------------------------------------------------------------------- tools --
def norm(a):
    return (a - a.mean()) / (a.std() + 1e-9)


def noise(seed, lo=1, hi=512, beta=1.6, ax=1.0, ay=1.0):
    """Tileable power law noise, zero mean, unit deviation. ax > ay stretches it vertically."""
    r = np.random.default_rng(seed)
    f = np.sqrt((fx * 1.0 / ax) ** 2 + (fy * 1.0 / ay) ** 2)
    amp = np.where((f >= lo) & (f <= hi), 1.0 / np.maximum(f, 0.5) ** beta, 0.0)
    sp = amp * np.exp(2j * np.pi * r.random(amp.shape)) * np.sqrt(-np.log(r.random(amp.shape) + 1e-12))
    return norm(np.fft.irfft2(sp, s=(N, N)))


def blur(a, px, py=None):
    py = (px if py is None else py) * K
    px = px * K
    g = np.exp(-2 * (np.pi ** 2) * ((fx / N * px) ** 2 + (fy / N * py) ** 2))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=(N, N))


def st(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def cells(seed, k, jitter=0.9, ky=None):
    """Tileable Worley noise: distance to the nearest and second nearest point and a random id."""
    ky = k if ky is None else ky
    r = np.random.default_rng(seed)
    px = (r.random((ky, k)) - 0.5) * jitter + 0.5
    py = (r.random((ky, k)) - 0.5) * jitter + 0.5
    ids = r.random((ky, k))
    gx, gy = X * k, Y * ky
    cx, cy = np.floor(gx).astype(int), np.floor(gy).astype(int)
    d1 = np.full((N, N), 9.0)
    d2 = np.full((N, N), 9.0)
    idm = np.zeros((N, N))
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            ix, iy = cx + ox, cy + oy
            dx = ix + px[iy % ky, ix % k] - gx
            dy = iy + py[iy % ky, ix % k] - gy
            d = np.sqrt(dx * dx + dy * dy)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            idm = np.where(near, ids[iy % ky, ix % k], idm)
            d1 = np.minimum(d1, d)
    return d1, d2, idm


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]) ** 2.2


def lay(c, col, k):
    """Blends colour col (linear rgb) over c with mask k."""
    return c * (1 - k[..., None]) + np.asarray(col) * k[..., None]


def grey(v):
    return np.repeat(np.asarray(v)[..., None], 3, axis=2)


class Tex:
    """c: linear colour, h: height in metres, r: roughness, size: metres covered by the tile."""

    def __init__(self, size, c, h, r, cav=6):
        self.size, self.c, self.h, self.r = size, c, h, np.broadcast_to(r, (N, N))
        self.cav = cav

    def images(self, multiplier):
        px = self.size / N
        gx = (np.roll(self.h, -1, 1) - np.roll(self.h, 1, 1)) / (2 * px)
        gy = (np.roll(self.h, -1, 0) - np.roll(self.h, 1, 0)) / (2 * px)
        l = np.sqrt(gx * gx + gy * gy + 1)
        cav = np.clip(0.5 + norm(self.h - blur(self.h, self.cav)) * 0.16, 0, 1)
        hh = np.clip(0.5 + norm(self.h) * 0.2, 0, 1)
        n = np.stack([cav, gy / l * 0.5 + 0.5, hh, -gx / l * 0.5 + 0.5], 2)
        c = np.clip(self.c * (0.5 if multiplier else 1.0), 0, 1) ** (1 / 2.2)
        a = np.concatenate([c, np.clip(self.r, 0.02, 1)[..., None]], 2)
        return [Image.fromarray((np.clip(i, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA") for i in (a, n)]


def streaks(seed, strength=1.0):
    """Rain streaks: noise stretched along Y."""
    a = noise(seed, 3, 300, 0.9, ax=14, ay=1)
    b = noise(seed + 1, 1, 12, 1.2)
    return st(a + b * 0.6, 0.2, 2.6) * strength


def scratches(seed, n, length=60, wide=1):
    r = np.random.default_rng(seed)
    im = np.zeros((N, N))
    for _ in range(n):
        x, y, a, l = r.random() * N, r.random() * N, r.random() * np.pi, (r.random() * length + 6) * K
        t = np.arange(int(l))
        ix = (x + np.cos(a) * t).astype(int) % N
        iy = (y + np.sin(a) * t).astype(int) % N
        for w in range(max(1, round(wide * K))):
            im[iy, (ix + w) % N] = r.random()
    return im


# ---------------------------------------------------------------- surfaces --
def plain():
    """Painted smooth surface: orange peel, dust, small chips."""
    d = noise(1, 2, 60, 1.5)
    f = noise(2, 60, 512, 0.6)
    chip = st(noise(3, 12, 300, 1.0), 2.5, 2.9)
    c = grey(1 + 0.05 * d + 0.012 * f)
    c = lay(c, [0.62, 0.5, 0.4], chip * 0.7)
    c = lay(c, [0.66, 0.6, 0.52], streaks(4) * 0.35)
    return Tex(2, c, 0.00012 * f - 0.001 * chip, 0.52 + 0.06 * d + 0.25 * chip)


def sheet():
    """Trapezoidal sheet cladding, 8 ribs on 2 m, lap joints and screws."""
    p = (X * 8) % 1
    rib = st(p, 0.10, 0.22) * (1 - st(p, 0.48, 0.60))
    h = rib * 0.035
    mini = st(np.abs(p - 0.8), 0.02, 0.05)
    h += (1 - mini) * 0.004
    lap = (Y < 0.006) * 1.0
    h += st(Y, 0.0, 0.012) * 0.004
    scr = np.zeros((N, N))
    for row in (0.03, 0.53):
        for k in range(8):
            cx, cy = (k + 0.8) / 8, row
            scr = np.maximum(scr, 1 - st(np.hypot(X - cx, Y - cy), 0.004, 0.007))
    h += scr * 0.006
    d = noise(11, 2, 80, 1.5)
    stain = streaks(12)
    c = grey(1.04 + 0.05 * d - 0.16 * (1 - rib) * (blur(1 - rib, 6)))
    c = lay(c, [0.6, 0.53, 0.45], stain * 0.45)
    rust = blur(np.roll(scr, round(14 * K), 0), 3, 16) * 2.2 * st(noise(13, 2, 40, 1), 0.1, 1.2)
    c = lay(c, [0.52, 0.27, 0.13], np.clip(rust, 0, 0.75))
    c *= (1 - 0.35 * lap)[..., None]
    return Tex(2, c, h, 0.46 + 0.06 * d + 0.25 * stain, 14)


def brick():
    nx, ny = 8, 26
    row = np.floor(Y * ny)
    gx = X * nx + (row % 2) * 0.5
    r = np.random.default_rng(21)
    ids = r.random((ny, nx))
    v = ids[row.astype(int) % ny, np.floor(gx).astype(int) % nx]
    wob = noise(22, 4, 90, 1.0) * 0.012
    ex = np.minimum(gx % 1, 1 - gx % 1) * 0.25 + wob * 0.12
    ey = np.minimum((Y * ny) % 1, 1 - (Y * ny) % 1) * (2 / 26) + wob * 0.12
    e = np.minimum(ex, ey)
    m = st(e, 0.0045, 0.0085)
    grain = noise(23, 30, 512, 0.7)
    blot = noise(24, 3, 40, 1.3)
    b = np.stack([0.80 + 0.5 * v, 0.80 + 0.36 * v, 0.80 + 0.30 * v], 2) * (1 + 0.09 * grain + 0.08 * blot)[..., None]
    burnt = (v > 0.9)[..., None]
    b = np.where(burnt, b * np.array([0.6, 0.62, 0.66]), b)
    soot = st(noise(26, 1, 18, 1.5), 0.2, 2.0)
    b = b * (1 - 0.3 * soot)[..., None]
    mort = np.array([0.95, 1.18, 1.3]) * (1 + 0.08 * grain)[..., None]
    c = mort * (1 - m[..., None]) + b * m[..., None]
    c = lay(c, [0.55, 0.55, 0.55], streaks(25) * 0.4)
    h = m * 0.007 + grain * 0.0006 * m + (v - 0.5) * 0.002 * m
    return Tex(2, c, h, 0.9 - 0.05 * v, 8)


def concrete():
    """Cast wall: 4 m tile, formwork panels 2 x 1 m, tie holes, water marks, pores."""
    jx = np.minimum((X * 2) % 1, 1 - (X * 2) % 1) * 2
    jy = np.minimum((Y * 4) % 1, 1 - (Y * 4) % 1) * 1
    j = 1 - st(np.minimum(jx, jy), 0.004, 0.014)
    hole = np.zeros((N, N))
    for a in (0.12, 0.38, 0.62, 0.88):
        for b in range(4):
            hole = np.maximum(hole, 1 - st(np.hypot(X - a, Y - (b + 0.5) / 4), 0.0045, 0.0062))
    pid = (np.floor(X * 2) * 3 + np.floor(Y * 4) * 7) % 5 / 5
    cloud = noise(31, 1, 30, 1.5)
    f = noise(32, 40, 512, 0.6)
    pore = st(noise(33, 60, 400, 0.4), 2.3, 2.8)
    s = streaks(34)
    c = grey(1.0 + 0.10 * cloud + 0.04 * f + 0.07 * (pid - 0.5))
    c = lay(c, [0.55, 0.53, 0.5], np.clip(s * 0.5 + j * 0.45 + pore * 0.5, 0, 1))
    c = lay(c, [0.32, 0.3, 0.28], hole * 0.8)
    c = lay(c, [1.3, 1.28, 1.22], st(noise(35, 2, 60, 1.2, ax=5), 1.5, 2.6) * 0.35)
    h = -0.006 * j - 0.012 * hole - 0.0025 * pore + 0.0005 * f + 0.001 * cloud
    return Tex(4, c, h, 0.86 - 0.04 * cloud, 8)


def seam():
    """Standing seam roof: 8 seams on 4 m, slope runs along Y."""
    p = (X * 8) % 1
    d = np.abs(p - 0.5) * 0.5
    ridge = 1 - st(d, 0.012, 0.022)
    tray = np.random.default_rng(41).random(8)[np.floor(X * 8 + 0.5).astype(int) % 8]
    oil = noise(42, 1, 10, 1.4, ax=0.6)
    s = streaks(43)
    cross = 1 - st(np.abs((Y * 2 + np.floor(X * 8 + 0.5) * 0.37) % 1 - 0.5) * 2, 0.002, 0.006)
    c = grey(1.0 + 0.07 * (tray - 0.5) + 0.05 * oil + 0.12 * ridge)
    c = lay(c, [0.58, 0.53, 0.47], s * 0.5 + cross * 0.4)
    c = lay(c, [0.82, 0.46, 0.27], st(noise(44, 3, 160, 1.1, ax=3) + ridge * 0.6 + cross, 1.1, 2.5) * 0.75)
    c = lay(c, [0.6, 0.36, 0.24], st(noise(45, 2, 60, 1.3, ax=2), 1.2, 2.4) * 0.45)
    shade = blur(ridge, 8, 1)
    c *= (1 - 0.18 * shade * (1 - ridge))[..., None]
    h = ridge * 0.04 - cross * 0.003
    return Tex(4, c, h, 0.62 + 0.04 * oil + 0.2 * s, 14)


def metal():
    """Bare and galvanised steel: spangle, fine brushing, scratches."""
    _, _, idm = cells(51, 40)
    br = noise(52, 20, 512, 0.5, ax=1, ay=18)
    d = noise(53, 2, 50, 1.4)
    sc = blur(scratches(54, 500, 90), 0.7) * 3
    c = grey(1.0 + 0.06 * (idm - 0.5) + 0.03 * br + 0.035 * d + 0.25 * np.clip(sc, 0, 1))
    r = st(noise(55, 4, 200, 1.2), 1.3, 2.6)
    c = lay(c, [0.62, 0.36, 0.2], r * 0.7)
    return Tex(2, c, 0.0003 * br - 0.0006 * np.clip(sc, 0, 1), 0.42 + 0.05 * (idm - 0.5) + 0.04 * d + 0.35 * r)


def bitumen():
    """Flat roof: felt strips with ballast, puddle marks and patches."""
    jy = np.minimum((Y * 4) % 1, 1 - (Y * 4) % 1)
    j = 1 - st(jy, 0.006, 0.02)
    g = noise(61, 100, 512, 0.2)
    cloud = noise(62, 1, 16, 1.5)
    pud = st(noise(63, 1, 9, 1.8), 0.5, 1.1)
    rim = np.clip(pud * (1 - pud) * 4, 0, 1)
    patch = np.zeros((N, N))
    for x0, y0, w, hh in ((0.12, 0.3, 0.2, 0.12), (0.6, 0.66, 0.14, 0.2), (0.75, 0.1, 0.12, 0.09)):
        patch = np.maximum(patch, st(w / 2 - np.abs(X - x0 - w / 2), 0, 0.004) * st(hh / 2 - np.abs(Y - y0 - hh / 2), 0, 0.004))
    c = grey(1.0 + 0.16 * g + 0.10 * cloud)
    c = lay(c, [0.62, 0.62, 0.63], pud * 0.45 + patch * 0.6)
    c = lay(c, [1.35, 1.3, 1.2], rim * 0.25)
    c = lay(c, [0.5, 0.5, 0.5], j * 0.6)
    return Tex(4, c, 0.003 * g * (1 - patch) + 0.006 * j + 0.004 * patch, 0.93 - 0.25 * pud - 0.1 * patch, 8)


def wood():
    n = 10
    k = np.floor(X * n)
    r = np.random.default_rng(71)
    tone, off = r.random(n), r.random(n)
    ki = k.astype(int) % n
    p = (X * n) % 1
    gap = 1 - st(np.minimum(p, 1 - p), 0.02, 0.05)
    wav = noise(72, 1, 20, 1.6, ax=6)
    ring = np.sin((p * 5 + off[ki] * 9 + wav * 0.9) * 2 * np.pi * 1.6)
    fine = noise(73, 20, 512, 0.6, ax=24)
    end = 1 - st(np.abs((Y + off[ki]) % 1 - 0.5), 0.0012, 0.004)
    c = grey(0.82 + 0.34 * tone[ki] + 0.09 * ring + 0.09 * fine)
    c = lay(c, [0.75, 0.78, 0.8], st(noise(74, 2, 40, 1.3), 0.4, 2.2) * 0.4)
    c = lay(c, [0.18, 0.17, 0.16], np.clip(gap + end, 0, 1) * 0.9)
    return Tex(2, c, -0.008 * np.clip(gap + end, 0, 1) + 0.0007 * fine + 0.0006 * ring, 0.84, 8)


def army():
    """Cast and rolled armour: rough paint, weld grain, worn edges, dust."""
    g = noise(81, 60, 512, 0.5)
    b = noise(82, 6, 80, 1.0)
    d = noise(83, 1, 14, 1.6)
    chip = st(noise(84, 20, 320, 0.9), 2.4, 2.75)
    sc = blur(scratches(85, 260, 70), 0.6) * 3
    c = grey(1.0 + 0.05 * g + 0.06 * d)
    c = lay(c, [1.45, 1.28, 1.0], st(d + 0.5 * b, 0.3, 2.4) * 0.35)
    c = lay(c, [0.42, 0.38, 0.34], chip * 0.8)
    c = lay(c, [0.55, 0.5, 0.42], streaks(86) * 0.4)
    c += 0.25 * np.clip(sc, 0, 1)[..., None]
    return Tex(2, c, 0.0012 * g + 0.0008 * b - 0.001 * chip, 0.74 + 0.05 * g - 0.22 * chip)


def track():
    """Tank track, links across X, running along Y: 12 links on 2 m."""
    p = (Y * 12) % 1
    pad = st(p, 0.06, 0.16) * (1 - st(p, 0.62, 0.72))
    bar = 1 - st(np.abs(p - 0.86), 0.05, 0.09)
    gap = (np.abs(((X * 4) % 1) - 0.5) < 0.05) * 1.0
    g = noise(91, 30, 512, 0.7)
    m = noise(92, 4, 100, 1.2)
    h = pad * 0.05 * (1 - gap) + bar * 0.03 + g * 0.001
    c = grey(0.8 + 0.5 * pad * (1 - gap) + 0.7 * bar + 0.1 * g)
    c = lay(c, [2.0, 1.55, 1.1], (1 - pad) * (1 - bar) * st(m, -0.6, 1.2) * 0.8)
    return Tex(2, c, h, 0.8 - 0.3 * bar, 12)


def rust():
    a = noise(101, 2, 200, 1.1)
    b = noise(102, 10, 512, 0.8)
    f = noise(103, 80, 512, 0.3)
    c = np.stack([1.0 + 0.22 * a + 0.1 * f, 0.95 + 0.30 * a + 0.1 * f, 0.9 + 0.36 * a + 0.1 * f], 2)
    c = lay(c, [0.5, 0.42, 0.4], st(b, 0.8, 2.2) * 0.6)
    c = lay(c, [1.7, 1.45, 1.1], st(noise(104, 4, 120, 1.1, ax=3), 1.3, 2.6) * 0.5)
    return Tex(2, c, 0.0016 * b + 0.0007 * f, 0.88)


def yard():
    """Concrete floor: 4 m bays with joints, a little oil, hairline cracks, fine grain. Nothing big enough to repeat."""
    e = np.minimum(np.minimum(X, 1 - X), np.minimum(Y, 1 - Y)) * 4
    j = 1 - st(e, 0.010, 0.022)
    a = noise(111, 3, 40, 1.1)
    f = noise(112, 60, 512, 0.5)
    g = noise(118, 140, 512, 0.1)
    oil = st(noise(113, 5, 60, 1.4), 1.9, 3.0)
    d1, d2, _ = cells(114, 3, 1.0)
    crack = (1 - st(d2 - d1 + noise(115, 6, 200, 1.1) * 0.012, 0.0015, 0.007)) * st(noise(116, 1, 5, 1.2), 0.9, 1.5)
    c = grey(1.0 + 0.035 * a + 0.05 * f + 0.035 * g)
    c = lay(c, [0.5, 0.49, 0.47], oil * 0.35)
    c = lay(c, [0.45, 0.44, 0.42], np.clip(j * 0.8 + crack * 0.45, 0, 1) * 0.8)
    return Tex(4, c, -0.008 * j - 0.0015 * crack + 0.0006 * f + 0.0006 * a, 0.88 - 0.12 * oil, 8)


def roller():
    """Roller shutter: 20 slats on 2 m."""
    p = (Y * 20) % 1
    h = np.sqrt(np.clip(1 - (p * 2 - 1) ** 2, 0, 1)) * 0.018
    d = noise(121, 2, 60, 1.4)
    s = streaks(122)
    dent = noise(123, 1, 8, 1.6)
    c = grey(1.02 + 0.05 * d - 0.35 * (1 - st(np.minimum(p, 1 - p), 0.0, 0.16)))
    c = lay(c, [0.58, 0.52, 0.46], s * 0.5)
    return Tex(2, c, h + dent * 0.002, 0.48 + 0.2 * s, 8)


def louver():
    """Grilles, radiators and ventilation slats: 16 on 1 m."""
    p = (Y * 16) % 1
    h = p * 0.03
    fr = np.minimum(np.minimum(X, 1 - X), 1)
    c = grey(0.35 + 0.95 * st(p, 0.05, 0.75) + 0.05 * noise(131, 4, 200, 1.1))
    post = 1 - st(np.abs(((X * 2) % 1) - 0.5), 0.012, 0.02)
    c = lay(c, [1.1, 1.1, 1.1], post)
    return Tex(1, c, h * (1 - post) + post * 0.03 + 0 * fr, 0.55, 12)


def tiles():
    """Clay roof tiles: 10 x 8 on 2 m, slope runs along Y."""
    ny, nx = 8, 10
    row = np.floor(Y * ny)
    gx = X * nx + (row % 2) * 0.5
    r = np.random.default_rng(141)
    v = r.random((ny, nx))[row.astype(int) % ny, np.floor(gx).astype(int) % nx]
    p, q = gx % 1, (Y * ny) % 1
    round_ = np.sin(p * np.pi) ** 0.8
    h = round_ * 0.03 + q * 0.035
    g = noise(142, 20, 512, 0.8)
    c = np.stack([0.82 + 0.4 * v, 0.80 + 0.34 * v, 0.80 + 0.3 * v], 2) * (1 + 0.07 * g)[..., None]
    c *= (0.5 + 0.5 * st(np.minimum(p, 1 - p), 0.0, 0.14) * st(q, 0.0, 0.12))[..., None]
    c = lay(c, [0.5, 0.55, 0.42], st(noise(143, 2, 90, 1.2), 0.9, 2.2) * 0.5)
    return Tex(2, c, h, 0.86, 12)


def canvas():
    """Tarpaulin and sandbag cloth: weave and folds."""
    wv = np.sin(X * N * np.pi / 4) * np.sin(Y * N * np.pi / 4)
    fold = noise(151, 1, 14, 1.5, ax=2.2)
    d = noise(152, 3, 120, 1.2)
    c = grey(1.0 + 0.06 * wv + 0.09 * fold + 0.06 * d)
    c = lay(c, [0.6, 0.55, 0.48], streaks(153) * 0.4)
    return Tex(2, c, 0.0004 * wv + 0.018 * fold, 0.93, 10)


# ------------------------------------------------------------------ ground --
def blades(seed, n, cols, length, width=1, lean=0.9, base=None):
    """Grass seen from above: thousands of short strokes, later ones on top and brighter."""
    r = np.random.default_rng(seed)
    c = np.array(base if base is not None else cols[0])[None, None, :] * np.ones((N, N, 1)) * 0.45
    h = np.zeros((N, N))
    field = noise(seed + 1, 1, 10, 1.4)
    cols = np.array(cols)
    batch = 6000
    for s in range(0, n, batch):
        m = min(batch, n - s)
        depth = (s + m * 0.5) / n
        x, y = r.random(m) * N, r.random(m) * N
        a = r.random(m) * 2 * np.pi * lean + field[y.astype(int), x.astype(int)]
        l = length * (0.5 + r.random(m))
        col = cols[r.integers(0, len(cols), m)] * (0.75 + 0.5 * r.random((m, 1))) * (0.55 + 0.65 * depth)
        bend = (r.random(m) - 0.5) * 1.4
        steps = int(length * 1.5)
        for k in range(steps):
            t = k / steps
            aa = a + bend * t
            ix = (x + np.cos(aa) * l * t).astype(int)
            iy = (y + np.sin(aa) * l * t).astype(int)
            lit = 0.72 + 0.5 * t
            for w in range(width if t < 0.7 else 1):
                c[(iy + w) % N, ix % N] = col * lit
                h[(iy + w) % N, ix % N] = 0.01 + 0.03 * depth + 0.02 * t
    return c, h


def grass():
    c, h = blades(201, 60000, [rgb("566b2f"), rgb("6a7a38"), rgb("4a5f2a"), rgb("7c8446"), rgb("8d8b52")], 34, 2, base=rgb("3a3a22"))
    v = noise(203, 1, 12, 1.4)
    c = c * (1 + 0.10 * v)[..., None]
    return Tex(3, c, blur(h, 0.8), 0.92, 10)


def sward():
    """Dense meadow from above, for the view from high up: short blades in every direction over small light and dark
    tufts. No lit and shaded sides and no large shapes, or it looks like water from afar."""
    c, h = blades(217, 150000, [rgb("5f7a2e"), rgb("6c8634"), rgb("54702b"), rgb("7d8d40"), rgb("4c6828"), rgb("858a48")], 13, 1, base=rgb("3d4d20"))
    d1, _, i = cells(218, 70, 1.0)
    e1, _, j = cells(219, 34, 1.0)
    tuft = (1.1 - 0.5 * d1) * (0.86 + 0.28 * i) * (1.06 - 0.2 * e1) * (0.92 + 0.16 * j)
    c = c * blur(tuft, 2.5)[..., None]
    c = c * (1 + 0.05 * noise(220, 10, 60, 0.4))[..., None]
    return Tex(13, c, blur(h, 1.2), 0.93, 1)


def stones(seed, layers, cols, dirt, size):
    """Gravel: several sizes of rounded stones laid over each other."""
    c = np.ones((N, N, 1)) * dirt[None, None, :] * (1 + 0.14 * noise(seed, 4, 400, 0.9))[..., None]
    h = noise(seed + 1, 4, 200, 1.1) * 0.001
    r = np.random.default_rng(seed)
    cols = np.array(cols)
    for i, (k, keep, rad) in enumerate(layers):
        d1, d2, idm = cells(seed + 2 + i, k, 0.95)
        body = st(d2 - d1, 0.02, 0.35) * (idm < keep)
        ci = (np.floor(idm / keep * 997) % len(cols)).astype(int)
        tone = 0.72 + 0.5 * ((idm * 7919) % 1)
        col = cols[np.clip(ci, 0, len(cols) - 1)] * tone[..., None] * (0.62 + 0.45 * body)[..., None]
        m = st(body, 0.10, 0.3)
        c = c * (1 - m[..., None]) + col * m[..., None]
        h = np.where(m > 0.5, np.maximum(h, body ** 0.6 * rad + 0.1 * rad), h)
    c *= (1 + 0.06 * noise(seed + 9, 60, 512, 0.4))[..., None]
    return Tex(size, c, blur(h, 0.7), 0.9, 8)


def gravel():
    return stones(221, [(90, 0.9, 0.012), (52, 0.65, 0.02), (30, 0.28, 0.03)],
                  [rgb("8d887d"), rgb("7a756b"), rgb("9c968a"), rgb("6b675f"), rgb("8a7f6e")], rgb("6a6153"), 3)


def dirt():
    t = stones(231, [(120, 0.18, 0.006), (60, 0.07, 0.012)], [rgb("857a69"), rgb("6f6557"), rgb("958b7b")], rgb("76624a"), 4)
    a = noise(236, 1, 16, 1.5)
    d1, d2, _ = cells(237, 14, 1.0)
    crack = (1 - st(d2 - d1 + 0.04 * noise(238, 10, 200, 1), 0.01, 0.06)) * st(a, 0.0, 1.2)
    t.c = t.c * (1 + 0.13 * a)[..., None]
    t.c = lay(t.c, rgb("463826"), crack * 0.5)
    t.h = t.h - crack * 0.006 + a * 0.006
    return t


def asphalt():
    _, _, i1 = cells(241, 190)
    _, _, i2 = cells(242, 110)
    agg = 0.6 * i1 + 0.4 * i2
    a = noise(243, 1, 20, 1.4)
    d1, d2, _ = cells(244, 4, 1.0)
    crack = (1 - st(d2 - d1 + noise(245, 6, 260, 1.1) * 0.025, 0.003, 0.014)) * st(noise(246, 1, 5, 1.2), 0.3, 1.0)
    c = rgb("55565a")[None, None, :] * (0.72 + 0.55 * agg + 0.08 * a)[..., None]
    c = lay(c, rgb("2c2c2e"), np.clip(crack, 0, 1) * 0.85)
    c = lay(c, rgb("3a3a3c"), st(noise(247, 2, 30, 1.6), 1.4, 2.0) * 0.6)
    return Tex(4, c, agg * 0.004 - crack * 0.01, 0.9 - 0.06 * agg, 5)


def sand():
    r = noise(251, 2, 40, 1.2, ax=1, ay=0.35)
    rip = np.sin((Y * 22 + r * 0.35) * 2 * np.pi)
    g = noise(252, 100, 512, 0.2)
    c = rgb("b9a27a")[None, None, :] * (1 + 0.06 * rip + 0.09 * g + 0.08 * noise(253, 1, 10, 1.5))[..., None]
    c = lay(c, rgb("8b8272"), st(noise(254, 60, 300, 0.4), 2.5, 2.8) * 0.8)
    return Tex(4, c, rip * 0.008 + g * 0.0008, 0.9, 10)


def litter():
    """Floor of the woods: dead leaves of several years over dark earth, twigs, some moss."""
    r = np.random.default_rng(261)
    c = rgb("41352a")[None, None, :] * (1 + 0.2 * noise(262, 4, 300, 1.0))[..., None]
    h = np.zeros((N, N))
    cols = np.array([rgb("6f5638"), rgb("7d6443"), rgb("5c4630"), rgb("8a7250"), rgb("4d3d2b"), rgb("6b4a30")])
    n = 9000
    x, y, a = r.random(n) * N, r.random(n) * N, r.random(n) * 2 * np.pi
    l, w = 9 + 8 * r.random(n), 4 + 3.5 * r.random(n)
    tone = cols[r.integers(0, 6, n)] * (0.6 + 0.6 * r.random((n, 1))) * (0.7 + 0.45 * np.arange(n) / n)[:, None]
    u = np.linspace(-1, 1, 30)
    for k in range(0, n, 100):
        m = slice(k, k + 100)
        for s in u:
            for t in u[::2]:
                if abs(t) > (1 - abs(s) ** 1.8):
                    continue
                px = x[m] + np.cos(a[m]) * s * l[m] - np.sin(a[m]) * t * w[m]
                py = y[m] + np.sin(a[m]) * s * l[m] + np.cos(a[m]) * t * w[m]
                q = (py.astype(int) % N, px.astype(int) % N)
                c[q] = tone[m] * (0.72 if abs(t) < 0.08 else 1.0 + 0.2 * t)
                h[q] = 0.006 + 0.004 * t + 0.004 * k / n
    moss = st(noise(266, 2, 40, 1.5), 0.9, 1.9)
    c = lay(c, rgb("4c5a2c"), moss * 0.75 * (0.7 + 0.3 * noise(267, 60, 400, 0.4)))
    return Tex(4, c * (1 + 0.1 * noise(268, 1, 8, 1.4))[..., None], blur(h, 0.7), 0.94, 8)


def mud():
    """Wet earth that was driven and walked over: lumps, dents, smooth dark places where the water stands."""
    a = noise(271, 2, 60, 1.5)
    f = noise(272, 30, 400, 1.0)
    d1, _, idm = cells(273, 34, 1.0)
    dent = st(0.5 - d1, 0, 0.35) * (idm > 0.55)
    wet = st(-a + 0.2 * f, 0.1, 1.1)
    c = rgb("5f4c38")[None, None, :] * (1 + 0.1 * a + 0.08 * f - 0.12 * dent)[..., None]
    c = lay(c, rgb("3d3126"), wet * 0.75)
    return Tex(4, c, (a * 0.012 + f * 0.003 - dent * 0.012) * (1 - 0.75 * wet), 0.9 - 0.5 * wet, 9)


SURF = [plain, sheet, brick, concrete, seam, metal, bitumen, wood, army, track, rust, yard, roller, louver, tiles, canvas]
LAND = [grass, sward, dirt, gravel, asphalt, sand, litter, mud]


def detail_maps():
    """Shared masks: noise.png = four independent noises; water_n.png = wave normals and foam."""
    ch = [noise(301, 1, 64, 1.5), noise(302, 1, 128, 1.1), noise(303, 1, 10, 1.6), noise(304, 8, 400, 0.8)]
    im = np.stack([np.clip(0.5 + c * 0.17, 0, 1) for c in ch], 2)
    Image.fromarray((im * 255).astype(np.uint8), "RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "noise.png"))
    w = noise(311, 3, 160, 1.45, ax=1, ay=1.7)
    w = w + 0.35 * np.abs(noise(312, 8, 200, 1.3))
    gx = (np.roll(w, -1, 1) - np.roll(w, 1, 1)) * 2.4
    gy = (np.roll(w, -1, 0) - np.roll(w, 1, 0)) * 2.4
    l = np.sqrt(gx * gx + gy * gy + 1)
    d1, d2, _ = cells(313, 18, 1.0)
    foam = 1 - st(d2 - d1 + noise(314, 8, 200, 1.0) * 0.07, 0.02, 0.3)
    im = np.stack([-gx / l * 0.5 + 0.5, gy / l * 0.5 + 0.5, np.clip(foam, 0, 1), np.clip(0.5 + norm(w) * 0.2, 0, 1)], 2)
    Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8), "RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "water.png"))


def main():
    os.makedirs(OUT, exist_ok=True)
    if len(sys.argv) == 1:
        detail_maps()
    only = [a for a in sys.argv[1:] if not a.startswith("--")]   # names of layers: the others stay as they are
    for name, fns, mult in (("surf", SURF, True), ("land", LAND, False)):
        if only and not any(f.__name__ in only for f in fns):
            continue
        ca = Image.open(os.path.join(OUT, name + "_c.png")).copy() if only else Image.new("RGBA", (N, N * len(fns)))
        na = Image.open(os.path.join(OUT, name + "_n.png")).copy() if only else Image.new("RGBA", (N, N * len(fns)))
        for i, f in enumerate(fns):
            if only and f.__name__ not in only:
                continue
            t = f()
            c, n = t.images(mult)
            ca.paste(c, (0, N * i))
            na.paste(n, (0, N * i))
            print(f"{name} {i:2d} {f.__name__:10s} {t.size} m  mean {np.round(t.c.mean((0, 1)), 2)}", flush=True)
        ca.save(os.path.join(OUT, name + "_c.png"))
        na.save(os.path.join(OUT, name + "_n.png"))


if __name__ == "__main__":
    main()
