"""Puts the surfaces of the roads together with numpy: whole stretches as they lie there, 6.2 m wide and 12.4 m long.
The materials are photographs from polyhaven.com (CC0); wheel paths, joints, repairs, ruts, tufts and worn edges are
painted over them where traffic and weather put them.

    set ORDNANCE_PHOTOS=folder                       with <name>_diff_2k.jpg, _nor_gl_2k.jpg and _disp_2k.jpg of PHOTOS
    python tools/textures/make_roads.py [names]      all layers, or only the named ones ("fine" for road_d alone)
    python tools/textures/make_roads.py --preview    also writes road_preview.png to the folder for temporary files

road_c   colour, alpha = how much of the surface is there (ragged edges)
road_n   A = normal x, G = normal y, R = cavity, B = roughness
road_d   the finest grain for a view from close by, one square below the other: light and dark, normal x, normal y
Rows run along the road and tile. Layers from left to right, the order matches shaders/road.gdshader.
"""
import os
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw

W, H = 1024, 2048
WIDE, LONG = 6.2, 12.4
PX = WIDE / W
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "textures")
F = np.float32
PHOTOS = ("asphalt_04", "asphalt_02", "gravel_ground_01", "gravel_road", "rocky_trail_02", "concrete_floor_worn_001",
          "concrete_floor_damaged_01", "concrete_moss", "muddy_tracks")
fy = (np.fft.fftfreq(H)[:, None] / PX).astype(F)      # cycles per metre
fx = (np.fft.rfftfreq(W)[None, :] / PX).astype(F)
Y, X = np.mgrid[0:H, 0:W].astype(F)
X = (X + 0.5) * PX - WIDE / 2                         # metres from the middle
Y = (Y + 0.5) * PX                                    # metres along


# ------------------------------------------------------------------- tools --
def norm(a):
    return (a - a.mean()) / (a.std() + 1e-9)


def noise(seed, big, small, beta=1.2, ax=1.0, ay=1.0):
    """Tileable noise with details between two sizes in metres, zero mean, unit deviation. ay > 1 stretches it along."""
    r = np.random.default_rng(seed)
    f = np.sqrt((fx * ax) ** 2 + (fy * ay) ** 2)
    amp = np.where((f >= 1 / big) & (f <= 1 / small), 1.0 / np.maximum(f, 0.05) ** beta, 0.0)
    sp = amp * np.exp(2j * np.pi * r.random(amp.shape)) * np.sqrt(-np.log(r.random(amp.shape) + 1e-12))
    return norm(np.fft.irfft2(sp, s=(H, W))).astype(F)


def blur(a, m):
    g = np.exp(-2 * np.pi ** 2 * ((fx * m) ** 2 + (fy * m) ** 2))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=(H, W)).astype(F)


def st(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def cells(seed, size, jitter=0.95, warp=0.0):
    """Tileable Worley noise of cells this many metres wide: nearest, second nearest (in cells), id."""
    kx, ky = max(3, round(WIDE / size)), max(3, round(LONG / size))
    r = np.random.default_rng(seed)
    px = (r.random((ky, kx)) - 0.5) * jitter + 0.5
    py = (r.random((ky, kx)) - 0.5) * jitter + 0.5
    ids = r.random((ky, kx))
    gx, gy = (X / WIDE + 0.5) * kx, Y / LONG * ky
    if warp:
        gx = gx + noise(seed + 71, size * 3, size * 0.15, 1.1) * warp
        gy = gy + noise(seed + 72, size * 3, size * 0.15, 1.1) * warp
    cx, cy = np.floor(gx).astype(int), np.floor(gy).astype(int)
    d1, d2, idm = np.full((H, W), 9.0, F), np.full((H, W), 9.0, F), np.zeros((H, W), F)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            ix, iy = cx + ox, cy + oy
            d = np.hypot(ix + px[iy % ky, ix % kx] - gx, iy + py[iy % ky, ix % kx] - gy).astype(F)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            idm = np.where(near, ids[iy % ky, ix % kx], idm).astype(F)
            d1 = np.minimum(d1, d)
    return d1, d2, idm


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], F) ** 2.2


def lay(c, col, k):
    return c * (1 - k[..., None]) + np.asarray(col, F) * k[..., None]


def walk(r, a, b, rough=0.12, step=0.05, soft=2):
    """A crooked line between two points in metres, the way a crack runs."""
    a, b = np.array(a, float), np.array(b, float)
    n = max(3, int(np.hypot(*(b - a)) / step))
    t = np.linspace(0, 1, n)
    side = np.array([-(b - a)[1], (b - a)[0]]) / np.hypot(*(b - a))
    off = np.cumsum(r.standard_normal(n)) * step ** 0.5 * rough * 2.2
    off = np.convolve(np.pad(off, soft, "edge"), np.ones(2 * soft + 1) / (2 * soft + 1), "valid")
    off -= off[0] + (off[-1] - off[0]) * t
    off += r.standard_normal(n) * 0.005
    return a + (b - a) * t[:, None] + side * off[:, None]


