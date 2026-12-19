"""The bare tank for the proving ground: wheels, tracks, suspension, engine and the whole way of the power to the tracks.

The see-through hull is added by the game. Running gear as in tank.py, so the same physics fit.
Every part that turns has its origin on its axle and turns around x. The teeth of a pair of gears mesh at the start;
Chassis (scripts/play/chassis.gd) turns them with the true ratio of their teeth, so they stay in mesh.
"""
import math

from mathutils import Vector

from kit import Model
from tank import HUB, IDLER, ROLLERS, SPROCKET, TX, W, WHEELS
from vehicles import REG

OLIVE, DISC, RUBBER = "636b4d", "4b523d", "2c2d2f"
STEEL, SHAFT, DARK = "939a9f", "c3c8cb", "4c5156"
ENGINE, HEAD, ALU = "5f6d68", "87918c", "aab0b2"
DRIVE, DRIVEN, DRUM, BAR = "b79f66", "8794a1", "a4604a", "b8763f"

PIVOT = (0.30, 0.54)                     # arm: this far ahead of its wheel, height
OUT = (-2.56, 0.80)                      # main shaft of the gearbox: y, z
_d = Vector((0.33, 0.12)).normalized() * 0.349
IN = (OUT[0] + _d.x, OUT[1] + _d.y)      # the shaft that comes from the clutch
CRANK = (-1.45, 0.75)
# teeth on the incoming and on the main shaft, place across the hull. The same numbers are in chassis.gd.
PAIRS = {"r": (8, 35, -0.48), "1": (8, 48, -0.33), "2": (13, 43, -0.21), "3": (16, 40, -0.06), "4": (18, 38, 0.06), "5": (23, 33, 0.21), "6": (27, 29, 0.33), "7": (32, 24, 0.48)}
SLEEVES = (-0.405, -0.135, 0.135, 0.405)
MOD = 2 * 0.349 / 56


# ===================================================================== shapes ==
def lathe(m, x, y, z, prof, c, seg=32):
    """Turned body around an axle across the vehicle. prof: (across, radius), from left to right on the outside."""
    cs = [(math.cos(2 * math.pi * i / seg), math.sin(2 * math.pi * i / seg)) for i in range(seg + 1)]
    for (d0, r0), (d1, r1) in zip(prof, prof[1:]):
        n = Vector((r0 - r1, d1 - d0))
        if n.length < 1e-6:
            continue
        n.normalize()
        for (c0, s0), (c1, s1) in zip(cs, cs[1:]):
            a, b = Vector((n.x, n.y * c0, n.y * s0)), Vector((n.x, n.y * c1, n.y * s1))
            p = [(x + d0, y + c0 * r0, z + s0 * r0), (x + d0, y + c1 * r0, z + s1 * r0),
                 (x + d1, y + c1 * r1, z + s1 * r1), (x + d1, y + c0 * r1, z + s0 * r1)]
            nn = [a, b, b, a]
            if r0 < 1e-5:
                p, nn = [p[0], p[2], p[3]], [a, b, a]
            elif r1 < 1e-5:
                p, nn = p[:3], nn[:3]
            m._face(p, c, nrm=nn)
    return m


def gear(m, x, axis, teeth, mod, w, c, phase=0.0, bore=0.03):
    """Spur gear with a thin web. phase: direction of the middle of one tooth, 0 = ahead, a quarter turn = up."""
    y, z = axis
    r = teeth * mod / 2
    lo, hi = r - 1.15 * mod, r + 0.9 * mod
    out = []
    for k in range(teeth):
        for a, q in ((-0.31, lo), (-0.12, hi), (0.12, hi), (0.31, lo)):
            t = phase + (k + a) * 2 * math.pi / teeth
            out.append((math.cos(t) * q, math.sin(t) * q))
    n = len(out)
    rim = max(bore + 0.012, lo - 0.028)
    h = w / 2
    for i in range(n):
        a, b = out[i], out[(i + 1) % n]
        ia, ib = (Vector(p).normalized() * rim for p in (a, b))
        for s in (-1, 1):
            q = [(x + s * h, y + p[0], z + p[1]) for p in (ia, a, b, ib)]
            m._face(q if s > 0 else q[::-1], c)
        m._face([(x - h, y + a[0], z + a[1]), (x - h, y + b[0], z + b[1]), (x + h, y + b[0], z + b[1]), (x + h, y + a[0], z + a[1])], c)
    hub = bore + 0.022
    if rim > hub + 0.03:     # thin web between rim and hub
        e = h * 0.35
        lathe(m, x, y, z, [(h, rim), (e, rim - 0.004), (e, hub), (h, hub), (h, bore)], c, 24)
        lathe(m, x, y, z, [(-h, bore), (-h, hub), (-e, hub), (-e, rim - 0.004), (-h, rim)], c, 24)
        mid, size = (rim + hub) / 2, (rim - hub) * 0.33
        if size > 0.014:
            for k in range(6):   # openings in the web, they show that it turns
                t = phase + k * math.pi / 3
                p = Vector((0, y + math.cos(t) * mid, z + math.sin(t) * mid))
                m.tube(p + Vector((x - e - 0.001, 0, 0)), p + Vector((x + e + 0.001, 0, 0)), size, "25282b", seg=10)
    else:
        for s in (-1, 1):
            lathe(m, x, y, z, [(s * h, rim), (s * h, bore)] if s > 0 else [(s * h, bore), (s * h, rim)], c, 16)
    return m


