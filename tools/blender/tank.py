"""The main battle tank: a post-war medium tank after photographs of the T-55.

Cast dome turret, 100 mm gun with the fume extractor at the muzzle, five large road wheels with a gap behind the
first one, idler in front, sprocket at the back, no return rollers: the upper run of the track lies on the wheels.
Faces +Y, +X is the right side of the vehicle. The physics in scripts/play/rover.gd uses the same numbers.
"""
import math

from mathutils import Vector

from kit import Model
from vehicles import P, REG, _track, driven

TX, TW = 1.32, 0.58          # middle and width of a track
R, HUB = 0.405, 0.45         # road wheel and the height of its axle
WHEELS = (1.90, 0.82, -0.10, -1.02, -1.94)
IDLER = (2.74, 0.74, 0.26)   # y, z, radius
SPROCKET = (-2.76, 0.70, 0.30)
RING = (0.35, 1.50)          # y and z of the turret ring
GUN = (1.30, 1.81)           # y and z of the trunnions
MUZZLE = 6.0


# ================================================================ own shapes ==
def loft(m, rings, c="plain", mat=P, cap=True):
    """Smooth skin over closed rings of points, counter-clockwise from above, from the lowest ring up."""
    rings = [[Vector(p) for p in r] for r in rings]
    n, k = len(rings[0]), len(rings)

    def normal(j, i):
        a = rings[j][(i + 1) % n] - rings[j][i - 1]
        b = rings[min(k - 1, j + 1)][i] - rings[max(0, j - 1)][i]
        return a.cross(b).normalized()
    nr = [[normal(j, i) for i in range(n)] for j in range(k)]
    up = [0.0]
    for j in range(1, k):
        up.append(up[-1] + (rings[j][0] - rings[j - 1][0]).length)
    for j in range(k - 1):
        for i in range(n):
            h = (i + 1) % n
            q = [(j, i), (j, h), (j + 1, h), (j + 1, i)]
            s = 2 * math.pi / n * 1.2
            m._face([rings[a][b] for a, b in q], c, mat, None, [nr[a][b] for a, b in q],
                    [(i * s, up[j]), ((i + 1) * s, up[j]), ((i + 1) * s, up[j + 1]), (i * s, up[j + 1])])
    if cap:
        m._face(rings[-1], c, mat)
    return m


def sheet(m, prof, x0, x1, t=0.018, c="plain", mat=P):
    """Bent metal sheet: side profile [(y, z)] from the back to the front, between x0 and x1."""
    n = len(prof)
    nr = []
    for i in range(n):
        a, b = prof[max(0, i - 1)], prof[min(n - 1, i + 1)]
        nr.append(Vector((0, -(b[1] - a[1]), b[0] - a[0])).normalized())
    for i in range(n - 1):
        (y0, z0), (y1, z1) = prof[i], prof[i + 1]
        m._face([(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)], c, mat, nrm=[nr[i], nr[i], nr[i + 1], nr[i + 1]])
        a, b = nr[i] * t, nr[i + 1] * t
        lo0, lo1 = (y0 - a.y, z0 - a.z), (y1 - b.y, z1 - b.z)
        m._face([(x0, *lo1), (x1, *lo1), (x1, *lo0), (x0, *lo0)], c, mat, nrm=[-nr[i + 1], -nr[i + 1], -nr[i], -nr[i]])
        m._face([(x1, *lo0), (x1, *lo1), (x1, y1, z1), (x1, y0, z0)], c, mat)
        m._face([(x0, *lo1), (x0, *lo0), (x0, y0, z0), (x0, y1, z1)], c, mat)
    return m


def ring(m, x, y, z, r0, r1, s, c, mat="body", seg=20):
    """Flat ring that faces along x: s = 1 to the right, -1 to the left."""
    for i in range(seg):
        a, b = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
        q = [(x, y + math.cos(t) * r, z + math.sin(t) * r) for t, r in ((a, r0), (a, r1), (b, r1), (b, r0))]
        m._face(q if s > 0 else q[::-1], c, mat)
    return m


