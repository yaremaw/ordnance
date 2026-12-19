"""The self-propelled gun: a 2S3 Akatsiya after photographs. spg_m: the 2S3M with more on it.

Engine and sprockets in front, six road wheels with wider gaps between the first three, four return rollers, a large
cast and welded turret at the back with the 152 mm gun D-22. The physics in scripts/play/rover.gd uses the same numbers.
"""
import math

from mathutils import Vector

import soviet_kit as sk
from soviet_kit import TAU, crate, facing, headlight, loft, loop, row, scope, sheet, slab, wire
from vehicles import P, REG, _track

TX, TW = 1.36, 0.46
R, HUB = 0.335, 0.38
WHEELS = (2.28, 1.33, 0.36, -0.47, -1.30, -2.13)
SPROCKET = (3.02, 0.73, 0.305)
IDLER = (-2.96, 0.66, 0.26)
ROLLERS = ((2.02, 0.90, 0.10), (0.82, 0.90, 0.10), (-0.42, 0.90, 0.10), (-1.80, 0.88, 0.10))
RING = (-1.15, 1.72)
GUN = (0.30, 2.22)
MUZZLE = 4.40
W, OUT = 1.10, 1.50          # half the width between the tracks and above them
FENDER, ROOF = 1.10, 1.70
TOP, FRONT = 0.95, 3.30      # the roof starts to fall here and ends at the front plate


def running_gear(m):
    for s in (-1, 1):
        x, n = s * TX, "lr"[s > 0]
        if getattr(m, "split", False):
            m.part("track_" + n)
        _track(m, x, TW, sk.outline((IDLER, SPROCKET), WHEELS, HUB, R, ROLLERS, n=6))
        for i, y in enumerate(WHEELS):
            sk.rotor(m, "wheel_%s%d" % (n, i), x, y, HUB)
            sk.track_wheel(m, x, y, HUB, s, R, 0.36, 8, 0.05, 0.055, 0.40, 16, True)
        sk.rotor(m, "cog_%s0" % n, x, *IDLER[:2])
        sk.idler(m, x, *IDLER[:2], s, IDLER[2], 0.34, 8, lite=True)
        sk.rotor(m, "cog_%s1" % n, x, *SPROCKET[:2])
        sk.sprocket(m, x, *SPROCKET[:2], s, SPROCKET[2], 0.32, 15, lite=True)
        m.spinning(None, 0).part("body")
        for y, z, r in ROLLERS:
            sk.roller(m, x, y, z, s, r, 0.14, s * W, True)
        for y in WHEELS:
            m.tube((s * W, y + 0.24, 0.54), (s * 1.18, y, HUB), 0.05, "framed", seg=5, caps=False)
        m.tube((s * W, *SPROCKET[:2]), (s * 1.18, *SPROCKET[:2]), 0.25, "plain", 0.18, seg=12, mat=P)


def deck(x, y, h=0.0):
    """Point on the roof of the hull, h above it."""
    z = ROOF if y < TOP else ROOF + (1.16 - ROOF) * (y - TOP) / (FRONT - TOP)
    return Vector((x, y, z)) + (Vector((0, 0, 1)) if y < TOP else N) * h


N = Vector((0, ROOF - 1.16, FRONT - TOP)).normalized()


