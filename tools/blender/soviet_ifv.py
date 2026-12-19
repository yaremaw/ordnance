"""The infantry fighting vehicle: a BMP-1 after photographs. ifv_p: the BMP-1P with its missile launcher on the roof and
smoke launchers behind the turret.

Pointed boat hull with a ribbed plate over the engine, sprockets in front, six road wheels, a small turret like a cut
cone with the 73 mm gun, two bulging doors at the back. The physics in scripts/play/rover.gd uses the same numbers.
"""
import math

from mathutils import Vector

import soviet_kit as sk
from soviet_kit import TAU, facing, headlight, loft, loop, row, scope, slab, smoke, wire
from vehicles import P, REG, _track

TX, TW = 1.27, 0.30
R, HUB = 0.315, 0.36
WHEELS = (1.92, 1.20, 0.48, -0.24, -0.96, -1.68)
SPROCKET = (2.64, 0.70, 0.268)
IDLER = (-2.42, 0.62, 0.235)
ROLLERS = ((1.25, 0.82, 0.08), (-0.10, 0.82, 0.08), (-1.45, 0.82, 0.08))
RING = (-0.10, 1.50)
GUN = (0.46, 1.69)
MUZZLE = 2.42
W, OUT, IN = 1.08, 1.45, 1.14     # half widths: between the tracks, over them, of the roof
LINE, ROOF = 1.06, 1.50
BOW, BROW = 3.55, 1.20            # tip of the nose, where the roof begins
N = Vector((0, ROOF - LINE - 0.02, BOW - BROW)).normalized()


def running_gear(m):
    for s in (-1, 1):
        x, n = s * TX, "lr"[s > 0]
        if getattr(m, "split", False):
            m.part("track_" + n)
        _track(m, x, TW, sk.outline((IDLER, SPROCKET), WHEELS, HUB, R, ROLLERS, n=6))
        for i, y in enumerate(WHEELS):
            sk.rotor(m, "wheel_%s%d" % (n, i), x, y, HUB)
            sk.track_wheel(m, x, y, HUB, s, R, 0.27, 12, 0.03, 0.045, 0.36, 18, True)
        sk.rotor(m, "cog_%s0" % n, x, *IDLER[:2])
        sk.idler(m, x, *IDLER[:2], s, IDLER[2], 0.26, 6, lite=True)
        sk.rotor(m, "cog_%s1" % n, x, *SPROCKET[:2])
        sk.sprocket(m, x, *SPROCKET[:2], s, SPROCKET[2], 0.22, 12, lite=True)
        m.spinning(None, 0).part("body")
        for y, z, r in ROLLERS:
            sk.roller(m, x, y, z, s, r, 0.09, s * W, True)
        for y in WHEELS:
            m.tube((s * W, y + 0.24, 0.50), (s * 1.14, y, HUB), 0.045, "framed", seg=5, caps=False)
        for y in (WHEELS[0], WHEELS[-1]):      # shock absorbers
            m.tube((s * 1.11, y + 0.05, 0.46), (s * 1.11, y - 0.12, 0.84), 0.04, "plain", seg=6, mat=P, caps=False)
        m.tube((s * W, *SPROCKET[:2]), (s * 1.15, *SPROCKET[:2]), 0.2, "plain", 0.15, seg=12, mat=P)


def front(x, t, h=0.0):
    """Point on the long front plate: t = 0 at the roof, 1 at the tip."""
    return Vector((x, BROW + (BOW - BROW) * t, ROOF + (LINE + 0.02 - ROOF) * t)) + N * h


def side(s, y, t, h=0.0):
    """Point on the upper side wall, t = 0 at the fender, 1 at the roof."""
    n = Vector((s * 0.82, 0, 0.57))
    return Vector((s * (OUT - (OUT - IN) * t), y, LINE + 0.04 + (ROOF - LINE - 0.04) * t)) + n * h, n