def shaft(m, x0, x1, axis, r=0.03, c=SHAFT, seg=12):
    """A shaft with a flat along it, so one sees it turn."""
    m.tube((x0, *axis), (x1, *axis), r, c, seg=seg)
    m.box((x0 + x1) / 2, axis[0], axis[1] + r - 0.006, x1 - x0 - 0.01, r * 0.5, 0.01, DARK)
    return m


def angle(a, b):
    return math.atan2(b[1] - a[1], b[0] - a[0])


# =============================================================== running gear ==
def bolts(m, x, y, z, r, n, size, s, c=STEEL, start=0.0):
    for k in range(n):
        t = start + 2 * math.pi * k / n
        p = Vector((x, y + math.cos(t) * r, z + math.sin(t) * r))
        m.tube(p, p + Vector((s * size, 0, 0)), size * 0.9, c, seg=6)


def wheel(m, x, y, z, s):
    """Cast double wheel with eight ribs."""
    for dx in (-0.155, 0.155):
        c = x + dx
        lathe(m, c, y, z, [(-0.078, 0.315), (-0.078, 0.358), (-0.062, 0.375), (0.062, 0.375), (0.078, 0.358), (0.078, 0.315)], RUBBER, 40)
        lathe(m, c, y, z, [(-0.07, 0.275), (-0.072, 0.317)], OLIVE, 40)
        lathe(m, c, y, z, [(0.072, 0.317), (0.07, 0.275)], OLIVE, 40)
        lathe(m, c, y, z, [(0.07, 0.275), (0.03, 0.26), (-0.03, 0.26), (-0.07, 0.275)], DISC, 40)     # inside of the rim
        f = 1 if dx > 0 else -1
        for k in range(8):
            t = 2 * math.pi * k / 8 + math.pi / 2
            u, v = Vector((0, math.cos(t), math.sin(t))), Vector((0, -math.sin(t), math.cos(t)))
            o = Vector((c, y, z))
            m.hull([o + u * r + v * w * e + Vector((h, 0, 0)) for r, w, hs in ((0.09, 0.034, (-0.035, 0.045)), (0.267, 0.05, (-0.03, 0.03))) for e in (-1, 1) for h in hs], OLIVE, "body", 0.006)
            m.hull([o + u * r + v * w * e + Vector((f * h, 0, 0)) for r, w, hs in ((0.1, 0.014, (0.04, 0.075)), (0.255, 0.012, (0.025, 0.045))) for e in (-1, 1) for h in hs], OLIVE, "body", 0)
    lathe(m, x, y, z, [(-0.215, 0.0), (-0.215, 0.10), (-0.2, 0.115), (0.2, 0.115), (0.215, 0.10), (0.215, 0.0)], OLIVE, 24)
    o = x + s * 0.215
    cap = [(0.0, 0.085), (0.03, 0.08), (0.045, 0.06), (0.045, 0.0)]
    lathe(m, o, y, z, cap if s > 0 else [(-a, b) for a, b in reversed(cap)], STEEL, 20)
    bolts(m, o, y, z, 0.096, 10, 0.011, s)
    m.tube((x - s * 0.26, y, z), (x - s * 0.2, y, z), 0.05, SHAFT, seg=12)


