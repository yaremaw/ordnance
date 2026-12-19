"""What lies around: stones, logs, scrap, pallets, barrels and the like, all in one file, every thing a part of its own.

They stand in a row ten metres apart, so that they do not shade each other. ClutterField puts them on the land and
bakes all that stand in one square into one mesh; how many of each and where is in scripts/data/clutter_rules.gd.
"""
import math

from kit import Model

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


class Row:
    """Every call starts the next thing."""

    def __init__(self, m):
        self.m, self.n = m, 0

    def __call__(self, name):
        x = self.n * 10.0
        self.n += 1
        self.m.part(name, (x, 0, 0)).at(x, 0, 0)
        return self.m


def stone(m, x, y, s, flat=0.8, c="rock", n=12):
    r = m.rnd
    m.hull([(x + r.uniform(-1, 1) * s, y + r.uniform(-1, 1) * 0.8 * s, r.uniform(-0.25, flat) * s) for _ in range(n)], c)


def trunk(m, p0, p1, r0, r1, c="trunk", cut="wood", seg=8):
    """A piece of a tree: bark, and the wood where it was sawn or broken."""
    m.tube(p0, p1, r0, c, r1, seg=seg, caps=False)
    d = [b - a for a, b in zip(p0, p1)]
    l = math.sqrt(sum(q * q for q in d))
    for p, r, s in ((p0, r0, -1), (p1, r1, 1)):
        if r > 0.05:
            e = [a + b / l * 0.012 * s for a, b in zip(p, d)]
            m.tube([a - b / l * 0.05 * s for a, b in zip(p, d)], e, r * 0.93, cut, seg=seg)


def slab(m, x, y, z, sx, sy, t, c, rz=0.0, rx=0.0, ry=0.0):
    """A thin plate or beam lying at an angle."""
    ca, sa = math.cos(math.radians(rz)), math.sin(math.radians(rz))
    tx, ty = math.tan(math.radians(ry)), math.tan(math.radians(rx))
    pts = []
    for a in (-1, 1):
        for b in (-1, 1):
            for k in (0, 1):
                u, v = a * sx / 2, b * sy / 2
                pts.append((x + u * ca - v * sa, y + u * sa + v * ca, max(0.0, z + u * tx + v * ty) + k * t))
    m.hull(pts, c)


def beam(m, x, y, z, l, rz, c="rust", ry=0.0):
    for dz, w, t in ((0, 0.16, 0.025), (0.025, 0.02, 0.15), (0.175, 0.16, 0.025)):
        slab(m, x, y, z + dz, l, w, t, c, rz, ry=ry)


def pallet(m, x, y, z, rz=0, c="wood"):
    old = m.push(x, y, z, rz)
    for k in (-0.5, 0, 0.5):
        m.box(0, k * 0.9, 0, 1.2, 0.1, 0.1, "woodd", step=9)
    for i in range(5):
        m.box(-0.5 + i * 0.25, 0, 0.1, 0.16, 1.0, 0.03, c, step=9)
    m.pop(old)


def barrel(m, x, y, z=0.0, c="rust", lying=None):
    if lying is None:
        m.cyl(x, y, z, 0.29, 0.88, c, seg=10)
        for k in (0.3, 0.58):
            m.cyl(x, y, z + k, 0.305, 0.03, c, seg=10)
        m.cyl(x, y, z + 0.865, 0.25, 0.018, "dark", seg=10)
    else:
        a = math.radians(lying)
        dx, dy = math.cos(a), math.sin(a)
        m.tube((x - dx * 0.44, y - dy * 0.44, z + 0.29), (x + dx * 0.44, y + dy * 0.44, z + 0.29), 0.29, c, seg=10)
        for k in (-0.14, 0.14):
            m.tube((x + dx * (k - 0.015), y + dy * (k - 0.015), z + 0.29), (x + dx * (k + 0.015), y + dy * (k + 0.015), z + 0.29), 0.305, c, seg=10)