def hull(m):
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.22, BOW, LINE), (OUT, 2.30, LINE), (OUT, -3.14, LINE), (1.22, BOW, LINE + 0.02), (OUT, 2.30, LINE + 0.04), (OUT, -3.18, LINE + 0.04), (IN, BROW, ROOF), (IN, -3.06, ROOF))], "plain", P, 0.015)
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((1.16, BOW - 0.02, LINE), (W, 2.50, 0.42), (W, -2.94, 0.42), (W, -3.14, 0.66), (W, -3.16, LINE))], "plain", P, 0.015)
    for s in (-1, 1):
        # covers over the track: pressed sheets with ribs, round over the sprocket in front
        x = s * (OUT + 0.012)
        slab(m, [(x, 1.72, LINE + 0.03), (x, -3.10, LINE + 0.03), (x, -3.10, 0.80), (x, 1.72, 0.80)], (s, 0, 0), 0.02, bottom=True)
        for i in range(19):
            y = 1.58 - i * 0.255
            slab(m, [(x + s * 0.02, y + 0.055, 0.83), (x + s * 0.02, y - 0.055, 0.83), (x + s * 0.02, y - 0.055, 0.98), (x + s * 0.02, y + 0.055, 0.98)], (s, 0, 0), 0.014)
        row(m, (x + s * 0.02, 1.6, 1.045), (x + s * 0.02, -3.0, 1.045), 12, (s, 0, 0), 0.015)
        nose = [(OUT + 0.02, 1.72, LINE + 0.03), (OUT + 0.02, 1.72, 0.80), (OUT + 0.02, 2.28, 0.80), (OUT - 0.02, 2.62, 0.68), (OUT - 0.10, 2.92, 0.56), (OUT - 0.17, 3.12, 0.66), (OUT - 0.20, 3.30, 0.90), (OUT - 0.21, 3.36, LINE)]
        mid = Vector((OUT + 0.035, 2.30, LINE + 0.03))
        pts = [Vector((s * a, y, z)) for a, y, z in nose] + [Vector((s * mid.x, mid.y, mid.z))]
        c = Vector((s * (OUT + 0.02), 2.46, 0.92))
        for a, b in zip(pts, pts[1:] + pts[:1]):      # bulging cover as a fan
            facing(m, [a, b, c], "plain", (0, 2.4, 0.9), P)
        wire(m, pts[1:8], 0.016, "plain", 4)
        arc = [(c.x + s * 0.012, c.y + math.cos(t) * 0.42, c.z - 0.22 + math.sin(t) * 0.30) for t in (0.1, 0.7, 1.4, 2.1, 2.8)]
        wire(m, [(a + s * -0.03 * max(0, (y - 2.5) * 2), y, z) for a, y, z in arc], 0.013, "plain", 4)
        # firing ports with round lids, handles
        for y in (-1.00, -1.55, -2.10, -2.65):
            p, n = side(s, y, 0.52)
            m.tube(p, p + n * 0.028, 0.095, "plain", 0.085, 12, P).tube(p + n * 0.028, p + n * 0.05, 0.03, "steel", seg=6)
        p = [side(s, y, t)[0] for y, t in ((-0.40, 0.22), (-0.78, 0.22), (-0.78, 0.85), (-0.40, 0.85))]
        slab(m, p, n, 0.02)
        for y in (0.30, -2.92):
            loop(m, *side(s, y, 0.75), 0.18, 0.05, 0.011)
        row(m, side(s, 1.0, 0.08)[0], side(s, -3.0, 0.08)[0], 12, n, 0.014)
        # lamps behind their guards, hooks on the nose
        headlight(m, front(s * 1.12, 0.52, 0.12), 0.085, 0.0, "plain", "cream" if s > 0 else "black")
        b = front(s * 1.12, 0.40)
        wire(m, [b + Vector((s * 0.13, 0, 0)), b + Vector((s * 0.13, 0.10, 0.22)), b + Vector((s * 0.13, 0.38, 0.16)), front(s * 1.22, 0.68)], 0.015, "plain", 5)
        wire(m, [b - Vector((s * 0.13, 0, 0)), b + Vector((-s * 0.13, 0.10, 0.22)), b + Vector((-s * 0.13, 0.38, 0.16)), front(s * 0.99, 0.68)], 0.015, "plain", 5)
        m.tube(b + Vector((-0.13, 0.36, 0.165)), b + Vector((0.13, 0.36, 0.165)), 0.013, "plain", seg=4, mat=P, caps=False)
        q = Vector((s * 0.66, 3.30, 0.87))
        sk.hook(m, q, (0, 0.5, -0.86), (0, -0.86, -0.5), 1.0)
        sk.eye(m, front(s * 1.12, 0.93), 0.045, 0.015)
        m.tube((s * 1.22, -3.17, 1.20), (s * 1.22, -3.21, 1.20), 0.045, "warn", seg=8)
    # nose: the wave board on the lower plate, its hinges along the edge
    q = [Vector((x, y, z)) for x, y, z in ((-1.04, 3.48, 1.00), (1.04, 3.48, 1.00), (0.98, 2.92, 0.675), (-0.98, 2.92, 0.675))]
    slab(m, q, (0, 0.5, -0.86), 0.03)
    for i in range(6):
        p = front(-0.95 + i * 0.38, 0.965)
        m.tube(p - Vector((0.05, 0, 0)), p + Vector((0.05, 0, 0)), 0.024, "plain", seg=6, mat=P)
    # the plate over the gearbox with its five ribs, bolts around it
    slab(m, [front(-0.62, 0.05), front(1.02, 0.05), front(1.02, 0.60), front(-0.62, 0.60)], N, 0.02)
    for i in range(6):
        t = 0.10 + i * 0.088
        a, b = front(-0.50, t, 0.02), front(0.94, t, 0.02)
        d = (front(0, 1) - front(0, 0)).normalized()
        facing(m, [a - d * 0.05, b - d * 0.05, b + d * 0.02 + N * 0.035, a + d * 0.02 + N * 0.035], "plain", a - N, P)
        facing(m, [a + d * 0.02, b + d * 0.02, b + d * 0.02 + N * 0.035, a + d * 0.02 + N * 0.035], "plain", a - d, P)
    row(m, front(-0.57, 0.575, 0.02), front(0.97, 0.575, 0.02), 9, N, 0.016)
    # roof: driver and commander on the left, engine on the right, four hatches for the squad at the back
    for y, r in ((1.18, 0.30), (0.62 + 0.02, 0.0)):
        if r:
            p = (-0.66, y - 0.12, ROOF - 0.02)
            m.cyl(*p, r, 0.05, "plain", r * 0.93, 18, P).cyl(p[0], p[1], ROOF + 0.03, 0.06, 0.02, "steel", seg=8)
            for a, rz in ((-0.2, 22), (0.0, 0), (0.2, -22)):
                scope(m, p[0] + a, p[1] + 0.36 - abs(a) * 0.3, ROOF - 0.04, rz, 0.17, 0.10, 0.09)
    sk.louvre(m, 0.60, 0.98, ROOF, 0.72, 0.34, 5)
    m.cbox(0.60, 0.66, ROOF - 0.01, 0.80, 0.18, 0.05, "plain", 0.01, P)
    m.box(1.02, 0.45, ROOF, 0.16, 0.50, 0.03, "5b463a")
    for x in (-0.50, 0.50):
        for y in (-1.45, -2.28):
            m.hull([(x + a * 0.42, y + b * 0.36, ROOF + k) for a in (-1, 1) for b in (-1, 1) for k in (0, 0.035)], "plain", P, 0.012)
            m.tube((x - 0.30, y - 0.36, ROOF + 0.035), (x + 0.30, y - 0.36, ROOF + 0.035), 0.022, "steel", seg=5)
            loop(m, (x, y + 0.20, ROOF + 0.035), (0, 0, 1), 0.16, 0.045, 0.011)
            scope(m, x * 1.62, y + 0.46, ROOF, 0, 0.15, 0.09, 0.085)
    sk.antenna(m, -0.98, -0.98, ROOF, 2.1)
    m.cyl(0.0, -2.86, ROOF, 0.10, 0.05, "plain", 0.08, 10, P)
    # two bulging doors, each with fuel inside, a port and a step
    for s in (-1, 1):
        m.hull([(s * x, y, z) for x, y, z in ((0.04, -3.12, 0.62), (0.96, -3.12, 0.62), (0.04, -3.14, 1.40), (0.96, -3.14, 1.40), (0.08, -3.34, 0.72), (0.86, -3.30, 0.72), (0.08, -3.34, 1.26), (0.86, -3.30, 1.26))], "plain", P, 0.03)
        for z in (0.78, 1.22):
            m.box(s * 0.97, -3.18, z, 0.10, 0.10, 0.09, "steel", bottom=True)
        m.box(s * 0.16, -3.36, 0.92, 0.04, 0.04, 0.18, "steel", bottom=True)
        m.tube((s * 0.52, -3.32, 1.02), (s * 0.52, -3.36, 1.02), 0.07, "plain", seg=10, mat=P)
        for e in (0.25, 0.72):
            slab(m, [(s * e - 0.02, -3.325, 0.76), (s * e + 0.02, -3.325, 0.76), (s * e + 0.02, -3.325, 1.22), (s * e - 0.02, -3.325, 1.22)], (0, -1, 0), 0.014)
        sk.hook(m, (s * 0.70, -3.12, 0.52), (0, -1, 0), (0, 0, -1), 0.9)
        m.box(s * 1.26, -3.20, 0.84, 0.30, 0.02, 0.22, sk.DARKG)