def sprocket(m, x, y, z, s):
    n = 14
    r = SPROCKET[2]
    for dx in (-0.19, 0.19):
        pts = []
        for k in range(n):
            for a, q in ((-0.5, 0.915), (-0.27, 0.95), (-0.10, 1.14), (0.10, 1.14), (0.27, 0.95)):
                t = (k + a) * 2 * math.pi / n
                pts.append((math.cos(t) * r * q, math.sin(t) * r * q))
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            ia, ib = (Vector(p).normalized() * 0.17 for p in (a, b))
            for f in (-1, 1):
                q = [(x + dx + f * 0.02, y + p[0], z + p[1]) for p in (ia, a, b, ib)]
                m._face(q if f > 0 else q[::-1], STEEL)
            m._face([(x + dx - 0.02, y + a[0], z + a[1]), (x + dx - 0.02, y + b[0], z + b[1]), (x + dx + 0.02, y + b[0], z + b[1]), (x + dx + 0.02, y + a[0], z + a[1])], SHAFT)
        bolts(m, x + dx + s * 0.02, y, z, 0.21, 14, 0.012, s, SHAFT)
    lathe(m, x, y, z, [(-0.21, 0.0), (-0.21, 0.17), (-0.17, 0.185), (-0.1, 0.15), (0.1, 0.15), (0.17, 0.185), (0.21, 0.17), (0.21, 0.0)], OLIVE, 28)
    cap = [(0.0, 0.14), (0.05, 0.125), (0.065, 0.09), (0.065, 0.0)]
    lathe(m, x + s * 0.21, y, z, cap if s > 0 else [(-a, b) for a, b in reversed(cap)], OLIVE, 24)
    bolts(m, x + s * 0.262, y, z, 0.105, 8, 0.011, s)


def idler(m, x, y, z, s):
    r = IDLER[2]
    for dx in (-0.15, 0.15):
        c = x + dx
        lathe(m, c, y, z, [(-0.05, r - 0.05), (-0.05, r - 0.008), (-0.042, r), (0.042, r), (0.05, r - 0.008), (0.05, r - 0.05)], STEEL, 36)
        lathe(m, c, y, z, [(0.05, r - 0.05), (-0.05, r - 0.05)], DISC, 36)
        for k in range(8):
            t = math.pi * k / 4
            u, v = Vector((0, math.cos(t), math.sin(t))), Vector((0, -math.sin(t), math.cos(t)))
            o = Vector((c, y, z))
            m.hull([o + u * q + v * w * e + Vector((h, 0, 0)) for q, w in ((0.06, 0.026), (r - 0.045, 0.017)) for e in (-1, 1) for h in (-0.018, 0.018)], OLIVE, "body", 0)
    lathe(m, x, y, z, [(-0.2, 0.0), (-0.2, 0.075), (0.2, 0.075), (0.2, 0.0)], OLIVE, 20)
    cap = [(0.0, 0.06), (0.03, 0.05), (0.03, 0.0)]
    lathe(m, x + s * 0.2, y, z, cap if s > 0 else [(-a, b) for a, b in reversed(cap)], STEEL, 16)


def running_gear(m):
    for s in (-1, 1):
        x, n = s * TX, "lr"[s > 0]
        for i, y in enumerate(WHEELS):
            m.part("wheel_%s%d" % (n, i), (x, y, HUB))
            wheel(m, x, y, HUB, s)
            # swing arm: built level, the game tilts it to wherever the wheel is
            m.part("arm_%s%d" % (n, i), (s * 1.065, y + PIVOT[0], PIVOT[1]))
            m.hull([(s * 1.065 + a * 0.024, y + PIVOT[0] * t, PIVOT[1] + e * h) for a in (-1, 1) for t, h in ((1.1, 0.055), (0.75, 0.05), (0.0, 0.042), (-0.12, 0.03)) for e in (-1, 1)], STEEL, "body", 0.008)
        m.part("cog_%s0" % n, (x, SPROCKET[0], SPROCKET[1]))
        sprocket(m, x, SPROCKET[0], SPROCKET[1], s)
        m.part("cog_%s1" % n, (x, IDLER[0], IDLER[1]))
        idler(m, x, IDLER[0], IDLER[1], s)
        m.part("body")
        for y, z, r in ROLLERS:     # they carry the upper run
            lathe(m, x - s * 0.06, y, z, [(-0.08, 0.0), (-0.08, r), (0.08, r), (0.08, 0.0)], RUBBER, 24)
            lathe(m, x - s * 0.06, y, z, [(-0.085, 0.0), (-0.085, r * 0.7), (0.085, r * 0.7), (0.085, 0.0)], OLIVE, 20)
            m.tube((s * 1.0, y, z), (x - s * 0.14, y, z), 0.035, SHAFT, seg=10)
        for y in WHEELS:
            m.tube((s * 0.96, y + PIVOT[0], PIVOT[1]), (s * 1.04, y + PIVOT[0], PIVOT[1]), 0.07, DARK, seg=16)
        m.tube((s * 0.99, IDLER[0], IDLER[1]), (s * 1.14, IDLER[0], IDLER[1]), 0.05, SHAFT, seg=12)
        m.hull([(s * q, IDLER[0] + a, IDLER[1] + b) for q in (0.95, 1.01) for a, b in ((-0.5, -0.1), (-0.5, 0.06), (0.06, 0.06), (0.06, -0.06))], DARK, "body", 0.01)
    for y in WHEELS:     # torsion bars: the springs, right across the hull
        m.tube((-1.0, y + PIVOT[0], PIVOT[1]), (1.0, y + PIVOT[0], PIVOT[1]), 0.026, BAR, seg=12)