def loop(m, p, out, w=0.10, d=0.045, r=0.008):
    """Small welded handle on a wall. out: direction away from the wall."""
    p, out = Vector(p), Vector(out).normalized()
    side = out.cross(Vector((0, 0, 1))).normalized() * w / 2
    m.pipe([p - side, p - side + out * d, p + side + out * d, p + side], r, "steel", 4)


# =============================================================== running gear ==
def road_wheel(m, x, y, z, s):
    """Double wheel with five ribs and a rubber tyre. s: side of the vehicle."""
    for dx in (-0.155, 0.155):
        m.tube((x + dx - 0.075, y, z), (x + dx + 0.075, y, z), R, "rubber", seg=22, caps=False)
        for f in (-1, 1):
            ring(m, x + dx + f * 0.075, y, z, 0.335, R, f, "rubber", seg=22)
            ring(m, x + dx + f * 0.07, y, z, 0.285, 0.337, f, "plain", P, 22)
        m.tube((x + dx - 0.02, y, z), (x + dx + 0.02, y, z), 0.30, "olive", seg=16)
    o = x + s * 0.175   # the disc one sees from outside, with its ribs
    for k in range(5):
        t = 2 * math.pi * k / 5 + 0.3
        u, v = Vector((0, math.cos(t), math.sin(t))), Vector((0, -math.sin(t), math.cos(t)))
        c = Vector((o, y, z))
        pts = []
        for r, w, h in ((0.07, 0.05, 0.075), (0.31, 0.085, 0.045)):
            for e in (-1, 1):
                pts += [c + u * r + v * w * e, c + u * r + v * w * 0.45 * e + Vector((s * h, 0, 0))]
        m.hull(pts, "plain", P, 0)
    m.tube((x - s * 0.2, y, z), (o + s * 0.095, y, z), 0.115, "plain", seg=14, mat=P)
    m.tube((o + s * 0.095, y, z), (o + s * 0.125, y, z), 0.07, "steel", 0.055, seg=10)


def sprocket(m, x, y, z, r, s):
    for dx in (-0.19, 0.19):
        for f in (-1, 1):
            xx = x + dx + f * 0.022
            for i in range(28):
                a, b = 2 * math.pi * i / 28, 2 * math.pi * (i + 1) / 28
                ra, rb = (r * 1.13 if j % 2 else r * 0.93 for j in (i, i + 1))
                q = [(xx, y, z), (xx, y + math.cos(a) * ra, z + math.sin(a) * ra), (xx, y + math.cos(b) * rb, z + math.sin(b) * rb)]
                m._face(q if f > 0 else q[::-1], "steel")
                if f > 0:
                    w = [(x + dx - 0.022, *q[1][1:]), (x + dx - 0.022, *q[2][1:])]
                    m._face([w[0], w[1], q[2], q[1]], "steel")
    m.tube((x - 0.19, y, z), (x + 0.19, y, z), r * 0.62, "plain", seg=14, mat=P)
    m.tube((x + s * 0.2, y, z), (x + s * 0.27, y, z), r * 0.5, "plain", r * 0.42, seg=12, mat=P)
    for k in range(6):
        t = math.pi * k / 3
        m.tube((x + s * 0.212, y + math.cos(t) * 0.2, z + math.sin(t) * 0.2), (x + s * 0.228, y + math.cos(t) * 0.2, z + math.sin(t) * 0.2), 0.018, "steel", seg=5)


def idler(m, x, y, z, r, s):
    for dx in (-0.15, 0.15):
        m.tube((x + dx - 0.05, y, z), (x + dx + 0.05, y, z), r, "steel", seg=18, caps=False)
        for f in (-1, 1):
            ring(m, x + dx + f * 0.05, y, z, r * 0.74, r, f, "plain", P, 18)
        m.tube((x + dx - 0.015, y, z), (x + dx + 0.015, y, z), r * 0.8, "olive", seg=14)
    for k in range(6):
        t = math.pi * k / 3
        u = Vector((0, math.cos(t), math.sin(t)))
        m.tube(Vector((x + s * 0.18, y, z)) + u * 0.05, Vector((x + s * 0.18, y, z)) + u * r * 0.8, 0.026, "plain", seg=5, mat=P)
    m.tube((x - s * 0.15, y, z), (x + s * 0.25, y, z), 0.075, "plain", seg=12, mat=P)