H = 0.43


def wall(t, a):
    """Point on the turret, t of the way up, a = angle, 0 to the right, a quarter turn ahead."""
    k = [(0, 0.80), (0.06, 0.82), (0.72, 0.60), (0.9, 0.53), (1.0, 0.42)]
    for (t0, r0), (t1, r1) in zip(k, k[1:]):
        if t <= t1:
            r = r0 + (r1 - r0) * (t - t0) / (t1 - t0)
            break
    y = math.sin(a)
    return Vector((math.cos(a) * r, RING[0] + y * r * (1.04 if y > 0 else 1.10), RING[1] + 0.03 + H * t - 0.04 * t * max(0, y)))


def turret(m, missile=True):
    m.part("turret", (0, *RING))
    m.cyl(0, RING[0], RING[1] - 0.02, 0.86, 0.05, "plain", seg=26, mat=P)
    loft(m, [[wall(t, TAU * i / 26) for i in range(26)] for t in (0, 0.06, 0.4, 0.72, 0.9, 1.0)])
    top = RING[1] + 0.03 + H
    for k in range(13):       # weld seams of the plates
        a = TAU * (k + 0.5) / 13
        if k % 2:
            row(m, wall(0.12, a - 0.12), wall(0.12, a + 0.12), 2, (math.cos(a), math.sin(a), 0.3), 0.015)
    # gunner on the left: hatch that opens to the front, searchlight, sight
    cx, cy = -0.16, RING[0] - 0.16
    m.cyl(cx, cy, top - 0.03, 0.32, 0.055, "plain", 0.30, 20, P)
    loop(m, (cx + 0.1, cy - 0.12, top + 0.025), (0, 0, 1), 0.14, 0.04, 0.01)
    for x, rz in ((-0.34, 35), (0.36, -35), (0.18, 0)):
        scope(m, cx + x, cy + 0.34 - abs(x) * 0.25, top - 0.05, rz, 0.14, 0.09, 0.09)
    m.hull([(-0.22 + a * 0.12, RING[0] + y, z) for a in (-1, 1) for y, z in ((0.20, top - 0.04), (0.42, top - 0.10), (0.40, top + 0.07), (0.22, top + 0.09))], "plain", P, 0.012)
    m.box(-0.22, RING[0] + 0.416, top - 0.01, 0.17, 0.008, 0.06, "black")
    sk.searchlight(m, (0.42, RING[0] + 0.10, top + 0.14), 0.095, 0.16)
    m.tube((0.42, RING[0] + 0.08, top - 0.08), (0.42, RING[0] + 0.08, top + 0.06), 0.022, "plain", seg=6, mat=P)
    for a in (20, 160, 215, 325):
        p = wall(0.55, math.radians(a))
        loop(m, p, (math.cos(math.radians(a)), math.sin(math.radians(a)), 0.5), 0.14, 0.05, 0.010)
    m.cyl(0.10, RING[0] - 0.62, top - 0.10, 0.10, 0.09, "plain", 0.08, 10, P)
    if not missile:       # BMP-1P: a post with the launch tube and its sight, smoke launchers behind
        x, y, z = 0.28, RING[0] - 0.10, top
        m.cyl(x, y, z - 0.03, 0.05, 0.22, "plain", 0.035, 8, P)
        m.cbox(x, y, z + 0.17, 0.16, 0.46, 0.10, "plain", 0.015, P)
        m.tube((x, y - 0.62, z + 0.35), (x, y + 0.66, z + 0.35), 0.078, "olive", seg=12)
        for e in (-0.62, 0.60):
            m.tube((x, y + e, z + 0.35), (x, y + e + 0.07, z + 0.35), 0.095, "olive", seg=12)
        m.tube((x, y + 0.67, z + 0.35), (x, y + 0.674, z + 0.35), 0.07, "black", seg=10)
        m.cbox(x - 0.16, y + 0.06, z + 0.16, 0.12, 0.26, 0.20, "plain", 0.015, P)
        m.box(x - 0.16, y + 0.193, z + 0.22, 0.07, 0.006, 0.08, "black")
        for i in range(6):
            a = math.radians(206 + i * 25.6)
            p = wall(0.62, a) + Vector((math.cos(a), math.sin(a), 0)) * 0.10
            smoke(m, p + Vector((0, 0, 0.05)), (math.cos(a) * 0.5, -0.25 if i in (2, 3) else 0.1, 0.8), 1, 0.27, 0.046)
            slab(m, [wall(0.4, a - 0.07), wall(0.4, a + 0.07), wall(0.75, a + 0.07), wall(0.75, a - 0.07)], (math.cos(a), math.sin(a), 0.2), 0.07)