class Pen:
    """Lines in metres, drawn at twice the size; they go on at the other end of the tile."""

    def __init__(self):
        self.im = Image.new("L", (W * 2, H * 2))
        self.d = ImageDraw.Draw(self.im)

    def line(self, p, width, v=255):
        q = np.stack([(p[:, 0] + WIDE / 2) / PX * 2, p[:, 1] / PX * 2], 1)
        for o in (-2 * H, 0, 2 * H):
            self.d.line([(x, y + o) for x, y in q], fill=int(v), width=max(1, round(width / PX * 2)), joint="curve")

    def get(self):
        return np.asarray(self.im.resize((W, H), Image.BOX), F) / 255


def blades(seed, spots, length=0.1, cols=("4c5a24", "5f6b2c", "77793a", "8f8550")):
    """Small tufts of grass: colour and mask. spots: [x, y, how many blades, how far they spread]"""
    r = np.random.default_rng(seed)
    im = Image.new("RGBA", (W * 2, H * 2))
    d = ImageDraw.Draw(im)
    for x, y, n, wide in spots:
        for _ in range(int(n)):
            a = r.random() * 2 * np.pi
            s = r.random() ** 0.7 * wide
            px, py = x + np.cos(a) * s, y + np.sin(a) * s
            b = a + r.normal() * 0.7
            l = length * (0.4 + 0.8 * r.random())
            c = np.array([int(cols[r.integers(len(cols))][i:i + 2], 16) for i in (0, 2, 4)]) * (0.65 + 0.6 * r.random())
            m = (px + np.cos(b) * l * 0.5, py + np.sin(b) * l * 0.5)
            e = (px + np.cos(b + 0.4) * l, py + np.sin(b + 0.4) * l)
            q = [((u + WIDE / 2) / PX * 2, v / PX * 2) for u, v in ((px, py), m, e)]
            for o in (-2 * H, 0, 2 * H):
                d.line([(u, v + o) for u, v in q], fill=(*[int(i) for i in np.clip(c, 0, 255)], 255), width=2)
    a = np.asarray(im.resize((W, H), Image.BOX), F) / 255
    return a[..., :3].clip(0, 1) ** 2.2, a[..., 3]


def stones(seed, layers, cols, c, h):
    """Loose stones laid over a ground. layers: [size in metres, density (number or picture), how high they stand]"""
    cols = np.array([rgb(x) for x in cols])
    cover = np.zeros((H, W), F)
    for i, (size, keep, high) in enumerate(layers):
        d1, d2, idm = cells(seed + i * 7, size, 1.0, 0.06)
        big = 0.55 + 0.45 * ((idm * 313.7) % 1)                 # no two of the same size
        body = np.clip((d2 - d1) * 1.15 - (1 - big) * 0.45, 0, 1) * ((idm * 7919.3) % 1 < keep)
        m = st(body, 0.06, 0.2)
        tone = (0.7 + 0.6 * ((idm * 1733.9) % 1)) * (0.75 + 0.35 * st(body, 0.05, 0.45))
        col = cols[np.floor((idm * 997.7) % 1 * len(cols)).astype(int)] * tone[..., None]
        c = c * (1 - 0.45 * blur(m, size * 0.14) * (1 - m))[..., None]      # shade between them
        c = c * (1 - m[..., None]) + col * m[..., None]
        h = h + m * high * big * np.minimum(body * 2.4, 1) ** 0.5
        cover = np.maximum(cover, m)
    return c, h, cover


