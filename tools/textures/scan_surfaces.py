"""Makes assets/textures/surf_*.png from scanned materials (ambientCG, CC0) laid over the shapes of make_textures.py.

    python -I tools/textures/scan_surfaces.py <folder with the unpacked materials>

The folder holds one directory per material (Bricks097, Concrete042A ...) with the 2K JPG pictures (the layers are drawn at 2048 px). They are not part of
the project. Colour stays a multiplier: every layer is brought to the same mean, so that one brick serves every brick wall.
"""
import glob
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ.setdefault("TEX_N", "2048")
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import make_textures as M  # noqa: E402
from make_textures import N, X, Y, blur, grey, lay, noise, norm, rgb, st  # noqa: E402

SRC = sys.argv[1:]   # several folders: the first that has a material wins (2K before 1K)


def load(name, kind, gamma=1.0, lin=False):
    f = [g for d in SRC for g in glob.glob(os.path.join(d, name, "*" + kind + ".jpg"))]
    if not f:
        return None
    im = Image.open(f[0]).convert("RGB")
    if im.size[0] != im.size[1]:   # some bricks come 2 : 1, they tile
        w, h = im.size
        sq = Image.new("RGB", (max(w, h),) * 2)
        for i in range(max(w, h) // w):
            for j in range(max(w, h) // h):
                sq.paste(im, (i * w, j * h))
        im = sq
    if im.size != (N, N):
        im = im.resize((N, N), Image.LANCZOS)
    a = np.asarray(im).astype(np.float64) / 255
    return a ** 2.2 if lin else a


class Scan:
    """c: colour against its mean, h: -2..2 height, n: normal x and y, r: roughness, o: occlusion."""

    def __init__(self, name, colour=1.0, contrast=1.0, flat=0.0, roll=(0, 0), turn=False, tile=1):
        c = load(name, "Color", lin=True)
        n = load(name, "NormalGL")
        h = load(name, "Displacement")
        r = load(name, "Roughness")
        o = load(name, "AmbientOcclusion")
        h = np.full((N, N), 0.5) if h is None else h[..., 0]
        r = np.full((N, N), 0.8) if r is None else r[..., 0]
        o = np.ones((N, N)) if o is None else o[..., 0]
        nx, ny = n[..., 0] * 2 - 1, n[..., 1] * 2 - 1
        if turn:   # a quarter: what ran along x runs along y
            c, h, r, o = (np.swapaxes(a, 0, 1) for a in (c, h, r, o))
            nx, ny = -np.swapaxes(ny, 0, 1), -np.swapaxes(nx, 0, 1)
        if tile > 1:
            pic = lambda a: np.tile(np.asarray(Image.fromarray(a.astype(np.float32)).resize((N // tile, N // tile), Image.BOX)), (tile, tile))
            c = np.stack([pic(c[..., i]) for i in range(3)], 2)
            h, r, o, nx, ny = (pic(a) for a in (h, r, o, nx, ny))
        c, h, r, o, nx, ny = (np.roll(a, roll, (0, 1)) for a in (c, h, r, o, nx, ny))
        if flat:   # big clouds in the picture would show how often it repeats
            g = c.mean(2)
            c = c / (1 + flat * (blur(g, 90) / g.mean() - 1))[..., None]
            o = o - flat * (blur(o, 90) - o.mean())   # the same clouds would come back in the shading
        c = c / c.mean((0, 1))
        l = c.mean(2, keepdims=True)
        c = l + (c - l) * colour
        self.c = np.clip(c, 0.02, 6) ** contrast
        self.c /= self.c.mean()
        self.h, self.r, self.o, self.nx, self.ny = (norm(h) if h.std() > 1e-6 else h * 0), r, o, nx, ny


def out(c, r, shape=None, size=2.0, scan=None, bump=1.0, cav=None):
    """Colour, roughness, a height in metres for what is built up by numbers, and the relief of a scan on top."""
    gx = gy = np.zeros((N, N))
    hh = np.full((N, N), 0.5)
    cv = np.full((N, N), 0.5)
    if shape is not None:
        px = size / N
        gx = (np.roll(shape, -1, 1) - np.roll(shape, 1, 1)) / (2 * px)
        gy = (np.roll(shape, -1, 0) - np.roll(shape, 1, 0)) / (2 * px)
        cv = cv + norm(shape - blur(shape, 10)) * 0.13
        hh = 0.5 + norm(shape) * 0.2
    if scan is not None:
        z = np.sqrt(np.clip(1 - scan.nx ** 2 - scan.ny ** 2, 0.05, 1))
        gx = gx - scan.nx / z * bump
        gy = gy + scan.ny / z * bump
        cv = cv + (norm(scan.h - blur(scan.h, 8)) * 0.1 if scan.h.any() else 0) + (scan.o - scan.o.mean()) * 0.8
        if shape is None:
            hh = 0.5 + scan.h * 0.2
    l = np.sqrt(gx * gx + gy * gy + 1)
    n = np.stack([cv, gy / l * 0.5 + 0.5, hh, -gx / l * 0.5 + 0.5], 2)
    c = np.clip(c * 0.5, 0, 1) ** (1 / 2.2)
    a = np.concatenate([c, np.clip(r, 0.03, 1)[..., None]], 2)
    print("   mean", np.round((c ** 2.2 * 2).mean((0, 1)), 2), "rough", round(float(np.mean(r)), 2))
    return [Image.fromarray((np.clip(i, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA") for i in (a, n)]


def over(fn, scan, share, bump=0.5, rough=0.5):
    """What make_textures builds by numbers, weathered like a scan."""
    t = fn()
    c = t.c * (1 + (scan.c - 1) * share)
    return out(c, t.r * (1 - rough) + (scan.r - scan.r.mean() + t.r.mean()) * rough, t.h, t.size, scan, bump)


worn = lambda **k: Scan("Metal062C", **{"colour": 0.0, **k})   # old paint: grain, dull patches, worn spots


# Aged and used, but kept up: the user's material references (2026-12-18). Every layer now carries its own wear:
# chips, rust runs, grain, peeled paint, soot, water stains. Colour stays a multiplier with mean 1.
RUST = [1.35, 0.62, 0.34]
RUSTD = [0.62, 0.34, 0.2]
GRIME = [0.66, 0.62, 0.56]


def rust_mask(seed, area=0.5):
    """Rust spots shaped like the ones on the scan of green paint, fewer of them."""
    a = load("PaintedMetal012", "Color")
    m = st(a[..., 0] - a[..., 1], 0.0, 0.16)
    m = np.roll(m, (seed * 331 % N, seed * 577 % N), (0, 1))
    return m * st(noise(600 + seed, 1, 12, 1.2), 1.0 - area * 2, 1.6 - area * 2)


def runs(m, length=40):
    """Rust and dirt run down below a spot: Y grows downwards in the picture."""
    return np.clip(blur(np.roll(m, round(length * 0.5 * M.K), 0), 1.5, length), 0, 1) * 1.6


def plain():
    s = worn(contrast=0.3, flat=0.6)
    c = lay(s.c, GRIME, M.streaks(501) * 0.28)
    chips = st(noise(502, 30, 600, 0.8), 2.3, 2.9)
    c = lay(c, [0.55, 0.53, 0.5], chips * 0.55)
    return out(c / c.mean(), np.clip(s.r * 0.35 + 0.4, 0, 1), scan=s, bump=0.4)


def sheet():
    t = M.sheet()
    s = worn(contrast=0.32, flat=0.55, roll=(300, 100))
    m = rust_mask(1, 0.35)
    l = t.c.mean(2, keepdims=True)
    t.c = l + (t.c - l) * 0.15   # the rust under the screws drawn by make_textures goes
    c = t.c * (1 + (s.c - 1) * 0.8)   # corrugated sheet: also asbestos, which does not rust, so only lichen and grime
    c = lay(c, [0.82, 0.84, 0.74], np.clip(m * 0.5, 0, 1))
    c = lay(c, GRIME, np.clip(M.streaks(511) * 0.35 + runs(m, 70) * 0.15, 0, 0.6))
    return out(c / c.mean(), t.r * 0.6 + (s.r - s.r.mean() + 0.5) * 0.4, t.h, t.size, s, 0.35)


def brick():
    s = Scan("Bricks097", colour=1.0, contrast=0.9, flat=0.45)   # old works brick: some burnt dark, soot, dusty mortar
    l = s.c.mean(2, keepdims=True)
    s.c = s.c * np.maximum(1.0, 0.45 / np.maximum(l, 0.05)) ** 0.4
    c = lay(s.c, GRIME, M.streaks(521) * 0.3)
    return out(c / c.mean(), np.clip(s.r, 0.78, 1), scan=s, bump=1.4)


def concrete():
    s = Scan("Concrete046", contrast=1.0, colour=0.35, flat=0.45)   # cast concrete: formwork, pores, water stains
    k = Scan("Concrete036", contrast=0.8, colour=0.8, flat=0.5)
    t = M.concrete()
    c = s.c * (1 + (k.c - 1) * 0.8) * (0.3 + 0.7 * t.c)
    c = lay(c, GRIME, M.streaks(531) * 0.35)
    return out(c / c.mean(), np.clip(s.r * 0.4 + 0.55, 0, 1), t.h, 4, s, 1.2)


def seam():
    s = worn(contrast=0.3, flat=0.55)   # seamed iron roof: trays of their own age, rust along the seams and laps
    t = M.seam()
    c = t.c * (1 + (s.c - 1) * 0.7)
    m = rust_mask(2, 0.3)
    c = lay(c, RUST, m * 0.7)
    c = lay(c, RUSTD, np.clip(runs(m, 90) * 0.3, 0, 0.45))
    return out(c / c.mean(), t.r * 0.6 + (s.r - s.r.mean() + 0.5) * 0.4, t.h, 4, s, 0.4)


def metal():
    s = worn(contrast=0.32, flat=0.55)   # painted steel: worn edges, rust spots and the runs below them
    m = rust_mask(3, 0.3)
    c = lay(s.c, RUST, m * 0.8)
    c = lay(c, RUSTD, np.clip(runs(m, 50) * 0.3, 0, 0.45))
    c = lay(c, [0.6, 0.58, 0.55], st(noise(541, 40, 700, 0.7), 2.4, 3.0) * 0.6)
    return out(c / c.mean(), np.clip(s.r * 0.35 + 0.3, 0, 1), scan=s, bump=0.45)


def bitumen():
    s = Scan("Asphalt033", colour=0.4, contrast=1.0, flat=0.5)   # roll felt: the laps every metre, patched, dusty
    j = 1 - st(np.minimum((Y * 4) % 1, 1 - (Y * 4) % 1), 0.004, 0.014)
    patch = st(noise(551, 2, 40, 1.3), 1.2, 1.5)
    c = s.c * (1 - 0.25 * j)[..., None] * (1 - 0.15 * patch)[..., None]
    c = lay(c, [1.15, 1.1, 1.02], M.streaks(552) * 0.2)
    return out(c / c.mean(), np.clip(s.r * 0.5 + 0.5, 0, 1), 0.006 * j, 4, s, 1.3)


def wood():
    s = Scan("Planks023B", colour=0.6, contrast=1.0, flat=0.4)   # weathered timber: grain, cracks, grey and brown boards
    k = Scan("WoodSiding009", colour=0.0, contrast=0.6, flat=0.6)
    c = s.c * (1 + (k.c - 1) * 0.3)
    c = lay(c, GRIME, M.streaks(561) * 0.25)
    return out(c / c.mean(), np.clip(s.r * 0.3 + 0.6, 0, 1), scan=s, bump=1.6)


def army():
    s = worn(contrast=0.2, flat=0.9, roll=(500, 300))
    g = Scan("Metal025", colour=0.5, contrast=0.16, flat=0.8)
    f = noise(402, 60, 512, 0.5)
    return out(s.c * g.c, np.clip(0.72 + 0.1 * (s.r - s.r.mean()) + 0.03 * f, 0, 1), 0.0007 * f + 0.0006 * noise(403, 6, 80, 1.0), 2, s, 0.3)


def track():
    return over(M.track, Scan("Metal025", colour=0.6, contrast=0.35), 1.0, 0.8)


def rust():
    s = Scan("Metal025", colour=0.5, contrast=0.6, flat=0.55)   # the blue paint left on the scan read as pale blue stains
    return out(s.c, np.clip(s.r * 0.5 + 0.45, 0, 1), scan=s, bump=1.2)


def yard():
    s = Scan("Concrete047A", colour=0.45, contrast=0.9, flat=0.6)   # poured concrete: grain, worn patches
    t = M.yard()
    c = s.c * (0.3 + 0.7 * t.c)
    return out(c / c.mean(), np.clip(s.r * 0.4 + 0.52, 0, 1), t.h * 1.4, 4, s, 1.1)


def roller():
    return over(M.roller, worn(contrast=0.3, flat=0.9, roll=(80, 600)), 0.6, 0.3)


def louver():
    return over(M.louver, worn(contrast=0.3, flat=0.9), 0.6, 0.2)


def tiles():
    return over(M.tiles, Scan("Concrete036", contrast=0.8, flat=0.6), 0.8, 0.5)


def canvas():
    s = Scan("Fabric066", contrast=1.0, colour=1.0)
    fold = noise(151, 1, 10, 1.5, ax=2.2)
    return out(s.c * (1 + 0.08 * fold + 0.05 * noise(152, 3, 60, 1.2))[..., None], np.clip(s.r * 0.3 + 0.65, 0, 1), 0.010 * fold, 1, s, 1.0)


def brickw():
    s = Scan("Bricks060", colour=0.9, contrast=1.0, flat=0.45)   # silicate brick: dusty joints, soot and rain
    c = lay(s.c, GRIME, M.streaks(571) * 0.35)
    return out(c / c.mean(), np.clip(s.r * 0.4 + 0.55, 0, 1), scan=s, bump=1.3)


def plaster():
    """Painted plaster, chalky, with a few places where the paint is gone."""
    s = Scan("Plaster003", colour=0.3, contrast=0.9, flat=0.5)
    p = Scan("PaintedPlaster016", colour=0.5, contrast=0.8, flat=0.4)
    c = s.c * (1 + (p.c - 1) * 0.3)
    c = lay(c, GRIME, M.streaks(581) * 0.35)
    return out(c / c.mean(), np.clip(s.r * 0.3 + 0.62, 0, 1), scan=s, bump=1.2)


def panel():
    """Precast wall of a Soviet hall: panels of 6 x 1.2 m with pebbles in the face and putty in the joints, 6 m tile."""
    s = Scan("Concrete037", contrast=1.0, colour=0.7, flat=0.7, tile=4)
    k = Scan("Concrete036", contrast=0.8, colour=0.8)
    jy = np.minimum((Y * 5) % 1, 1 - (Y * 5) % 1) * 1.2
    jx = np.minimum(X, 1 - X) * 6
    d = np.minimum(jx, jy) + noise(405, 20, 300, 0.9) * 0.0016
    j = 1 - st(d, 0.012, 0.026)
    near = 1 - st(d, 0.0, 0.14)
    row = np.floor(Y * 5).astype(int) % 5
    tone = np.random.default_rng(406).random(5)[row]   # each panel row cast on its own day
    wet = st(noise(407, 3, 200, 0.9, ax=12) + noise(408, 1, 10, 1.2) * 0.6 + (0.5 - (Y * 5) % 1) * 0.9, 0.2, 2.4)
    c = s.c * (1 + (k.c - 1) * 0.6) * (0.82 + 0.36 * tone)[..., None]
    c = lay(c, [0.5, 0.47, 0.42], wet * 0.6 + near * 0.15)
    c = lay(c, [0.62, 0.6, 0.56], j * 0.75)
    return out(c / c.mean(), np.clip(s.r * 0.3 + 0.65, 0, 1), -0.014 * j, 6, s, 0.7)


def diamond():
    s = Scan("DiamondPlate008C", contrast=1.1, colour=0.8, flat=0.5)
    return out(s.c, np.clip(s.r * 0.6 + 0.2, 0, 1), scan=s, bump=1.0)


def ballast():
    s = Scan("Gravel026", contrast=0.9, colour=0.9, flat=0.5)
    return out(s.c, np.full((N, N), 0.92), scan=s, bump=1.2)


def render():
    """Old render and stone: smooth, faded, rain-stained, dirty low down on the ledges."""
    s = Scan("Plaster002", contrast=1.0, colour=0.3, flat=0.5)
    p = Scan("PaintedPlaster016", colour=0.3, contrast=0.7, flat=0.5, roll=(700, 300))
    c = s.c * (1 + (p.c - 1) * 0.25)
    c = lay(c, GRIME, M.streaks(409) * 0.4)
    c = lay(c, [0.8, 0.76, 0.7], st(noise(591, 2, 30, 1.4), 0.6, 1.6) * 0.3)
    return out(c / c.mean(), np.clip(s.r * 0.35 + 0.6, 0, 1), scan=s, bump=1.2)


LAYERS = [plain, sheet, brick, concrete, seam, metal, bitumen, wood, army, track, rust, yard, roller, louver, tiles, canvas,
          brickw, plaster, panel, diamond, ballast, render]

if __name__ == "__main__":
    ca = Image.new("RGBA", (N, N * len(LAYERS)))
    na = Image.new("RGBA", (N, N * len(LAYERS)))
    for i, f in enumerate(LAYERS):
        print(i, f.__name__)
        c, n = f()
        ca.paste(c, (0, N * i))
        na.paste(n, (0, N * i))
    ca.save(os.path.join(M.OUT, "surf_c.png"))
    na.save(os.path.join(M.OUT, "surf_n.png"))