# ===================================================================== engine ==
def engine(m):
    """Twelve cylinders in two rows, lying across the hull."""
    y, z = CRANK
    m.part("body")
    m.cbox(0.03, y, z - 0.20, 1.32, 0.42, 0.26, ENGINE, 0.03)
    m.hull([(0.03 + a * 0.6, y + b * 0.13, z - 0.255) for a in (-1, 1) for b in (-1, 1)] + [(0.03 + a * 0.64, y + b * 0.18, z - 0.2) for a in (-1, 1) for b in (-1, 1)], DARK, "body", 0)
    for s in (-1, 1):
        d, e = Vector((0, s * 0.5, 0.866)), Vector((0, 0.866, -s * 0.5))
        o = Vector((0.03, y, z))

        def block(x, l, lo, hi, w, c, bev=0.012):
            m.hull([o + Vector((x + a * l / 2, 0, 0)) + d * h + e * w * b for a in (-1, 1) for h in (lo, hi) for b in (-1, 1)], c, "body", bev)
        block(0, 1.26, 0.05, 0.34, 0.12, ENGINE)
        block(0, 1.30, 0.345, 0.44, 0.135, HEAD)
        block(0, 1.22, 0.442, 0.505, 0.09, ENGINE, 0.02)
        for k in range(6):
            x = -0.525 + k * 0.21
            block(x, 0.016, 0.09, 0.33, 0.128, HEAD, 0)
            p = o + Vector((x + 0.1, 0, 0)) + d * 0.505
            m.tube(p, p + d * 0.02, 0.02, STEEL, seg=8)
            a = o + Vector((x + 0.1, 0, 0)) + d * 0.39 + e * s * 0.13     # exhaust
            b = a + e * s * 0.07 + Vector((0, s * 0.02, -0.02))
            m.tube(a, b, 0.026, "7d5a48", seg=8)
        a = o + d * 0.39 + e * s * 0.2 + Vector((0, s * 0.02, -0.02))
        m.tube(a - Vector((0.52, 0, 0)), a + Vector((0.66, 0, 0)), 0.036, "7d5a48", seg=12)
    m.cbox(0.03, y, z + 0.36, 1.16, 0.12, 0.09, ALU, 0.025)      # intake between the rows
    m.tube((0.72, y, z + 0.40), (0.60, y, z + 0.40), 0.05, ALU, seg=12)
    m.cbox(0.40, y + 0.30, z - 0.17, 0.3, 0.16, 0.16, DARK, 0.03)      # dynamo and pump on the side
    m.tube((0.1, y + 0.29, z - 0.09), (-0.2, y + 0.29, z - 0.09), 0.065, HEAD, seg=14)
    for x in (-0.5, 0.56):     # mounts
        m.cbox(x, y, 0.455, 0.09, 0.56, 0.1, DARK, 0.01)