class Photo:
    """A photographed ground, m metres wide, brought to this mean colour. sat: how much of its own colours it keeps.
    even: how much of its large light and dark places is taken out."""

    def __init__(self, name, m, mean, sat=0.6, contrast=1.0, even=0.0):
        n = round(m / PX)
        d = os.path.join(os.environ["ORDNANCE_PHOTOS"], name)

        def read(kind, mode):
            return np.asarray(Image.open(d + kind + "_2k.jpg").convert(mode).resize((n, n), Image.LANCZOS), F) / 255
        c = read("_diff", "RGB") ** 2.2
        l = c @ np.array([0.3, 0.6, 0.1], F)
        c = l[..., None] * (1 - sat) + c * sat
        if even:
            f = np.fft.fftfreq(n)[:, None] ** 2 + np.fft.rfftfreq(n)[None, :] ** 2
            low = np.fft.irfft2(np.fft.rfft2(c, axes=(0, 1)) * np.exp(-2 * np.pi ** 2 * f * (0.12 / PX) ** 2)[..., None], s=(n, n), axes=(0, 1))
            c = c / np.maximum(low, 0.01) ** even
        c = c / c.mean((0, 1))
        self.c = np.clip(1 + (c - 1) * contrast, 0.02, 4) * rgb(mean)
        v = read("_nor_gl", "RGB") * 2 - 1
        z = np.maximum(v[..., 2], 0.3)
        self.gx, self.gy = -v[..., 0] / z, v[..., 1] / z
        self.h = norm(read("_disp", "L"))
        self.n = n

    def at(self, ox=0.0, oy=0.0, turned=False, x=None, y=None):
        """[colour, slope across, slope along, height] for every place of the road, moved by so many metres."""
        i = np.floor(((X if x is None else x) + ox) / PX).astype(int) % self.n
        j = np.floor(((Y if y is None else y) + oy) / PX).astype(int) % self.n
        if turned:
            return [self.c[i, j], self.gy[i, j], self.gx[i, j], self.h[i, j]]
        return [self.c[j, i], self.gx[j, i], self.gy[j, i], self.h[j, i]]

    def wide(self, seed, size=1.6):
        """Two pictures of it in one another, so that nobody sees it begin again."""
        m = noise(seed, size * 2, 0.1, 1.5)
        return over(self.at(0.37, 0.9), self.at(1.71, 0.2, True), st(m, -0.5, 0.5))


def over(a, b, m, soft=0.22):
    """b over a. Where both meet, what stands higher shows first: stones in sand, sand in joints."""
    k = st(m + (b[3] - a[3]) * 0.1 * (m > 0.001) * (m < 0.999), 0.5 - soft, 0.5 + soft)
    return [a[0] * (1 - k[..., None]) + b[0] * k[..., None]] + [p * (1 - k) + q * k for p, q in zip(a[1:], b[1:])]