def track_profile():
    """Outline of the track from the side, clockwise from the sprocket along the ground. The game draws the same one."""
    out = []
    y, z, r = SPROCKET
    for k in range(6):
        t = math.radians(95 + 27 * k)
        out.append((y + math.cos(t) * (r + 0.03), z + math.sin(t) * (r + 0.03)))
    out.append((WHEELS[-1] - 0.12, HUB - R - 0.01))
    out.append((WHEELS[0] + 0.12, HUB - R - 0.01))
    y, z, r = IDLER
    for k in range(6):
        t = math.radians(-58 + 29 * k)
        out.append((y + math.cos(t) * (r + 0.03), z + math.sin(t) * (r + 0.03)))
    top = HUB + R + 0.03
    out += [(WHEELS[0], top + 0.05), (WHEELS[1], top), (WHEELS[2], top), (WHEELS[3], top), (WHEELS[4], top + 0.06)]
    return out


def running_gear(m):
    split = getattr(m, "split", False)
    for s in (-1, 1):
        x, n = s * TX, "lr"[s > 0]
        if split:
            m.part("track_" + n)
        _track(m, x, TW, track_profile())
        for i, y in enumerate(WHEELS):
            if split:
                m.part("wheel_%s%d" % (n, i), (x, y, HUB))
            m.spinning(y, HUB)
            road_wheel(m, x, y, HUB, s)
        for k, (f, (y, z, r)) in enumerate(((sprocket, SPROCKET), (idler, IDLER))):
            if split:
                m.part("cog_%s%d" % (n, k), (x, y, z))
            m.spinning(y, z)
            f(m, x, y, z, r, s)
        m.spinning(None, 0).part("body")
        for y in WHEELS:   # swing arms behind the wheels
            m.tube((s * 0.99, y + 0.2, 0.60), (s * 1.06, y, HUB), 0.06, "framed", seg=6)
        m.tube((s * 0.95, SPROCKET[0], SPROCKET[1]), (s * 1.10, SPROCKET[0], SPROCKET[1]), 0.27, "plain", 0.2, seg=16, mat=P)


# ======================================================================= hull ==
def stowage(m, s, y0, y1, h=0.3, w=0.54, ribs=2, strap=True):
    """Pressed steel box or flat fuel tank on a track guard."""
    x, y, l = s * 1.35, (y0 + y1) / 2, abs(y1 - y0)
    m.cbox(x, y, 1.145, w, l, h, "plain", 0.028, P)
    o = s * (1.35 + w / 2)
    for i in range(ribs):
        z = 1.145 + h * (i + 1) / (ribs + 1)
        for e in (-0.25, 0.25):
            m.cbox(o, y + e * l, z - 0.018, 0.022, l * 0.36, 0.036, "plain", 0.01, P)
    m.box(x, y, 1.145 + h, w * 0.94, l * 0.96, 0.008, "plain", P)
    if strap:
        for e in (-0.36, 0.36):
            m.box(x, y + e * l, 1.145 + h, w + 0.01, 0.035, 0.014, "steel")
            m.box(o + s * 0.008, y + e * l, 1.15, 0.012, 0.035, h, "steel")
            m.box(o + s * 0.02, y + e * l, 1.145 + h * 0.62, 0.03, 0.05, 0.06, "steel")