def power(m):
    """Crankshaft, three gears, clutch, gearbox, steering drums, final drives."""
    r = 0.798 / 4
    mod = 2 * r / 32
    mid = ((CRANK[0] + IN[0]) / 2, (CRANK[1] + IN[1]) / 2)
    a = angle(CRANK, IN)
    gap = math.pi / 32
    m.part("crank", (0, *CRANK))
    lathe(m, -0.74, *CRANK, [(-0.03, 0.03), (-0.03, 0.2), (-0.022, 0.215), (0.022, 0.215), (0.03, 0.2), (0.03, 0.03)], STEEL, 32)
    bolts(m, -0.77, *CRANK, 0.11, 8, 0.012, -1, SHAFT)
    shaft(m, -0.93, -0.64, CRANK, 0.036)
    gear(m, -0.86, CRANK, 32, mod, 0.05, DRIVE, a)
    lathe(m, 0.75, *CRANK, [(-0.025, 0.0), (-0.025, 0.1), (0.0, 0.085), (0.025, 0.1), (0.025, 0.0)], STEEL, 24)
    shaft(m, 0.66, 0.79, CRANK, 0.03)
    m.part("link", (0, *mid))
    gear(m, -0.86, mid, 32, mod, 0.05, DRIVE, a + math.pi + gap)
    shaft(m, -0.93, -0.80, mid, 0.03)
    m.part("clutch", (0, *IN))
    gear(m, -0.86, IN, 32, mod, 0.05, DRIVE, a + (0 if 32 % 2 == 0 else gap))
    lathe(m, -0.74, *IN, [(-0.07, 0.03), (-0.07, 0.13), (-0.055, 0.15), (0.03, 0.15), (0.045, 0.135), (0.045, 0.03)], DRUM, 32)
    for k in range(8):
        t = math.pi * k / 4
        m.box(-0.75, IN[0] + math.cos(t) * 0.15, IN[1] + math.sin(t) * 0.15 - 0.01, 0.07, 0.02, 0.02, DARK)
    shaft(m, -0.93, -0.80, IN, 0.03)
    # gearbox
    m.part("shaft_in", (0, *IN))
    shaft(m, -0.70, 0.60, IN, 0.026)
    m.part("shaft_out", (0, *OUT))
    shaft(m, -0.60, 0.60, OUT, 0.032)
    for s in (-1, 1):
        lathe(m, s * 0.588, *OUT, [(-0.008, 0.03), (-0.008, 0.07), (0.008, 0.07), (0.008, 0.03)], SHAFT, 20)
    b = angle(IN, OUT)
    for k, (ni, no, x) in PAIRS.items():
        w = 0.044
        m.part("in_" + k, (0, *IN))
        gear(m, x, IN, ni, MOD, w, DRIVE, b, 0.026)
        m.part("out_" + k, (0, *OUT))
        lathe(m, x, *OUT, [(-0.036, 0.034), (-0.036, 0.052), (0.036, 0.052), (0.036, 0.034)], STEEL, 16)
        if k != "r":
            gear(m, x, OUT, no, MOD, w, DRIVEN, b + math.pi + math.pi / no, 0.034)
    # reverse: a third gear between the two turns the movement round
    ni, no, x = PAIRS["r"]
    nc = 12
    da, db, dd = (ni + nc) * MOD / 2, (no + nc) * MOD / 2, 0.349
    u = (da * da - db * db + dd * dd) / (2 * dd)
    v = math.sqrt(da * da - u * u)
    e = Vector((OUT[0] - IN[0], OUT[1] - IN[1])).normalized()
    c = Vector(IN) + e * u + Vector((-e.y, e.x)) * -v
    c = (c.x, c.y)
    p = angle(IN, c)
    # the small gear has a tooth at b, so the third one is set to that
    turn = (p - b) * ni / nc
    m.part("back", (0, *c))
    phase = p + math.pi + math.pi / nc + turn
    gear(m, x, c, nc, MOD, 0.044, DRIVE, phase, 0.02)
    shaft(m, x - 0.07, x + 0.07, c, 0.018)
    q = angle(c, OUT)
    m.part("out_r", (0, *OUT))
    gear(m, x, OUT, no, MOD, 0.044, DRIVEN, q + math.pi + math.pi / no + (q - phase) * nc / no, 0.034)
    for k, xx in enumerate(SLEEVES):      # sleeves that couple a gear to the main shaft
        m.part("sleeve_%d" % k, (xx, *OUT))
        lathe(m, xx, *OUT, [(-0.022, 0.034), (-0.022, 0.072), (-0.008, 0.072), (-0.008, 0.06), (0.008, 0.06), (0.008, 0.072), (0.022, 0.072), (0.022, 0.034)], "d9dcdd", 20)
    # both sides: steering drum, pinion, gear on the axle of the sprocket
    dist = math.hypot(OUT[0] - SPROCKET[0], OUT[1] - SPROCKET[1])
    mod = 2 * dist / 72
    f = angle(OUT, SPROCKET[:2])
    for s in (-1, 1):
        n = "lr"[s > 0]
        m.part("half_" + n, (0, *OUT))
        lathe(m, s * 0.70, *OUT, [(-0.085, 0.04), (-0.085, 0.17), (-0.07, 0.185), (0.07, 0.185), (0.085, 0.17), (0.085, 0.04)], DRUM, 36)
        for k in range(5):
            t = 2 * math.pi * k / 5
            for g in (-1, 1):
                o = (OUT[0] + math.cos(t) * 0.105, OUT[1] + math.sin(t) * 0.105)
                m.tube((s * 0.70 + g * 0.084, *o), (s * 0.70 + g * 0.094, *o), 0.032, DARK, seg=12)
        shaft(m, *sorted((s * 0.66, s * 0.985)), OUT, 0.036)
        gear(m, s * 0.92, OUT, 27, mod, 0.06, DRIVE, f, 0.036)
        m.part("final_" + n, (0, *SPROCKET[:2]))
        gear(m, s * 0.92, SPROCKET[:2], 45, mod, 0.06, DRIVEN, f + math.pi + math.pi / 45, 0.045)
        shaft(m, *sorted((s * 0.86, s * 1.13)), SPROCKET[:2], 0.045, seg=16)