def finish(g, h, r, a=1.0, cav=0.02, depth=1.0, grain=0.8):
    """g: what Photo.at gives, h: the larger shapes in metres"""
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * PX) * depth
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * PX) * depth
    gx[:, 0] = gx[:, 1]
    gx[:, -1] = gx[:, -2]
    gx, gy = gx + g[1] * grain, gy + g[2] * grain
    l = np.sqrt(gx * gx + gy * gy + 1)
    h = h + g[3] * 0.0025
    ao = np.clip(0.72 + (h - blur(h, cav)) / (cav * 0.35), 0, 1)

    def full(v):
        return np.broadcast_to(np.asarray(v, F), (H, W))
    cc = np.dstack([np.clip(g[0], 0, 1) ** (1 / 2.2), np.clip(full(a), 0, 1)])
    nn = np.dstack([ao, gy / l * 0.5 + 0.5, np.clip(full(r), 0.03, 1), -gx / l * 0.5 + 0.5])
    return [Image.fromarray((np.clip(i, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA") for i in (cc, nn)]


def middle(m=1.2):
    """0 at both ends of the stretch, so that any stretch fits to any other."""
    return st(np.minimum(Y, LONG - Y), 0.0, m)


def wheels(seed, off=0.82, wide=0.2, wander=0.05):
    """Where tyres run: four paths, a little to and fro. And the strip between them, where oil drips."""
    r = np.random.default_rng(seed)
    w = sum(np.sin(Y / LONG * 2 * np.pi * k + r.random() * 6) / k for k in (1, 2, 3, 5)) * wander * middle()
    lane = np.abs(X + w) - WIDE / 4
    return np.exp(-((np.abs(lane) - off) / wide) ** 2).astype(F), np.exp(-(lane / 0.3) ** 2).astype(F)


# ------------------------------------------------------------------ layers --
GRAVELS = {}
TAR, TARRED, SAND = ("7d7b76", 0.7, 1.25), ("55534f", 0.5, 1.2), ("94836a", 0.6, 1.1)


def old_tar():
    return Photo("asphalt_04", 3.1, *TAR).wide(1001)


def cracks(seed):
    """The cracks of a photographed road, to be laid over another surface."""
    l = Photo("asphalt_02", 3.1, "808080", 0, 1).at(0.2, 0.4)[0][..., 0]
    return np.clip(st(1 - blur(l, 0.007) / blur(l, 0.09), 0.36, 0.52), 0, 1) * st(noise(seed, 5, 0.5, 1.3), -0.1, 0.5)


def asphalt(v):
    """Old country asphalt: bleached grey, dark ragged repairs, most of them along the edges, long cracks, a crumbled edge
    with sand on it. Both layers are the same at their ends."""
    s = 1000 + v * 100
    r = np.random.default_rng(s)
    wheel, oil = wheels(s + 1)
    mid = middle()
    edge = WIDE / 2 - np.abs(X)
    g = old_tar()
    g[0] = g[0] * (1 + 0.07 * wheel - 0.1 * oil + 0.05 * noise(1002, 8, 1.0, 1.4))[..., None]
    h = -wheel * 0.006
    rough = 0.94 - 0.1 * wheel
    dark = Photo("asphalt_02", 3.1, *TARRED).at(1.1 + v, 0.7)
    for k, (far, lo, tone) in enumerate(((1.1, 1.45, 1.25), (0.6, 1.75, 0.8))):
        f = noise(s + 10 + k, 3.2 - k, 0.03, 1.7, 1.0, 1.7) + 1.15 * np.exp(-((edge - 0.5) / far) ** 2) - 0.2
        m = st(f - 3.0 * (1 - mid), lo, lo + 0.22)
        g = over(g, [dark[0] * tone, dark[1], dark[2], dark[3]], m)
        h = h + 0.004 * m
        rough = rough - 0.1 * m
    k = cracks(s + 20) * mid
    pen = Pen()
    for _ in range(5):
        x0, y0 = (r.random() - 0.5) * 5.2, 1.0 + r.random() * 8
        pen.line(walk(r, (x0, y0), (x0 + r.normal() * 0.5, y0 + 0.8 + r.random() * 2.4), 0.13), 0.006, 230)
    side = r.choice([-1, 1])
    pen.line(walk(r, (side * 3.1, 5.0), (-side * 2.2, 5.6), 0.12, 0.04, 2), 0.008, 235)
    k = np.maximum(k, pen.get())
    g[0] = lay(g[0], rgb("25231f"), k * 0.85)
    h = h - k * 0.01
    # the edge: sand washed over it, pieces broken out of it
    grime = noise(1004, 2.5, 0.05, 1.1)
    dust = np.clip(1 - st(edge + grime * 0.14, 0.15, 0.62), 0, 1)
    g = over(g, Photo("gravel_ground_01", 3.1, *SAND).wide(1005), dust * 0.95 + 0.0)
    g[0] = lay(g[0], rgb(SAND[0]), st(grime + noise(1001, 6, 0.4, 1.3) * 0.5, 0.8, 3.0) * 0.22)
    rough = rough + 0.1 * dust
    g[0], h, k = tufts(1096, 260, 0.34, g[0], h)
    a = st(edge - 0.2 - noise(1006, 1.4, 0.03, 1.2) * 0.085, -0.09, 0.09)
    return finish(g, h, rough, np.maximum(a, k * st(edge, 0.0, 0.05)))


def tufts(seed, n, reach, c, h):
    """Grass that grows in over both edges, thicker towards the meadow."""
    r = np.random.default_rng(seed)
    field = noise(seed + 1, 3.0, 0.2, 1.2)
    spots = []
    for _ in range(n * 3):
        q, y0, side = r.random() ** 1.5 * reach * 2.2, r.random() * LONG, r.choice([-1, 1])
        x0 = side * (WIDE / 2 - q)
        if q < reach * (1 + 0.5 * field[int(y0 / PX) % H, int(np.clip((x0 + WIDE / 2) / PX, 0, W - 1))]):
            spots.append((x0, y0, 12 + r.random() * 26, 0.03 + r.random() * 0.06))
    g, k = blades(seed + 2, spots, 0.12, GREEN)
    c = c * (1 - 0.45 * blur(k, 0.025)[..., None] * (1 - k[..., None]))
    return c * (1 - k[..., None]) + g * k[..., None], h + k * 0.008, k




def stony(s, earth):
    """Gravel trodden into brown earth. earth: where hardly any stones are left."""
    g = Photo("gravel_ground_01", 3.1, "877c6b", 0.3, 1.25, 0.75).wide(s)
    g = over(g, Photo("rocky_trail_02", 2.067, "7a6b57", 0.4, 1.2, 0.6).wide(s + 1), earth * 0.8, 0.5)
    g[0], h, _ = stones(s + 30, [(0.02, 0.4 - 0.2 * earth, 0.004), (0.034, 0.26 - 0.16 * earth, 0.008), (0.06, 0.05, 0.016)], GREY, g[0], np.zeros((H, W), F))
    g[3] = g[3] + h * 200
    g[1] = g[1] + (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * PX)
    g[2] = g[2] + (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * PX)
    return g


def gravel():
    """A country track: two pressed wheel paths in gravel and earth, tufts between them, a rut where water stands, and
    grass that grows in from both sides."""
    s = 2000
    r = np.random.default_rng(s)
    edge = WIDE / 2 - np.abs(X)
    sway = sum(np.sin(Y / LONG * 2 * np.pi * k + r.random() * 6) / k for k in (1, 2, 3)) * 0.07 * middle()
    path = np.exp(-((np.abs(X + sway) - 1.5) / 0.62) ** 4).astype(F)
    patchy = noise(s + 2, 2.2, 0.06, 1.25)
    earth = np.clip(st(patchy + 0.5 * noise(s + 3, 6, 1.0, 1.2), 0.2, 1.8) * 0.8 + st(0.95 - edge + 0.12 * patchy, 0.1, 0.8) * 0.7, 0, 1)
    g = stony(s + 5, earth)
    g = over(g, Photo("gravel_road", 2.067, "857867", 0.3, 1.3, 0.5).wide(s + 12), path * np.clip(0.5 + 0.25 * noise(s + 13, 2.5, 0.1, 1.3), 0, 0.8), 0.5)
    g[0] = g[0] * (1 + 0.1 * path - 0.12 * np.exp(-(X / 0.5) ** 2))[..., None]
    rust = st(X - 2.1 + 0.2 * patchy, 0.0, 0.7)                                  # orange earth along one side
    g[0] = g[0] * (1 + rust[..., None] * (np.array([0.22, -0.02, -0.28], F)))
    h = -0.035 * path + 0.02 * np.exp(-(X / 0.5) ** 2)
    # the rut, deep enough in places for water
    rut = np.exp(-((X + 2.05 + sway + 0.05 * noise(s + 8, 3, 0.3, 1.3)) / 0.23) ** 2) * middle(2.0)
    damp = st(rut + 0.22 * patchy, 0.3, 0.9)
    pool = st(rut + 0.22 * noise(s + 9, 2.6, 0.08, 1.3, 1.0, 1.4) - 0.2, 0.62, 0.72)
    g = over(g, Photo("muddy_tracks", 3.1, "5b4c3b", 0.4, 1.1).at(0.3, 0.1), damp * 0.9)
    g[0] = lay(g[0], rgb("5a5348"), pool * 0.75)
    h = (h - 0.03 * rut) * (1 - pool) - 0.045 * pool
    for k in (1, 2):
        g[k] = g[k] * (1 - 0.95 * pool)
    rough = 0.95 - 0.3 * damp - 0.52 * pool
    # tufts in the middle, in some stretches thick, in others none, and the meadow from both sides
    lush = noise(s + 6, 3.0, 0.3, 1.2)
    spots = []
    for _ in range(900):
        x0, y0 = r.normal() * 0.24, r.random() * LONG
        if lush[int(y0 / PX) % H, W // 2] + r.normal() * 0.4 > 0.1:
            spots.append((x0, y0, 10 + r.random() * 22, 0.03 + r.random() * 0.05))
    b, k = blades(s + 40, spots, 0.11, GREEN)
    c = g[0] * (1 - 0.45 * blur(k, 0.025)[..., None] * (1 - k[..., None]))
    g[0], h, k = tufts(s + 41, 1500, 0.42, c * (1 - k[..., None]) + b * k[..., None], h + k * 0.008)
    a = st(edge - 0.34 - noise(s + 50, 2.0, 0.04, 1.2) * 0.12, -0.16, 0.16)
    return finish(g, h, rough, np.maximum(a, k * st(edge, 0.0, 0.05)), 0.03, 0.8)


GREEN = ("46601c", "557326", "688332", "7f8c45", "94915a")


def slabs():
    """Cast concrete slabs, three across and 2.5 m long, pale grey. The joints are straight and narrow, mud and moss sit
    round many of them, long crooked cracks run along the road, stones show where the skin is worn."""
    s = 3000
    r = np.random.default_rng(s)
    nx, ny = 3, 5
    sx, sy = WIDE / nx, LONG / ny
    gx, gy = X / sx + nx / 2, Y / sy
    col_, row = np.floor(gx).astype(int).clip(0, nx - 1), np.floor(gy).astype(int) % ny
    d = r.random((ny, nx, 6)).astype(F)[row, col_]
    ux, uy = (gx - np.floor(gx) - 0.5) * sx, (gy - np.floor(gy) - 0.5) * sy      # from the middle of the slab
    chew, rough_, big = noise(s + 1, 0.35, 0.013, 0.9), noise(s + 2, 0.9, 0.05, 1.1), noise(s + 3, 4, 0.4, 1.2)
    rim = np.minimum(sx / 2 - np.abs(ux), sy / 2 - np.abs(uy))
    corner = np.hypot(sx / 2 - np.abs(ux), sy / 2 - np.abs(uy))
    rim = np.minimum(rim, corner - 0.16 * d[..., 2] ** 3 * (1 + 0.3 * rough_))
    rim = rim - st(rough_, 1.3, 2.6) * 0.05 - np.clip(chew, 0, 3) * 0.006
    wheel, oil = wheels(s + 4, 0.85, 0.3, 0.0)
    ox, oy = d[..., 1] * 17.3, d[..., 3] * 23.9
    g = Photo("concrete_floor_worn_001", 3.1, "9c9c97", 0.4, 1.6).at(x=ux + ox, y=uy + oy)
    l = Photo("asphalt_04", 3.1, "808080", 0, 1.1).at(x=ux + oy, y=uy + ox)          # stones show through the skin
    g[0] = g[0] * (l[0] / rgb("808080"))
    g[1], g[2], g[3] = g[1] + l[1] * 0.8, g[2] + l[2] * 0.8, g[3] * 0.5 + l[3] * 0.5
    stain = Photo("concrete_floor_damaged_01", 6.2, "808080", 0.5, 1.0).at(x=ux + oy, y=uy + ox)[0] / rgb("808080")
    g[0] = g[0] * (1 + (stain - 1) * (0.35 + 0.35 * d[..., 3])[..., None])
    g[0] = g[0] * (0.9 + 0.2 * d[..., 0] + 0.05 * big)[..., None]
    h = (d[..., 4] - 0.5) * 0.016 * uy + (d[..., 5] - 0.5) * 0.012 * ux + rough_ * 0.001
    for size, share, dark in ((0.07, 0.08, 0.5), (0.26, 0.06, 0.35)):            # pits
        d1, _, i = cells(s + 30 + int(size * 100), size, 1.0, 0.12)
        pit = st(0.34 * ((i * 91.3) % 1) - d1 + chew * 0.04, 0, 0.07) * (i < share)
        g[0] = g[0] * (1 - dark * pit)[..., None]
        h = h - pit * 0.004
    g[0] = g[0] * (1 - 0.14 * st(noise(s + 41, 2.4, 0.05, 1.3), 0.2, 2.2) - 0.05 * wheel - 0.07 * oil)[..., None]
    # cracks: two long ones along the road, a few across single slabs
    pen = Pen()
    for x0, y0, y1 in ((-0.55, 0.0, 7.2), (1.55, 4.6, LONG)):
        pen.line(walk(r, (x0, y0), (x0 + 0.5 * r.normal(), y1), 0.17, 0.04, 2), 0.011, 255)
    for _ in range(5):
        a, b = r.integers(nx), r.integers(ny)
        x0, y0 = (a - nx / 2) * sx, b * sy + sy * (0.25 + 0.5 * r.random())
        pen.line(walk(r, (x0, y0), (x0 + sx, y0 + r.normal() * 0.5), 0.12, 0.04, 2), 0.006, 230)
    f = pen.get()
    g[0] = lay(g[0], rgb("2c2923"), np.clip(f * 0.85 + blur(f, 0.02) * 0.5, 0, 0.9))
    h = h + 0.014 * st(rim, 0.0, 0.03) - f * 0.01
    # mud: in every joint, spread wide around some of them and along the edges
    out = WIDE / 2 - np.abs(X)
    dirty = noise(s + 50, 3.2, 0.05, 1.35)
    gap = 1 - st(rim, 0.004, 0.016)
    near = np.exp(-np.maximum(rim, 0) / 0.2)
    mud = st(near * 1.5 + dirty * 0.62 + chew * 0.06, 0.95, 2.0)
    mud = np.maximum(mud, 1 - st(out + dirty * 0.16 + rough_ * 0.05, 0.12, 0.5))
    soil = Photo("rocky_trail_02", 2.067, "594a38", 0.5, 1.1).wide(s + 51)
    g = over(g, soil, np.maximum(mud * 0.9, gap * 0.95))
    h = h * (1 - 0.7 * mud) + mud * 0.006
    moss = st(noise(s + 52, 1.4, 0.02, 0.95) + near * 0.9 + mud * 0.7, 1.5, 2.6) * np.maximum(mud, gap)
    g = over(g, Photo("concrete_moss", 3.1, "596629", 0.9, 1.2).at(0.4, 0.3), moss * 0.85)
    spots = []
    for _ in range(420):
        if r.random() < 0.5:
            p = (r.choice([-0.5, 0.5]) * sx + r.normal() * 0.02, r.random() * LONG)
        else:
            p = ((r.random() - 0.5) * WIDE, r.integers(ny) * sy + r.normal() * 0.02)
        if dirty[int(p[1] / PX) % H, int(np.clip((p[0] + WIDE / 2) / PX, 0, W - 1))] + r.normal() * 0.4 > 0.5:
            spots.append((*p, 8 + r.random() ** 2 * 40, 0.02 + r.random() ** 2 * 0.06))
    b, k = blades(s + 70, spots, 0.08, GREEN)
    c = g[0] * (1 - 0.35 * blur(k, 0.015)[..., None] * (1 - k[..., None]))
    g[0], h, k = tufts(s + 71, 900, 0.3, c * (1 - k[..., None]) + b * k[..., None], h + k * 0.006)
    a = st(out - 0.16 - noise(s + 80, 1.4, 0.03, 1.2) * 0.07, -0.08, 0.08)
    return finish(g, h, 0.93 - 0.05 * wheel + 0.04 * mud, np.maximum(a, k * st(out, 0.0, 0.05)), 0.025)


def bank():
    """Trodden earth with grit and tufts for the edges of paved places, tiles both ways."""
    s = 4000
    r = np.random.default_rng(s)
    g = Photo("rocky_trail_02", 2.067, "6d5c45", 0.6, 1.15).wide(s)
    spots = [((r.random() - 0.5) * 5.8, r.random() * LONG, 10 + 24 * r.random(), 0.03 + 0.07 * r.random()) for _ in range(2600)]
    b, m = blades(s + 9, spots, 0.12, GREEN)
    c = g[0] * (1 - 0.45 * blur(m, 0.03)[..., None] * (1 - m[..., None]))
    g[0] = c * (1 - m[..., None]) + b * m[..., None]
    return finish(g, m * 0.008, 0.95, 1.0, 0.03, 0.7)


def yard():
    """Asphalt without lanes for junctions and yards, tiles both ways."""
    s = 5000
    r = np.random.default_rng(s)
    g = old_tar()
    g[0] = g[0] * (1 + 0.05 * noise(s + 4, 6, 0.8, 1.4))[..., None]
    m = st(noise(s + 5, 2.6, 0.03, 1.7), 1.75, 2.0)
    g = over(g, Photo("asphalt_02", 3.1, *TARRED).at(0.4, 0.1), m)
    k = cracks(s + 6)
    pen = Pen()
    for _ in range(4):
        p = np.array([(r.random() - 0.5) * 3.4, 1.5 + r.random() * 9])
        a = r.random() * 6.28
        pen.line(walk(r, p, np.clip(p + np.array([np.cos(a), np.sin(a)]) * (0.9 + r.random() * 1.3), (-2.9, 0.4), (2.9, 12)), 0.13), 0.01)
    k = np.maximum(k, pen.get())
    g[0] = lay(g[0], rgb("25231f"), k * 0.85)
    g[0] = lay(g[0], rgb(SAND[0]), st(noise(s + 7, 3, 0.04, 1.2), 0.5, 3.4) * 0.25)
    return finish(g, 0.004 * m - 0.01 * k, 0.92 - 0.1 * m, 1.0)


def loose():
    """Gravel that nobody drives on in one line, for junctions and ends, tiles both ways."""
    patchy = noise(8002, 2.2, 0.06, 1.25)
    return finish(stony(8000, st(patchy, 0.2, 1.8) * 0.8), patchy * 0.004, 0.95, 1.0, 0.03, 0.8)


GREY = ["8a8378", "a39b8d", "6f685e", "b6ae9f", "5e584f", "978b7a", "857c6f"]


def details():
    """In the first quarter a manhole cover and a drain, 3.1 m squares that are shown smaller. The second half: gravel
    that wheels carried along, thick on the left and gone on the right."""
    s = 7000
    g = old_tar()
    c, h = g[0], np.zeros((H, W), F)
    a = np.zeros((H, W), F)
    q = LONG / 4
    x, y = X + WIDE / 4, Y - q / 2
    rr = np.hypot(x, y) / (q / 2)
    iron = rgb("4b4743") * (1 + 0.2 * noise(s + 1, 0.8, 0.02, 0.8))[..., None]
    iron = lay(iron, rgb("5e4632"), st(noise(s + 2, 1.0, 0.03, 1.0), 0.2, 2.2) * 0.6)
    ring = st(rr, 0.60, 0.61) * (1 - st(rr, 0.73, 0.74))
    lid = 1 - st(rr, 0.575, 0.585)
    stud = st(np.sin(x * 34) * np.sin(y * 34), 0.15, 0.4) * lid * (1 - st(rr, 0.49, 0.5))
    rib = st(rr, 0.49, 0.5) * lid
    holes = 1 - st(np.hypot(np.abs(x) - 0.62, y) / 0.07, 0.8, 1.2)
    man = np.zeros((H, W), bool)
    man[:H // 4, :W // 2] = True
    cc = iron * (0.6 + 0.5 * np.clip(stud + rib + ring, 0, 1))[..., None] * (1 - 0.8 * holes)[..., None]
    cc = cc * (1 - (st(rr, 0.575, 0.585) * (1 - st(rr, 0.60, 0.61)))[..., None] * 0.85)
    collar = st(rr, 0.73, 0.75)
    cc = cc * (1 - collar[..., None]) + c * collar[..., None]
    c = np.where(man[..., None], cc, c)
    h = np.where(man, ((stud + rib + ring) * 0.03 - holes * 0.03) * (1 - collar) + h * collar, h)
    a = np.where(man, 1 - st(rr + noise(s + 3, 1, 0.05, 1) * 0.02, 0.88, 0.93), a)
    rough = np.where(man, 0.55 + 0.35 * collar, 0.9)
    x2 = X - WIDE / 4                              # the drain: bars across a hole
    dr = np.zeros((H, W), bool)
    dr[:H // 4, W // 2:] = True
    bars = st(np.abs(((y / 0.235) % 1) - 0.5), 0.2, 0.27)
    inner = 1 - st(np.maximum(np.abs(x2) / 0.82, np.abs(y) / 1.22), 0.98, 1.0)
    hole = inner * bars * st(np.abs(x2), 0.06, 0.08)
    c = np.where(dr[..., None], iron * 1.1 * (1 - 0.95 * hole)[..., None], c)
    h = np.where(dr, -0.05 * hole, h)
    a = np.where(dr, 1 - st(np.maximum(np.abs(x2) / 1.0, np.abs(y) / 1.42), 0.98, 1.0), a)
    low = Y > LONG / 2
    u = (X + WIDE / 2) / WIDE + noise(s + 5, 1.6, 0.1, 1.2) * 0.1
    dust = np.clip(1 - st(u, 0.05, 0.8), 0, 1)
    base = stony(s + 6, dust * 0.3)[0]
    sc, sh, cover = stones(s + 7, [(0.03, dust * 0.75, 0.01), (0.05, dust * 0.5, 0.02), (0.09, dust * 0.2, 0.03)],
                           GREY, base, np.zeros((H, W), F))
    c = np.where(low[..., None], sc, c)
    h = np.where(low, sh, h)
    a = np.where(low, np.clip(np.maximum(dust ** 1.3 * 0.9, cover * 0.95), 0, 1), a)
    for k in (1, 2, 3):
        g[k] = np.where(low, 0, g[k] * np.where(man, collar, 0))
    g[0] = c
    return finish(g, h, np.where(low, 0.95, rough), a, 0.03, 0.6)


LAYERS = [("asphalt", lambda: asphalt(0)), ("asphalt2", lambda: asphalt(1)), ("gravel", gravel), ("slabs", slabs),
          ("bank", bank), ("yard", yard), ("loose", loose), ("details", details)]
FINE = ("asphalt_04", "gravel_ground_01", "concrete_floor_worn_001")


def fine():
    """What is too small for the pictures of whole stretches."""
    out = []
    for name in FINE:
        d = os.path.join(os.environ["ORDNANCE_PHOTOS"], name)
        l = np.asarray(Image.open(d + "_diff_2k.jpg").convert("L"), F) / 255
        v = np.asarray(Image.open(d + "_nor_gl_2k.jpg").convert("RGB"), F) / 255
        n = l.shape[0]
        f = np.fft.fftfreq(n)[:, None] ** 2 + np.fft.rfftfreq(n)[None, :] ** 2
        high = 1 - np.exp(-2 * np.pi ** 2 * f * 9.0)                              # less than a centimetre

        def keep(a):
            return np.fft.irfft2(np.fft.rfft2(a) * high, s=(n, n))
        l = keep(l) / l.mean()
        k = 0.16 / max(l.std(), 0.01)
        out.append(np.dstack([0.5 + 0.5 * np.clip(l * min(k, 3.0), -1, 1), 0.5 + 0.5 * np.clip(keep(v[..., 0]) * 3, -1, 1), 0.5 + 0.5 * np.clip(keep(v[..., 1]) * 3, -1, 1)]))
    a = (np.concatenate(out) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGB").save(os.path.join(OUT, "road_d.jpg"), quality=88, subsampling=0)


def main():
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not only or "fine" in only:
        fine()
    if only == ["fine"]:
        return
    cf, nf = os.path.join(OUT, "road_c.png"), os.path.join(OUT, "road_n.png")
    size = (W * len(LAYERS), H)
    ca = Image.open(cf).copy() if only else Image.new("RGBA", size)
    na = Image.open(nf).copy() if only else Image.new("RGBA", size)
    ca, na = ca.crop((0, 0, *size)), na.crop((0, 0, *size))      # there may be more layers than last time
    for i, (name, f) in enumerate(LAYERS):
        if only and name not in only:
            continue
        c, n = f()
        ca.paste(c, (W * i, 0))
        na.paste(n, (W * i, 0))
        print(i, name, np.asarray(c).mean((0, 1)).round(), flush=True)
    ca.save(cf)
    na.save(nf)
    if "--preview" in sys.argv:
        c = np.asarray(ca, F) / 255
        n = np.asarray(na, F) / 255
        nx, ny = n[..., 3] * 2 - 1, n[..., 1] * 2 - 1
        light = np.clip((0.55 * nx + 0.35 * ny + 0.75 * np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))) / 0.95, 0, 2)
        v = c[..., :3] ** 2.2 * (0.35 + 0.8 * light)[..., None] * (0.55 + 0.6 * n[..., 0:1])
        v = v * c[..., 3:] + np.array([0.06, 0.1, 0.02], F) * (1 - c[..., 3:])
        Image.fromarray((np.clip(v * 1.5, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8)).save(os.path.join(tempfile.gettempdir(), "road_preview.png"))


if __name__ == "__main__":
    main()