def hull(m):
    side = [(3.02, 0.97), (2.10, 1.50), (-2.78, 1.50), (-2.98, 1.40), (-2.82, 0.50), (-2.70, 0.43), (2.20, 0.43)]
    m.hull([(x, y, z) for x in (-1.03, 1.03) for y, z in side], "plain", P, 0.02)
    # front: weld seam, row of bolts, hooks, lamps behind a guard, splash board
    m.tube((-1.02, 3.02, 0.985), (1.02, 3.02, 0.985), 0.016, "plain", seg=5, mat=P)
    g = Vector((0, 0.52, 0.92)).normalized()      # out of the upper front plate
    d = Vector((0, 0.92, -0.53)).normalized()     # down along it

    def front(x, t, h=0.0):
        """Point on the upper front plate: t = 0 at the roof, 1 at the nose."""
        return Vector((x, 2.10 + 0.92 * t, 1.50 - 0.53 * t)) + g * h
    for i in range(9):
        p = front(-0.88 + i * 0.22, 0.93)
        m.tube(p, p + g * 0.018, 0.02, "steel", seg=6)
    for s in (-1, 1):
        p = front(s * 0.62, 0.72)
        m.hull([p + Vector((a * 0.05, 0, 0)) + d * b + g * h for a in (-1, 1) for b, h in ((-0.12, 0), (0.13, 0), (-0.06, 0.06), (0.06, 0.06))], "plain", P, 0)
        m.pipe([p + g * 0.05 - d * 0.02, p + g * 0.13 + d * 0.01, p + g * 0.15 + d * 0.09, p + g * 0.08 + d * 0.13], 0.022, "steel", 6)
    for a, b in (((-0.98, 0.28), (0, 0.16)), ((0, 0.16), (0.98, 0.28))):
        p, q = front(*a), front(*b)
        m._face([p, q, q + g * 0.1, p + g * 0.1], "plain", P)
        m._face([p + g * 0.1, q + g * 0.1, q, p], "plain", P)
    for x in (0.66, 0.88):
        p = front(x, 0.42, 0.11)
        m.tube(p - Vector((0, 0.05, 0)), p + Vector((0, 0.07, 0)), 0.085, "olive", 0.095, 14)
        m.tube(p + Vector((0, 0.07, 0)), p + Vector((0, 0.078, 0)), 0.082, "cream", seg=14)
    for x in (0.53, 0.77, 1.01):
        m.pipe([front(x, 0.30), front(x, 0.30, 0.25), front(x, 0.62, 0.22), front(x, 0.66)], 0.013, "steel", 5)
    m.pipe([front(0.53, 0.30, 0.25), front(1.01, 0.30, 0.25)], 0.013, "steel", 5)
    m.pipe([front(0.53, 0.62, 0.22), front(1.01, 0.62, 0.22)], 0.013, "steel", 5)
    # driver on the left
    m.cbox(-0.50, 1.80, 1.50, 0.62, 0.46, 0.045, "plain", 0.02, P)
    m.cyl(-0.50, 1.80, 1.545, 0.06, 0.02, "steel", seg=10)
    for x in (-0.64, -0.36):
        m.cbox(x, 2.00, 1.50, 0.18, 0.09, 0.09, "plain", 0.012, P)
        m.box(x, 2.045, 1.525, 0.13, 0.008, 0.045, "black")
    # track guards with boxes
    for s in (-1, 1):
        a, b = sorted((s * 1.03, s * 1.66))
        sheet(m, [(-2.70, 1.14), (2.42, 1.14)], a, b)
        sheet(m, [(2.42, 1.14), (2.66, 1.125), (2.88, 1.075), (3.06, 0.985), (3.19, 0.86), (3.25, 0.74)], a, b)
        sheet(m, [(-3.24, 0.80), (-3.14, 0.93), (-3.00, 1.05), (-2.86, 1.115), (-2.70, 1.14)], a, b)
        for x in (a, b):
            m.pipe([(x, 2.42, 1.135), (x, 2.66, 1.12), (x, 2.88, 1.07), (x, 3.06, 0.98), (x, 3.19, 0.855), (x, 3.25, 0.735)], 0.013, "olive", 5)
        m.pipe([(a, 3.25, 0.735), (b, 3.25, 0.735)], 0.013, "olive", 5)
        for y, z in ((2.66, 1.13), (2.88, 1.08), (3.06, 0.99)):
            m.tube((a, y, z), (b, y, z), 0.011, "plain", seg=5, mat=P)
        m.pipe([(s * 1.655, -2.7, 1.128), (s * 1.655, 2.42, 1.128)], 0.014, "olive", 5)
        for y in (-2.3, -0.9, 0.5, 1.9):   # brackets below
            m.hull([(s * 1.03, y + e, z) for e in (-0.012, 0.012) for z in (0.95, 1.12)] + [(s * 1.6, y + e, 1.12) for e in (-0.012, 0.012)], "plain", P, 0)
    stowage(m, -1, 1.15, 2.25, 0.26)
    stowage(m, -1, -0.25, 1.05, 0.22, 0.52)
    stowage(m, -1, -2.55, -1.10, 0.37, 0.56)
    stowage(m, 1, 1.25, 2.25, 0.24)
    stowage(m, 1, 0.05, 1.15, 0.24)
    stowage(m, 1, -1.20, -0.05, 0.24)
    stowage(m, 1, -2.50, -1.32, 0.33, 0.56)
    # exhaust between the boxes on the left
    m.cbox(-1.37, -0.68, 1.145, 0.5, 0.56, 0.17, "rust", 0.03)
    m.box(-1.635, -0.68, 1.175, 0.02, 0.46, 0.1, "black")
    for k in (-0.16, 0, 0.16):
        m.box(-1.648, -0.68 + k, 1.165, 0.012, 0.03, 0.12, "rust")
    # engine deck
    m.cbox(0, -1.28, 1.50, 1.9, 0.62, 0.03, "plain", 0.012, P)
    m.cbox(0, -1.92, 1.50, 1.9, 0.58, 0.035, "plain", 0.012, P)
    for x in (-0.48, 0.48):
        m.box(x, -1.92, 1.535, 0.72, 0.40, 0.012, "grilled")
        m.box(x, -1.28, 1.53, 0.30, 0.22, 0.02, "plain", P)
    m.cbox(0, -2.47, 1.50, 1.9, 0.42, 0.045, "plain", 0.012, P)
    m.box(0, -2.47, 1.545, 1.7, 0.28, 0.012, "grilled")
    for i in range(8):
        for y in (-0.995, -1.60, -2.235):
            m.tube((-0.9 + i * 0.257, y, 1.50), (-0.9 + i * 0.257, y, 1.55), 0.016, "steel", seg=5)
    cable = [(0.93, 1.45, 1.54), (0.96, 0.6, 1.55), (0.95, -0.5, 1.55), (0.93, -1.5, 1.56), (0.85, -2.3, 1.57)]
    m.pipe(cable, 0.018, "steel", 6)
    # back: drum brackets, hooks, round covers, number plate, lamps
    n = Vector((0, -0.90, 0.16)).normalized()

    def back(x, z, h=0.0):
        return Vector((x, -2.98 + (1.40 - z) * 0.16 / 0.90, z)) + n * h
    for x in (-0.78, -0.30, 0.30, 0.78):
        for z in (1.36, 1.08):
            m.tube(back(x - 0.025, z, 0.06), back(x + 0.025, z, 0.06), 0.06, "plain", seg=10, mat=P)
        m.hull([back(x + a * 0.022, z, h) for a in (-1, 1) for z, h in ((1.40, 0), (1.40, 0.09), (1.04, 0), (1.04, 0.07))], "plain", P, 0)
    for s in (-1, 1):
        p = back(s * 0.66, 0.70)
        m.hull([p + Vector((a * 0.06, 0, b)) + n * h for a in (-1, 1) for b, h in ((-0.1, 0), (0.1, 0), (-0.05, 0.07), (0.05, 0.07))], "plain", P, 0)
        m.pipe([p + n * 0.05, p + n * 0.17 + Vector((0, 0, 0.02)), p + n * 0.2 - Vector((0, 0, 0.07)), p + n * 0.11 - Vector((0, 0, 0.12))], 0.026, "steel", 6)
        m.tube(back(s * 0.93, 1.30), back(s * 0.93, 1.30, 0.07), 0.035, "warn", seg=8)
    for x, z, r in ((-0.42, 0.80, 0.10), (0.42, 0.80, 0.10), (0.0, 0.95, 0.13)):
        m.tube(back(x, z), back(x, z, 0.025), r, "plain", seg=14, mat=P)
        for k in range(6):
            t = math.pi * k / 3
            p = back(x + math.cos(t) * r * 0.75, z + math.sin(t) * r * 0.75, 0.025)
            m.tube(p, p + n * 0.012, 0.012, "steel", seg=5)