def gun(m, missile=True):
    y, z = GUN
    m.part("barrel", (0, y, z))
    m.hull([(a * x, y + b, z + c) for a in (-1, 1) for x, b, c in ((0.20, -0.10, -0.13), (0.20, -0.14, 0.14), (0.15, 0.22, -0.10), (0.15, 0.20, 0.11), (0.11, 0.30, 0.0))], "plain", P, 0.02)
    m.tube((0, y + 0.22, z), (0, y + 0.46, z), 0.115, "plain", 0.095, 14, P).tube((0, y + 0.46, z), (0, y + 0.50, z), 0.102, "plain", seg=14, mat=P)
    m.tube((0, y + 0.50, z), (0, y + 0.86, z), 0.078, "plain", seg=14, mat=P, caps=False).tube((0, y + 0.86, z), (0, y + 0.94, z), 0.09, "plain", seg=14, mat=P)
    m.tube((0, y + 0.94, z), (0, MUZZLE - 0.22, z), 0.060, "plain", 0.056, 14, P, caps=False)
    m.tube((0, MUZZLE - 0.24, z), (0, MUZZLE, z), 0.080, "plain", 0.076, 14, P).tube((0, MUZZLE, z), (0, MUZZLE + 0.003, z), 0.042, "black", seg=12)
    m.tube((0.15, y + 0.10, z + 0.03), (0.15, y + 0.52, z + 0.03), 0.024, "black", 0.018, 7)       # machine gun beside it
    if missile:         # rail over the gun with its wire-guided missile
        zz = z + 0.19
        m.hull([(a * 0.045, y + b, zz + c) for a in (-1, 1) for b, c in ((-0.05, -0.08), (0.05, -0.08), (0.0, 0.03), (0.94, 0.0), (0.94, 0.035))], "plain", P, 0)
        m.tube((0, y + 0.10, zz + 0.10), (0, y + 0.66, zz + 0.10), 0.060, "olive", seg=10).tube((0, y + 0.66, zz + 0.10), (0, y + 0.90, zz + 0.10), 0.060, "4b4d42", 0.012, 10)
        for a in (0.78, 2.36, 3.93, 5.5):
            u = Vector((math.cos(a), 0, math.sin(a)))
            o = Vector((0, y, zz + 0.10))
            for f in (-1, 1):
                facing(m, [o + u * 0.05 + Vector((0, 0.12, 0)), o + u * 0.19 + Vector((0, 0.08, 0)), o + u * 0.19 + Vector((0, 0.18, 0)), o + u * 0.05 + Vector((0, 0.34, 0))], "olive", o + u.cross(Vector((0, 1, 0))) * f)


def build(m, missile=True):
    running_gear(m)
    hull(m)
    turret(m, missile)
    gun(m, missile)
    return m


sk.family("ifv", build)
sk.family("ifv_p", build, False)
REG["track_ifv"] = lambda: sk.link("track_ifv", 0.31, 0.14, 0.075, 0.028)