def hull(m, more=False):
    m.hull([(x, y, z) for x in (-W, W) for y, z in ((3.36, 0.74), (3.40, 1.15), (2.96, 0.44), (-3.30, 0.44), (-3.50, 0.70), (-3.50, 1.15))], "plain", P, 0.02)
    m.hull([(s * OUT, y, z) for s in (-1, 1) for y, z in ((FRONT - 0.15, FENDER), (TOP, ROOF), (-3.46, ROOF), (-3.50, FENDER))] + [(s * 1.12, FRONT, 1.16) for s in (-1, 1)] + [(s * 1.12, FRONT, FENDER) for s in (-1, 1)], "plain", P, 0.02)
    # front plate with its welded ribs
    for x in (-0.84, -0.5, -0.17, 0.17, 0.5, 0.84):
        slab(m, [(x - 0.02, 3.40, 1.12), (x + 0.02, 3.40, 1.12), (x + 0.02, 3.365, 0.76), (x - 0.02, 3.365, 0.76)], (0, 1, -0.1), 0.05)
    for z in (0.92, 1.06):
        slab(m, [(-0.72, 3.385, z), (0.72, 3.385, z), (0.72, 3.385, z + 0.035), (-0.72, 3.385, z + 0.035)], (0, 1, 0), 0.03)
    slab(m, [(x, *q) for x, q in ((-W, (3.34, 1.17)), (W, (3.34, 1.17)), (W, (3.41, 1.14)), (-W, (3.41, 1.14)))], N, 0.015)
    for s in (-1, 1):
        # track guard, round over the sprocket
        a, b = sorted((s * 1.10, s * 1.62))
        sheet(m, [(-3.62, FENDER - 0.02), (2.66, FENDER)], a, b)
        bow = [(2.66, FENDER), (2.95, 1.13), (3.20, 1.10), (3.40, 1.00), (3.52, 0.84), (3.55, 0.68)]
        sheet(m, bow, a, b)
        wire(m, [(s * 1.62, y, z) for y, z in bow], 0.016, "plain", 4)
        wire(m, [(s * 1.30, y, z + 0.01) for y, z in bow], 0.014, "plain", 4)
        slab(m, [(s * 1.12, -3.62, 1.08), (s * 1.62, -3.62, 1.08), (s * 1.62, -3.70, 0.80), (s * 1.12, -3.70, 0.80)], (0, -1, 0.3), 0.012, sk.DARKG)
        sk.eye(m, (s * 1.18, 3.24, 1.10), 0.06, 0.016)
        headlight(m, (s * 1.28, 2.98, 1.26), 0.085, 0.05, "plain", "cream" if s > 0 else "black")
        m.tube((s * 1.28, 2.95, 1.10), (s * 1.28, 2.95, 1.20), 0.025, "plain", seg=5, mat=P)
        sk.hook(m, (s * 0.96, 3.37, 0.80), (0, 1, -0.1), (0, 0, -1), 0.9)
        # side: bolted covers, a hatch, handles
        for y, z0, z1, w in ((0.45, 1.22, 1.62, 0.36), (1.12, 1.20, 1.44, 0.28), (-0.35, 1.24, 1.54, 0.40)):
            q = [(s * OUT, y - w / 2, z0), (s * OUT, y + w / 2, z0), (s * OUT, y + w / 2, z1), (s * OUT, y - w / 2, z1)]
            slab(m, q, (s, 0, 0), 0.022)
            for zz in (z0 + 0.04, z1 - 0.04):
                row(m, (s * (OUT + 0.022), y - w * 0.42, zz), (s * (OUT + 0.022), y + w * 0.42, zz), 3, (s, 0, 0), 0.014)
        row(m, (s * 1.46, -2.2, 1.12), (s * 1.46, 2.5, 1.12), 8, (0, 0, 1), 0.016)
        row(m, deck(s * 1.42, 2.9, 0.002), deck(s * 1.42, 1.1, 0.002), 8, N, 0.016)
        for y in (-0.9, -1.75, -2.6):
            crate(m, s * 1.55, y, FENDER, 0.16, 0.72, 0.30, 0 if s > 0 else 180, 1, "plain", 0.015, 1)
        m.tube((s * 1.25, -3.52, 1.30), (s * 1.25, -3.56, 1.30), 0.05, "warn", seg=8)
    # engine on the right: louvres, fan grille, exhaust; driver on the left; splash boards
    for (x0, x1, y0, y1), n in (((0.18, 1.18, 2.72, 2.06), 4), ((0.30, 1.22, 1.46, 0.98), 4)):
        p = [deck(x0, y0), deck(x1, y0), deck(x1, y1), deck(x0, y1)]
        slab(m, p, N, 0.05)
        for i in range(n):
            u, v = (i + 0.2) / n, (i + 0.75) / n
            facing(m, [deck(x0 + 0.05, y0 + (y1 - y0) * u, 0.051), deck(x1 - 0.05, y0 + (y1 - y0) * u, 0.051), deck(x1 - 0.05, y0 + (y1 - y0) * v, 0.085), deck(x0 + 0.05, y0 + (y1 - y0) * v, 0.085)], "plain", (0, 0, 0), P)
            facing(m, [deck(x0 + 0.05, y0 + (y1 - y0) * v, 0.051), deck(x1 - 0.05, y0 + (y1 - y0) * v, 0.051), deck(x1 - 0.05, y0 + (y1 - y0) * v, 0.085), deck(x0 + 0.05, y0 + (y1 - y0) * v, 0.085)], "black", (0, 9, 0))
        row(m, deck(x0 + 0.03, y0 - 0.02, 0.05), deck(x1 - 0.03, y0 - 0.02, 0.05), 6, N, 0.014)
    slab(m, [deck(-0.95, 3.02), deck(0.95, 3.02), deck(0.95, 2.98), deck(-0.95, 2.98)], N, 0.11)
    slab(m, [deck(0.30, 1.96), deck(1.16, 1.96), deck(1.16, 1.58), deck(0.30, 1.58)], N, 0.05)
    c = deck(-0.80, 1.62)
    m.tube(c, c + N * 0.045, 0.33, "plain", 0.30, 18, P)
    m.tube(c + N * 0.045, c + N * 0.06, 0.07, "steel", seg=8)
    for x, rz in ((-1.02, 12), (-0.66, -10)):
        p = deck(x, 2.04)
        scope(m, p.x, p.y, p.z - 0.01, rz, 0.24, 0.14, 0.13)
    # travel lock of the gun, folded down: a ring on two legs
    c = deck(-0.02, 1.86, 0.09)
    u, v = Vector((1, 0, 0)), N.cross(Vector((1, 0, 0)))
    pts = [c + u * math.cos(TAU * k / 12) * 0.17 + v * math.sin(TAU * k / 12) * 0.17 for k in range(13)]
    wire(m, pts, 0.032, "plain", 5)
    for x in (-0.15, 0.15):
        wire(m, [c + u * x - v * 0.08, deck(x * 1.9, 2.46, 0.05)], 0.035, "plain", 5)
    for y, x in ((1.34, -0.2), (2.4, -0.45)):
        loop(m, deck(x, y), N, 0.16, 0.06, 0.011)
    wire(m, [deck(-1.36, 2.6, 0.02), deck(-1.38, 1.2, 0.03), (-1.40, 0.3, ROOF + 0.02), (-1.40, -0.6, ROOF + 0.02)], 0.018, "steel", 5)
    # back: doors for the ammunition, steps, the log
    for x in (-0.46, 0.46):
        slab(m, [(x - 0.38, -3.49, 0.86), (x + 0.38, -3.49, 0.86), (x + 0.38, -3.47, 1.58), (x - 0.38, -3.47, 1.58)], (0, -1, 0), 0.04)
        m.box(x * 0.35, -3.545, 1.12, 0.04, 0.03, 0.24, "steel")
        for z in (0.98, 1.46):
            m.box(x * 1.75, -3.535, z, 0.10, 0.05, 0.06, "steel")
    sk.log(m, -1.2, 1.2, -3.66, 1.72, 0.10)
    if more:      # 2S3M: side screens over the upper wheels, boxes at the back, two ports for ammunition from the ground
        for s in (-1, 1):
            for i in range(4):
                y = 1.96 - i * 1.16
                slab(m, [(s * 1.635, y + 0.56, 1.10), (s * 1.635, y - 0.56, 1.10), (s * 1.66, y - 0.56, 0.74), (s * 1.66, y + 0.56, 0.74)], (s, 0, 0.05), 0.02, "plain", P, True)
                row(m, (s * 1.66, y + 0.46, 1.05), (s * 1.66, y - 0.46, 1.05), 4, (s, 0, 0), 0.016)
            crate(m, s * 1.02, -3.72, 0.78, 0.42, 0.62, 0.40, -90, 2, "plain", 0.03, 2)
            m.tube((s * 0.46, -3.53, 1.24), (s * 0.46, -3.57, 1.24), 0.17, "plain", seg=14, mat=P).tube((s * 0.46, -3.57, 1.24), (s * 0.46, -3.59, 1.24), 0.05, "steel", seg=8)