# ===================================================================== turret ==
H = 0.80


def dome(t, a):
    """Point on the cast turret: t = height 0..1, a = angle, 0 to the right, 90 degrees ahead."""
    s = (1.0 - min(1.0, t) ** 2.15) ** (1 / 2.15)
    s *= 1.0 - 0.035 * max(0.0, 0.14 - t) / 0.14      # tucked in above the ring
    c, n = math.cos(a), math.sin(a)
    x = 1.25 * s * math.copysign(abs(c) ** 0.96, c)
    y = (1.40 if n > 0 else 1.34) * s * n - 0.16 * t
    return Vector((x, RING[0] + y, RING[1] + 0.03 + H * t))


def skin(t, deg, out=0.0):
    """Point on the turret and the direction out of it."""
    a, e = math.radians(deg), 0.01
    p = dome(t, a)
    n = (dome(t, a + e) - dome(t, a - e)).cross(dome(min(0.995, t + e), a) - dome(max(0, t - e), a)).normalized()
    return p + n * out, n


def turret(m):
    y0, z0 = RING
    m.part("turret", (0, y0, z0))
    m.cyl(0, y0, z0 - 0.02, 1.10, 0.07, "plain", seg=32, mat=P)
    rows = (0.0, 0.07, 0.16, 0.28, 0.42, 0.56, 0.70, 0.82, 0.91, 0.965)
    seg = 40
    loft(m, [[dome(t, 2 * math.pi * i / seg) for i in range(seg)] for t in rows])
    top = z0 + 0.03 + H * 0.965
    # roof: commander on the left under a cupola, loader on the right
    cx, cy = -0.46, y0 - 0.30
    m.cyl(cx, cy, top - 0.18, 0.43, 0.215, "plain", 0.385, 24, P)
    m.cyl(cx, cy, top, 0.35, 0.11, "plain", 0.33, 22, P)
    for k in range(12):
        t = 2 * math.pi * k / 12
        m.tube((cx + math.cos(t) * 0.372, cy + math.sin(t) * 0.372, top + 0.03), (cx + math.cos(t) * 0.372, cy + math.sin(t) * 0.372, top + 0.048), 0.014, "steel", seg=5)
    m.cyl(cx, cy - 0.03, top + 0.11, 0.27, 0.03, "plain", 0.25, 20, P)
    m.pipe([(cx - 0.1, cy - 0.12, top + 0.14), (cx - 0.1, cy - 0.12, top + 0.175), (cx + 0.1, cy - 0.12, top + 0.175), (cx + 0.1, cy - 0.12, top + 0.14)], 0.009, "steel", 5)
    for x in (-0.15, 0.0, 0.15):
        m.cbox(cx + x, cy + 0.27 - abs(x) * 0.25, top + 0.09, 0.12, 0.08, 0.075, "plain", 0.01, P)
        m.box(cx + x, cy + 0.312 - abs(x) * 0.25, top + 0.115, 0.085, 0.006, 0.035, "black")
    lamp(m, (cx, cy + 0.50, top + 0.16), 0.115, 0.17)
    m.tube((cx, cy + 0.46, top - 0.06), (cx, cy + 0.46, top + 0.08), 0.022, "steel", seg=6)
    lx, ly = 0.46, y0 - 0.22
    m.cyl(lx, ly, top - 0.19, 0.40, 0.21, "plain", 0.345, 22, P)
    m.cyl(lx, ly, top, 0.29, 0.055, "plain", 0.27, 20, P)
    m.pipe([(lx - 0.09, ly - 0.1, top + 0.05), (lx - 0.09, ly - 0.1, top + 0.085), (lx + 0.09, ly - 0.1, top + 0.085), (lx + 0.09, ly - 0.1, top + 0.05)], 0.009, "steel", 5)
    # empty cradle for an anti-aircraft gun in front of the loader
    m.tube((lx, ly + 0.36, top - 0.05), (lx, ly + 0.36, top + 0.16), 0.035, "framed", seg=8)
    m.tube((lx - 0.11, ly + 0.36, top + 0.17), (lx + 0.11, ly + 0.36, top + 0.17), 0.03, "framed", seg=8)
    for s in (-1, 1):
        m.cbox(lx + s * 0.1, ly + 0.40, top + 0.14, 0.025, 0.24, 0.12, "framed", 0.008)
    m.tube((lx, ly + 0.22, top + 0.23), (lx, ly + 0.62, top + 0.25), 0.028, "framed", seg=8)
    # sight and gun ports beside the mantlet
    p, n = skin(0.42, 112)
    m.tube(p - n * 0.06, p + n * 0.012, 0.075, "plain", seg=14, mat=P).tube(p + n * 0.012, p + n * 0.014, 0.05, "black", seg=12)
    p, n = skin(0.36, 72)
    m.tube(p - n * 0.05, p + n * 0.01, 0.045, "plain", seg=12, mat=P).tube(p + n * 0.01, p + n * 0.012, 0.028, "black", seg=10)
    m.cbox(-0.36, y0 + 0.48, top - 0.10, 0.2, 0.24, 0.13, "plain", 0.02, P)
    m.box(-0.36, y0 + 0.603, top - 0.045, 0.14, 0.006, 0.05, "black")
    # rails along the sides, handles all around the back, aerial
    for a0, a1 in ((-28, 34), (146, 208)):
        pts = [skin(0.50, a0 + (a1 - a0) * i / 7, 0.07)[0] for i in range(8)]
        m.pipe([skin(0.50, a0)[0]] + pts + [skin(0.50, a1)[0]], 0.014, "steel", 6)
    for t, list_ in ((0.30, range(200, 345, 18)), (0.62, range(208, 340, 22))):
        for a in list_:
            loop(m, *skin(t, a))
    for a in (52, 130):
        p, n = skin(0.20, a)
        m.pipe([p, p + n * 0.09, p + n * 0.1 + Vector((0, 0, 0.08))], 0.02, "steel", 6)
    p, n = skin(0.86, 215)
    m.cyl(p.x, p.y, p.z - 0.04, 0.05, 0.14, "framed", seg=10).tube((p.x, p.y, p.z + 0.1), (p.x - 0.06, p.y - 0.16, p.z + 1.7), 0.008, "black", seg=4)