def stands(m):
    """Bearings on legs, open on all sides so that nothing hides the gears."""
    m.part("body")

    def stand(x, axis, r):
        y, z = axis
        m.tube((x - 0.014, y, z), (x + 0.014, y, z), r, DARK, seg=18)
        m.hull([(x + a * 0.011, y + b * w, h) for a in (-1, 1) for b in (-1, 1) for w, h in ((0.07, 0.455), (0.03, z - r * 0.6))], DARK, "body", 0)
    for x in (-0.625, 0.60):
        stand(x, IN, 0.052)
    for x in (-0.568, 0.568):
        stand(x, OUT, 0.056)
    for s in (-1, 1):
        stand(s * 0.975, OUT, 0.06)
        stand(s * 0.865, SPROCKET[:2], 0.075)
    for s in (-1, 1):      # rails on the floor
        m.box(s * 0.62, -1.95, 0.48, 0.06, 1.9, 0.018, DARK, bottom=True)


def chassis():
    m = Model("chassis", ao_ground=False)
    running_gear(m)
    engine(m)
    power(m)
    stands(m)
    return m


def track_cast():
    """One cast link: two bars with ribs between them, a guide horn, knuckles for the pin. z points to the wheels."""
    m = Model("track_cast", ao_ground=False)
    body, worn = "56585a", "8d9194"
    for y, w in ((0.034, 0.25), (-0.03, 0.265)):
        m.hull([(a * w, y + b * 0.02, c) for a in (-1, 1) for b in (-1, 1) for c in (-0.024, 0.0)], body, "body", 0)
    for x in (-0.235, -0.12, 0.12, 0.235):
        m.hull([(x + a * 0.022, b * 0.02, c) for a in (-1, 1) for b in (-1, 1) for c in (-0.022, -0.002)], body, "body", 0)
    m.hull([(a * 0.045, b * 0.02, c) for a in (-1, 1) for b in (-1, 1) for c in (-0.022, -0.002)], body, "body", 0)
    m.hull([(a * w, y + b * h, c) for a in (-1, 1) for b in (-1, 1) for w, y, h, c in ((0.026, 0.0, 0.036, -0.002), (0.011, 0.006, 0.012, 0.088))], worn, "body", 0)
    m.hull([(a * w, 0.034 + b * h, c) for a in (-1, 1) for b in (-1, 1) for w, h, c in ((0.25, 0.013, -0.02), (0.24, 0.006, -0.036))], worn, "body", 0)
    for x0, x1 in ((-0.27, -0.16), (-0.06, 0.06), (0.16, 0.27)):
        m.tube((x0, 0.0685, -0.011), (x1, 0.0685, -0.011), 0.016, "6c6f72", seg=7)
    for x0, x1 in ((-0.155, -0.065), (0.065, 0.155)):
        m.tube((x0, -0.0685, -0.011), (x1, -0.0685, -0.011), 0.016, "6c6f72", seg=7)
    return m


REG["chassis"] = chassis
REG["track_cast"] = track_cast