def tyre(m, x, y, z, r=0.5, w=0.28):
    n = 12
    for (a, za), (b, zb) in (((r * 0.6, 0.03), (r * 0.92, 0)), ((r * 0.92, 0), (r, 0.06)), ((r, 0.06), (r, w - 0.06)), ((r, w - 0.06), (r * 0.92, w)), ((r * 0.92, w), (r * 0.6, w - 0.03)), ((r * 0.6, w - 0.03), (r * 0.6, 0.03))):
        for i in range(n):
            t0, t1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
            m._face([(x + math.cos(t) * q, y + math.sin(t) * q, z + h) for q, h, t in ((a, za, t0), (a, za, t1), (b, zb, t1), (b, zb, t0))][::-1], "rubber")


@model
def clutter():
    m = Model("clutter")
    r = m.rnd
    p = Row(m)
    # ----------------------------------------------------------------- nature --
    for k, n in (("pebbles_a", 5), ("pebbles_b", 7), ("pebbles_c", 4)):
        p(k)
        for _ in range(n):
            stone(m, r.gauss(0, 0.5), r.gauss(0, 0.5), r.uniform(0.07, 0.2), n=8)
    for k, s, f in (("rock_a", 0.75, 0.75), ("rock_b", 0.55, 1.1), ("rock_c", 1.1, 0.55), ("rock_d", 0.9, 0.9)):
        p(k)
        stone(m, 0, 0, s, f, n=20)
        stone(m, s * 1.1, s * 0.5, s * 0.42, n=12)
        if k != "rock_b":
            stone(m, -s * 0.9, -s * 0.7, s * 0.28, n=10)
    p("log_a")
    trunk(m, (-2.6, 0, 0.2), (2.4, 0.3, 0.16), 0.24, 0.15)
    trunk(m, (0.9, 0.2, 0.2), (1.7, 1.0, 0.62), 0.07, 0.04, seg=5)
    trunk(m, (1.7, 0.2, 0.2), (2.4, -0.5, 0.5), 0.06, 0.03, seg=5)
    p("log_b")   # rotten, in two pieces
    trunk(m, (-1.9, -0.1, 0.17), (0.2, 0.1, 0.15), 0.27, 0.24, "woodd", "dirt")
    trunk(m, (0.55, 0.25, 0.13), (2.3, -0.15, 0.1), 0.22, 0.13, "woodd", "dirt")
    p("log_c")   # fallen with its root
    trunk(m, (-2.2, 0, 0.55), (4.2, 0.2, 0.18), 0.3, 0.12)
    for i in range(9):
        a = i * 0.7
        m.tube((-2.2, 0, 0.55), (-2.55 - r.uniform(0, 0.25), math.cos(a) * r.uniform(0.6, 1.0), max(0.02, 0.6 + math.sin(a) * r.uniform(0.5, 0.9))), 0.1, "trunk", 0.03, seg=4, caps=False)
    for x, dy, dz in ((1.6, 0.9, 0.7), (2.3, -0.9, 0.5), (3.0, 0.7, 0.6)):
        m.tube((x, 0.12, 0.3), (x + 0.7, 0.12 + dy, 0.3 + dz), 0.05, "trunk", 0.02, seg=4, caps=False)
    for k, q, h in (("stump_a", 0.3, 0.45), ("stump_b", 0.22, 0.7)):
        p(k)
        trunk(m, (0, 0, -0.1), (0, 0, h), q * 1.15, q)
        for i in range(5):
            a = i * 1.26 + 0.3
            m.tube((math.cos(a) * q * 0.6, math.sin(a) * q * 0.6, 0.22), (math.cos(a) * q * 2.3, math.sin(a) * q * 2.3, -0.04), q * 0.42, "trunk", q * 0.12, seg=5, caps=False)
    p("log_pile")
    for row, n in ((0, 5), (1, 4), (2, 3)):
        for i in range(n):
            e = r.uniform(-0.2, 0.2)
            trunk(m, (-1.7 + e, (i - (n - 1) / 2) * 0.46, 0.23 + row * 0.39), (1.7 + e, (i - (n - 1) / 2) * 0.46, 0.23 + row * 0.39), 0.225, 0.2)
    # ------------------------------------------------------------------ scrap --
    p("scrap_a")   # a heap of sheets and beams
    for i in range(9):
        slab(m, r.gauss(0, 0.7), r.gauss(0, 0.6), 0.02 + i * 0.07, r.uniform(0.9, 1.9), r.uniform(0.5, 1.1), 0.03, ("rust", "steel", "rust", "red", "roofr")[i % 5], r.uniform(0, 180), r.uniform(-14, 14), r.uniform(-14, 14))
    for i in range(4):
        beam(m, r.gauss(0, 0.5), r.gauss(0, 0.4), 0.3 + 0.12 * i, r.uniform(1.8, 2.8), r.uniform(0, 180), "rust", r.uniform(-12, 12))
    p("scrap_b")   # turnings and cast pieces against a low heap
    m.hull([(r.gauss(0, 0.9), r.gauss(0, 0.7), abs(r.gauss(0, 0.3))) for _ in range(26)], "rust")
    for i in range(7):
        a = r.uniform(0, 6.3)
        x, y = math.cos(a) * r.uniform(0.3, 1.2), math.sin(a) * r.uniform(0.3, 1.0)
        m.tube((x, y, 0.3), (x + r.uniform(-0.5, 0.5), y + r.uniform(-0.5, 0.5), r.uniform(0.35, 0.8)), r.uniform(0.07, 0.2), ("steel", "rust", "dark")[i % 3], seg=8)
    p("scrap_c")   # offcuts of pipe and girders laid side by side
    for i in range(6):
        e = r.uniform(-0.3, 0.3)
        m.tube((-1.6 + e, -0.9 + i * 0.26, 0.11), (1.5 + e, -0.9 + i * 0.26 + r.uniform(-0.05, 0.05), 0.11), 0.11, "rust" if i % 3 else "steel", seg=8)
    for i in range(3):
        beam(m, r.uniform(-0.2, 0.2), 0.75 + i * 0.22, 0.0, 2.6, r.uniform(-3, 3))
    beam(m, 0, -0.3, 0.24, 2.2, 12)
    p("scrap_bin")   # open steel box with scrap
    for x, y, sx, sy in ((0, -0.8, 2.6, 0.06), (0, 0.8, 2.6, 0.06), (-1.27, 0, 0.06, 1.6), (1.27, 0, 0.06, 1.6)):
        m.box(x, y, 0.1, sx, sy, 1.0, "rollerg", step=9)
    for x in (-0.9, 0.9):
        m.box(x, 0, 0, 0.14, 1.6, 0.1, "dark", step=9)
        for y in (-0.85, 0.85):
            m.box(x, y, 0.1, 0.1, 0.06, 1.0, "rollerg", step=9)
    m.hull([(r.uniform(-1.2, 1.2), r.uniform(-0.74, 0.74), r.uniform(0.55, 1.0)) for _ in range(22)], "rust")
    for i in range(3):
        beam(m, r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3), 0.95, 1.7, r.uniform(-30, 30), "rust", r.uniform(3, 14))
    # ----------------------------------------------------------------- debris --
    p("rubble_a")   # broken concrete with its bars
    for i in range(8):
        stone(m, r.gauss(0, 0.7), r.gauss(0, 0.6), r.uniform(0.2, 0.5), 0.6, ("conc", "concd", "concl")[i % 3], 9)
    for i in range(5):
        x, y = r.gauss(0, 0.6), r.gauss(0, 0.5)
        m.tube((x, y, 0.2), (x + r.uniform(-0.6, 0.6), y + r.uniform(-0.6, 0.6), r.uniform(0.4, 0.8)), 0.013, "rust", seg=4)
    p("rubble_b")   # bricks
    m.hull([(r.gauss(0, 0.55), r.gauss(0, 0.5), abs(r.gauss(0, 0.2))) for _ in range(20)], "dirt")
    for i in range(22):
        slab(m, r.gauss(0, 0.65), r.gauss(0, 0.6), max(0.0, 0.34 - 0.2 * abs(r.gauss(0, 1))), 0.25, 0.12, 0.07, ("brick", "brickd", "brickl")[i % 3], r.uniform(0, 180), r.uniform(-20, 20), r.uniform(-20, 20))
    p("pipes")   # a stack between stakes
    for row, n in ((0, 5), (1, 4), (2, 3)):
        for i in range(n):
            y, z, e = (i - (n - 1) / 2) * 0.44, 0.32 + row * 0.38, r.uniform(-0.15, 0.15)
            m.tube((-2.2 + e, y, z), (2.2 + e, y, z), 0.215, "steel" if (i + row) % 3 else "rust", seg=10, caps=False)
            for s in (-1, 1):
                m.tube((s * 2.2 + e - 0.06 * s, y, z), (s * 2.2 + e - 0.05 * s, y, z), 0.2, "black", seg=10)
    for x in (-1.4, 1.4):
        m.box(x, 0, 0, 0.14, 2.4, 0.1, "woodd", step=9)
        for y in (-1.15, 1.15):
            m.box(x, y, 0, 0.1, 0.1, 1.2, "woodd", step=9)
    # ---------------------------------------------------- pallets and barrels --
    p("pallets_a")
    for i in range(7):
        pallet(m, r.uniform(-0.06, 0.06), r.uniform(-0.05, 0.05), i * 0.135, r.uniform(-4, 4), "wood" if i % 3 else "woodd")
    p("pallets_b")
    for i in range(4):
        pallet(m, -0.7, r.uniform(-0.05, 0.05), i * 0.135, r.uniform(-5, 5))
    for i in range(9):
        pallet(m, 0.75, 0.1 + r.uniform(-0.05, 0.05), i * 0.135, 90 + r.uniform(-4, 4), "woodd" if i % 4 == 1 else "wood")
    p("pallets_c")   # thrown on a heap
    for i, (x, y, a) in enumerate(((0, 0, 10), (0.3, 0.5, 55), (-0.4, 0.2, 100))):
        pallet(m, x, y, i * 0.14, a, "woodd")
    slab(m, 0.9, -0.5, 0.02, 1.2, 0.13, 0.03, "wood", 30)
    slab(m, -0.9, 0.9, 0.02, 1.1, 0.13, 0.03, "wood", 100)
    p("barrels_a")
    for x, y, c in ((-0.35, 0, "signal"), (0.3, 0.1, "signal"), (-0.05, 0.58, "rust"), (0.62, 0.66, "rollerg")):
        barrel(m, x, y, 0, c)
    p("barrels_b")
    barrel(m, 0, 0, 0, "rust")
    barrel(m, 0.68, -0.1, 0, "warn")
    barrel(m, 0.2, 0.75, 0, "rust", 25)
    p("barrels_c")   # on pallets
    for px in (-0.65, 0.65):
        pallet(m, px, 0, 0, 0)
        for x in (-0.29, 0.29):
            for y in (-0.22, 0.36):
                if not (px > 0 and x > 0 and y > 0):
                    barrel(m, px + x, y - 0.05, 0.13, "signal" if px < 0 else "rollerg")
    # ---------------------------------------------------------- old equipment --
    p("boiler")
    m.tube((-2.0, 0, 1.0), (2.0, 0, 1.0), 0.85, "rust", seg=16)
    for x in (-2.0, -0.7, 0.7, 2.0):
        m.tube((x - 0.04, 0, 1.0), (x + 0.04, 0, 1.0), 0.88, "dark", seg=16)
    m.cyl(0.9, 0, 1.75, 0.22, 0.5, "rust", seg=10).cyl(-0.9, 0, 1.8, 0.12, 0.35, "steel", seg=8)
    for x in (-1.3, 1.3):
        m.box(x, 0, 0, 0.3, 1.5, 0.35, "woodd", step=9)
    p("gearbox")   # worn out machine part on beams
    m.cbox(0, 0, 0.18, 1.5, 0.9, 0.8, "machineb", 0.06).cbox(0.2, 0, 0.95, 0.9, 0.7, 0.3, "machineb", 0.06)
    m.tube((-1.15, 0, 0.62), (1.1, 0, 0.62), 0.1, "steel", seg=8).tube((-1.2, 0, 0.62), (-1.02, 0, 0.62), 0.42, "rust", seg=14)
    for y in (-0.35, 0.35):
        m.box(0, y, 0, 2.0, 0.18, 0.18, "woodd", step=9)
    p("wheelsets")   # of railway wagons
    for k in range(3):
        y = -1.0 + k * 1.0
        m.tube((-1.0, y, 0.46), (1.0, y, 0.46), 0.085, "rust", seg=8)
        for x in (-0.75, 0.75):
            m.tube((x - 0.06, y, 0.46), (x + 0.06, y, 0.46), 0.46, "rust", seg=16)
    p("tyres")
    for i in range(4):
        tyre(m, r.uniform(-0.05, 0.05), r.uniform(-0.05, 0.05), i * 0.29)
    for i in range(2):
        tyre(m, 1.1, 0.3, i * 0.29)
    p("drum_a")   # cable drum
    for s in (-1, 1):
        m.tube((s * 0.42 - 0.03, 0, 0.8), (s * 0.42 + 0.03, 0, 0.8), 0.8, "wood", seg=18)
    m.tube((-0.4, 0, 0.8), (0.4, 0, 0.8), 0.5, "black", seg=14)
    p("drum_b")   # on its side, empty
    for z in (0.0, 0.72):
        m.cyl(0, 0, z, 0.7, 0.06, "woodd", seg=18)
    m.cyl(0, 0, 0.05, 0.3, 0.7, "woodd", seg=10)
    # --------------------------------------------------- beside road and rail --
    p("barrier")
    old = [(0.3, 0.0), (0.28, 0.12), (0.12, 0.35), (0.09, 0.82)]
    m.hull([(x, s * w, z) for x in (-1.45, 1.45) for s in (-1, 1) for w, z in old[:2]], "conc", bev=0.02)
    m.hull([(x, s * w, z) for x in (-1.45, 1.45) for s in (-1, 1) for w, z in old[1:3]], "conc")
    m.hull([(x, s * w, z) for x in (-1.45, 1.45) for s in (-1, 1) for w, z in old[2:]], "concl", bev=0.02)
    p("slabs")   # road slabs in a stack
    for i in range(4):
        m.box(r.uniform(-0.05, 0.05), r.uniform(-0.05, 0.05), 0.08 + i * 0.22, 3.0, 1.5, 0.14, "concl" if i % 2 else "conc", step=2, bottom=True)
        for x in (-1.0, 1.0):
            m.box(x, 0, i * 0.22, 0.1, 1.5, 0.08, "woodd", step=9)
    p("km_post")
    m.box(0, 0, 0, 0.16, 0.16, 1.1, "concl", step=9).box(0, 0, 1.1, 0.5, 0.05, 0.34, "frame", step=9, bottom=True)
    p("sleepers")
    for row in range(4):
        for i in range(5):
            if row % 2 == 0:
                m.box(r.uniform(-0.06, 0.06), (i - 2) * 0.5, row * 0.17, 2.5, 0.26, 0.15, "woodd", step=9)
            else:
                m.box((i - 2) * 0.5, r.uniform(-0.06, 0.06), row * 0.17, 0.26, 2.5, 0.15, "woodd", step=9)
    p("rails")
    for i in range(5):
        for z, w, h in ((0.16, 0.15, 0.02), (0.18, 0.02, 0.1), (0.28, 0.07, 0.04)):
            m.box(r.uniform(-0.1, 0.1), (i - 2) * 0.2, z, 6.0, w, h, "rust", step=9)
    for x in (-2, 0, 2):
        m.box(x, 0, 0, 0.2, 1.3, 0.16, "woodd", step=9)
    p("relay_box")
    m.box(0, 0, 0, 1.0, 0.6, 0.25, "concd", step=9).box(0, 0, 0.25, 0.9, 0.5, 1.25, "grey", step=9).box(0, 0, 1.5, 1.0, 0.6, 0.06, "dark", step=9, bottom=True)
    m.box(0, -0.26, 0.35, 0.02, 0.02, 1.05, "dark", step=9).box(0.12, -0.27, 0.85, 0.04, 0.03, 0.14, "steel", step=9)
    return m