def lamp(m, p, r, l):
    """Round searchlight that looks ahead."""
    x, y, z = p
    m.tube((x, y - l * 0.5, z), (x, y - l * 0.15, z), r * 0.55, "plain", r, 18, P)
    m.tube((x, y - l * 0.15, z), (x, y + l * 0.5, z), r, "plain", seg=18, mat=P)
    m.tube((x, y + l * 0.5, z), (x, y + l * 0.5 + 0.012, z), r * 1.06, "framed", seg=18)
    m.tube((x, y + l * 0.5 + 0.012, z), (x, y + l * 0.5 + 0.016, z), r * 0.9, "black", seg=16)


def gun(m):
    y, z = GUN
    m.part("barrel", (0, y, z))
    # canvas cover over the mantlet
    body = []
    for yy, rx, rz in ((y + 0.06, 0.34, 0.31), (y + 0.24, 0.31, 0.29), (y + 0.38, 0.23, 0.23), (y + 0.50, 0.185, 0.185), (y + 0.58, 0.15, 0.15)):
        body.append([(-math.cos(2 * math.pi * i / 18) * rx, yy, z + math.sin(2 * math.pi * i / 18) * rz) for i in range(18)])
    loft(m, body, "tarp", "body")
    for yy, r in ((y + 0.385, 0.235), (y + 0.575, 0.158)):
        m.tube((0, yy, z), (0, yy + 0.03, z), r, "framed", seg=16)
    a, b = y + 0.5, MUZZLE
    m.tube((0, a, z), (0, a + 1.1, z), 0.112, "plain", 0.105, 18, P)
    m.tube((0, a + 1.1, z), (0, b - 0.62, z), 0.098, "plain", 0.082, 18, P)
    m.tube((0, a + 1.08, z), (0, a + 1.13, z), 0.112, "plain", 0.1, 18, P)
    # fume extractor right behind the muzzle
    m.tube((0, b - 0.70, z), (0, b - 0.60, z), 0.084, "plain", 0.126, 18, P)
    m.tube((0, b - 0.60, z), (0, b - 0.10, z), 0.126, "plain", seg=18, mat=P)
    m.tube((0, b - 0.10, z), (0, b - 0.04, z), 0.126, "plain", 0.1, 18, P)
    for yy in (b - 0.585, b - 0.13):
        m.tube((0, yy, z), (0, yy + 0.025, z), 0.134, "plain", seg=18, mat=P)
    m.tube((0, b - 0.04, z), (0, b, z), 0.1, "dark", seg=18)
    m.tube((0, b, z), (0, b + 0.004, z), 0.056, "black", seg=14)
    # large searchlight on the right, moving with the gun
    m.pipe([(0.2, y + 0.28, z + 0.1), (0.36, y + 0.30, z + 0.28), (0.44, y + 0.30, z + 0.36)], 0.028, "framed", 6)
    lamp(m, (0.44, y + 0.34, z + 0.50), 0.18, 0.26)
    m.pipe([(0.44 - 0.2, y + 0.3, z + 0.50), (0.44 - 0.2, y + 0.3, z + 0.34), (0.44 + 0.2, y + 0.3, z + 0.34), (0.44 + 0.2, y + 0.3, z + 0.50)], 0.014, "framed", 5)