# ===================================================================== turret ==
HALF = [(0.0, 0.10), (0.34, 0.12), (0.46, 0.46), (0.66, 0.58), (0.98, 0.42), (1.28, 0.02), (1.44, -0.52), (1.48, -1.20), (1.47, -1.95), (1.38, -2.60), (1.16, -3.04), (0.76, -3.24), (0.0, -3.28)]


def outline(k):
    """The turret from above, counter-clockwise, k = 0 at the ring .. 1 at the roof: the walls lean in, most at the front."""
    out = []
    for x, y in HALF:
        front = max(0.0, min(1.0, (y + 1.4) / 2.0))
        out.append((x * (1 - k * (0.14 + 0.10 * front)), y - k * 0.46 * front + k * 0.20 * max(0.0, min(1.0, (-y - 2.2) / 1.0))))
    right = out[::-1]
    return right + [(-x, y) for x, y in out[1:-1]]


def turret(m, more=False):
    m.part("turret", (0, *RING))
    m.cyl(0, RING[0], RING[1] - 0.03, 1.16, 0.08, "plain", seg=26, mat=P)
    z0, h = RING[1] + 0.04, 1.0
    rows = [(0.0, 0.0), (0.45, 0.45), (0.90, 0.90), (0.97, 1.06), (1.0, 1.28)]
    loft(m, [[(x, y, z0 + h * t - 0.06 * max(0, y + 0.4)) for x, y in outline(k)] for t, k in rows])
    top = z0 + h

    def wall(s, y, t):
        """Point on a side wall, t of the way up, and the direction out of it."""
        i = next(i for i in range(5, 11) if HALF[i + 1][1] <= y)
        u = (y - HALF[i][1]) / (HALF[i + 1][1] - HALF[i][1])
        x = HALF[i][0] + (HALF[i + 1][0] - HALF[i][0]) * u
        return Vector((s * x * (1 - t * 0.15), y, z0 + h * t)), Vector((s, 0, 0.2)).normalized()
    for s in (-1, 1):
        for y, t in ((-0.75, 0.30), (-0.75, 0.80), (-2.35, 0.30), (-2.35, 0.80)):
            loop(m, *wall(s, y, t), 0.20, 0.06, 0.013)
        p, n = wall(s, -0.42, 0.78)       # port with its flap
        m.tube(p - n * 0.02, p + n * 0.03, 0.06, "plain", seg=8, mat=P)
        sk.eye(m, (s * 0.95, -0.35, top - 0.02), 0.05, 0.016)
        sk.eye(m, (s * 0.98, -2.9, top - 0.06), 0.05, 0.016)
    p, n = wall(1, -1.65, 0.0)            # door on the right
    slab(m, [(p.x * (1 - t * 0.15) + 0.005, y, z0 + h * t) for y, t in ((-1.28, 0.16), (-1.98, 0.16), (-1.98, 0.82), (-1.28, 0.82))], n, 0.03)
    for t in (0.28, 0.70):
        q, _ = wall(1, -1.26, t)
        m.box(q.x + 0.02, -1.25, q.z, 0.05, 0.12, 0.05, "steel")
    # commander on the left: high cupola with searchlight and machine gun
    cx, cy = -0.62, -1.05
    m.cyl(cx, cy, top - 0.08, 0.47, 0.14, "plain", 0.44, 20, P).cyl(cx, cy, top + 0.06, 0.40, 0.20, "plain", 0.35, 20, P)
    m.cyl(cx, cy - 0.04, top + 0.26, 0.27, 0.04, "plain", 0.25, 14, P)
    for a, w in ((90, 0.20), (52, 0.13), (128, 0.13), (10, 0.12), (170, 0.12)):
        t = math.radians(a)
        scope(m, cx + math.cos(t) * 0.36, cy + math.sin(t) * 0.36, top + 0.10, a - 90, w, 0.12, 0.10)
    sk.searchlight(m, (cx + 0.20, cy + 0.46, top + 0.32), 0.10, 0.17)
    m.cbox(cx + 0.20, cy + 0.42, top + 0.14, 0.06, 0.06, 0.12, "plain", 0.008, P)
    g = top + 0.60
    m.hull([(cx - 0.05 + a * 0.03, y, z) for a in (-1, 1) for y, z in ((cy - 0.16, top + 0.28), (cy + 0.06, top + 0.28), (cy + 0.22, g - 0.06), (cy + 0.12, g - 0.06))], "plain", P, 0)
    sk.machine_gun(m, cx - 0.05, cy + 0.16, g, 0.70, False)
    if more:      # shield of the machine gun
        for s in (-1, 1):
            slab(m, [(cx - 0.05 + s * x, cy + 0.50 - x * 0.35, z) for x, z in ((0.03, g - 0.24), (0.40, g - 0.24), (0.36, g + 0.22), (0.03, g + 0.26))], (0, 1, 0), 0.02, "plain", P, True)
    # loader's hatch, sights of the gunner, ventilation, aerial
    m.cbox(0.62, -1.45, top - 0.03, 0.62, 0.70, 0.07, "plain", 0.02, P)
    loop(m, (0.62, -1.62, top + 0.04), (0, 0, 1), 0.18, 0.05, 0.012)
    for x, y, w, l, hh in ((-0.80, -0.36, 0.30, 0.34, 0.24), (0.66, -0.42, 0.22, 0.26, 0.15)):
        m.hull([(x + a * w / 2, y + b, top - 0.10 + k) for a in (-1, 1) for b, k in ((-l / 2, 0), (l / 2, 0), (l / 2, hh), (-l / 2 + 0.06, hh + 0.02))], "plain", P, 0.015)
        m.box(x, y + l / 2 + 0.004, top - 0.10 + hh * 0.45, w * 0.72, 0.008, hh * 0.45, "black")
    m.cyl(0.10, -2.35, top - 0.04, 0.20, 0.09, "plain", 0.17, 14, P)
    sk.antenna(m, -0.92, -2.45, top - 0.10, 1.9)
    # back: hatch for the empty cases, stowage
    m.cbox(0.0, -3.28, z0 + 0.30, 0.70, 0.08, 0.50, "plain", 0.02, P)
    for x in (-0.92, 0.92):
        crate(m, x * 0.92, -3.20, z0 + 0.22, 0.24, 0.52, 0.36, -90 + (-1 if x > 0 else 1) * -18, 1, "plain", 0.02, 1)
    if more:
        for s in (-1, 1):
            for y in (-0.70, -2.20):
                if s > 0 and y > -2:
                    continue
                p, n = wall(s, y, 0.30)
                crate(m, p.x + s * 0.12, y, p.z, 0.24, 0.80, 0.34, 0 if s > 0 else 180, 2, "plain", 0.025, 2)
        m.tube((-0.75, -3.44, z0 + 0.94), (0.75, -3.44, z0 + 0.94), 0.11, "tarp", seg=10)
        m.box(0, -3.42, z0 + 0.82, 1.6, 0.30, 0.02, "plain", P, bottom=True)


def gun(m):
    y, z = GUN
    m.part("barrel", (0, y, z))
    # round mask in the gap between the cheeks
    rows = []
    for k in range(9):
        t = math.radians(-62 + 124 * k / 8)
        rows.append((y - 0.28 + math.cos(t) * 0.56, z + 0.06 + math.sin(t) * 0.48))
    m.hull([(x, yy, zz) for x in (-0.36, 0.36) for yy, zz in rows + [(y - 0.35, z - 0.36), (y - 0.35, z + 0.48)]], "plain", P, 0.015)
    for x in (-0.33, 0.33):
        wire(m, [(x, yy + 0.012, zz) for yy, zz in rows], 0.022, "plain", 4)
    # cradle, two recoil cylinders over the tube
    m.tube((0, y + 0.2, z - 0.02), (0, y + 1.10, z - 0.02), 0.205, "plain", 0.195, 14, P).tube((0, y + 1.10, z - 0.02), (0, y + 1.16, z - 0.02), 0.215, "plain", seg=14, mat=P)
    for x in (-0.16, 0.16):
        m.tube((x, y + 0.18, z + 0.27), (x, y + 0.52, z + 0.27), 0.095, "plain", seg=10, mat=P).tube((x, y + 0.52, z + 0.27), (x, y + 0.57, z + 0.27), 0.095, "plain", 0.06, 10, P)
    a, b = y + 1.10, MUZZLE - 0.62
    sk.barrel(m, a, b, z - 0.02, 0.150, 0.118, steps=(0.04, 0.97), evac=0.66, er=1.32, el=0.82, seg=14)
    brake(m, 0, b, z - 0.02, 0.125, 0.62)


def brake(m, x, y, z, r, l):
    """Muzzle brake with two pairs of large windows."""
    m.tube((x, y, z), (x, y + l * 0.16, z), r * 1.05, "plain", r * 1.55, 12, P)
    for k in (0.16, 0.56, 0.90):
        m.tube((x, y + l * k, z), (x, y + l * (k + 0.10), z), r * 1.55, "plain", seg=12, mat=P)
    for e in (-1, 1):     # bridges above and below
        for u in (0.26, 0.66):
            m.hull([(x + a * r * 0.95, y + l * b, z + e * r * q) for a in (-1, 1) for b in (u - 0.01, u + 0.31) for q in (0.95, 1.42)], "plain", P, 0)
    m.tube((x, y + l * 0.2, z), (x, y + l * 0.90, z), r * 0.62, "black", seg=10, caps=False)
    return m.tube((x, y + l, z), (x, y + l + 0.003, z), r * 0.9, "black", seg=12)


def build(m, more=False):
    running_gear(m)
    hull(m, more)
    turret(m, more)
    gun(m)
    return m


sk.family("spg", build)
sk.family("spg_m", build, True)
REG["track_spg"] = lambda: sk.link("track_spg", 0.48, 0.128, 0.08, 0.026)