@driven
def tank(m=None):
    m = m or Model("tank")
    running_gear(m)
    hull(m)
    turret(m)
    gun(m)
    return m


def track_steel():
    """One link of the all-steel track: z points towards the wheels, the lugs to the ground."""
    m = Model("track_steel", ao_ground=False)
    m.box(0, 0, -0.012, 0.50, 0.112, 0.024, "track", bottom=True)
    for x in (-0.2, 0.0, 0.2):
        m.hull([(x + a * 0.075, b * 0.03, -0.01) for a in (-1, 1) for b in (-1, 1)] + [(x + a * 0.055, b * 0.014, -0.036) for a in (-1, 1) for b in (-1, 1)], "steel", "body", 0)
    for x in (-0.262, 0.262):
        m.hull([(x + a * 0.028, b * 0.062, c * 0.022) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)], "track", "body", 0)
    m.hull([(0.032 * a, 0.035 * b, 0.01) for a in (-1, 1) for b in (-1, 1)] + [(0.014 * a, 0.012 * b, 0.085) for a in (-1, 1) for b in (-1, 1)], "steel", "body", 0)
    for y in (-0.062,):
        m.tube((-0.285, y, 0), (0.285, y, 0), 0.014, "steel", seg=6)
    return m


def tank_body():
    """Hull, turret and gun without any running gear. The game puts them over the open chassis of chassis.py."""
    m = Model("tank_body")
    hull(m)
    for s in (-1, 1):     # housing of the final drive, it ends at the hub of the sprocket
        m.tube((s * 0.95, SPROCKET[0], SPROCKET[1]), (s * 1.10, SPROCKET[0], SPROCKET[1]), 0.27, "plain", 0.2, seg=20, mat=P)
    turret(m)
    gun(m)
    return m


REG["track_steel"] = track_steel
REG["tank_body"] = tank_body
