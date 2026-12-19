"""The main battle tank: a T-72A after photographs, with its modifications.

Low cast turret with smoke launchers, 125 mm gun in a thermal sleeve, six die-cast road wheels, idler in front, sprocket
at the back, three return rollers. tank_b: T-72B with blocks of reactive armour. tank_p: mine plough KMT-6 and snorkel.
Faces +Y, +X is the right side of the vehicle. The physics in scripts/play/rover.gd uses the same numbers.
"""
import math

from mathutils import Vector

import soviet_kit as sk
from kit import Model
from soviet_kit import DARKG, TAU, bolt, crate, facing, headlight, hook, loft, loop, row, scope, sheet, slab, smoke, wire
from vehicles import P, REG, _track

TX, TW = 1.395, 0.56         # middle and width of a track
R, HUB = 0.375, 0.42         # road wheel and the height of its axle
WHEELS = (2.08, 1.23, 0.38, -0.47, -1.32, -2.17)
IDLER = (2.86, 0.71, 0.27)   # y, z, radius
SPROCKET = (-2.94, 0.70, 0.305)
ROLLERS = ((1.62, 0.86, 0.11), (-0.06, 0.86, 0.11), (-1.75, 0.86, 0.11))
RING = (0.20, 1.42)          # y and z of the turret ring
GUN = (1.22, 1.74)           # y and z of the trunnions
MUZZLE = 6.15
ROOF, FENDER = 1.42, 1.06
W = 1.07                     # half the width of the hull between the tracks
NOSE = (3.26, 0.93)
SIDE = [NOSE, (2.02, ROOF), (-2.98, ROOF), (-3.18, 1.28), (-3.06, 0.62), (-2.86, 0.47), (2.64, 0.47)]


# =============================================================== running gear ==
def running_gear(m):
    for s in (-1, 1):
        x, n = s * TX, "lr"[s > 0]
        if getattr(m, "split", False):
            m.part("track_" + n)
        _track(m, x, TW, sk.outline((SPROCKET, IDLER), WHEELS, HUB, R, ROLLERS))
        for i, y in enumerate(WHEELS):
            sk.rotor(m, "wheel_%s%d" % (n, i), x, y, HUB)
            sk.track_wheel(m, x, y, HUB, s, R, 0.40, 8, 0.042, 0.055, 0.46)
        sk.rotor(m, "cog_%s0" % n, x, *SPROCKET[:2])
        sk.sprocket(m, x, SPROCKET[0], SPROCKET[1], s, SPROCKET[2], 0.36, 14)
        sk.rotor(m, "cog_%s1" % n, x, *IDLER[:2])
        sk.idler(m, x, IDLER[0], IDLER[1], s, IDLER[2], 0.36)
        m.spinning(None, 0).part("body")
        for y, z, r in ROLLERS:
            sk.roller(m, x - s * 0.06, y, z, s, r, 0.16, s * W)
        for y in WHEELS:   # swing arms behind the wheels
            m.tube((s * W, y + 0.24, 0.56), (s * 1.16, y, HUB), 0.055, "framed", seg=6)
        m.tube((s * W, SPROCKET[0], SPROCKET[1]), (s * 1.16, SPROCKET[0], SPROCKET[1]), 0.27, "plain", 0.2, seg=14, mat=P)


# ======================================================================= hull ==
G = Vector((0, ROOF - NOSE[1], NOSE[0] - 2.02)).normalized()       # out of the upper front plate
D = Vector((0, NOSE[0] - 2.02, NOSE[1] - ROOF)).normalized()      # down along it


def front(x, t, h=0.0):
    """Point on the upper front plate: t = 0 at the roof, 1 at the nose."""
    return Vector((x, 2.02 + (NOSE[0] - 2.02) * t, ROOF + (NOSE[1] - ROOF) * t)) + G * h


def back(x, z, h=0.0):
    """Point on the rear plate, h out of it."""
    u = (1.28 - z) / 0.66
    return Vector((x, -3.18 + 0.12 * u - h * 0.98, z - h * 0.18))


def fenders(m, skirts=True):
    for s in (-1, 1):
        a, b = sorted((s * W, s * 1.70))
        sheet(m, [(-2.75, FENDER), (2.45, FENDER)], a, b)
        bow = [(2.45, FENDER + 0.005), (2.72, FENDER + 0.01), (2.98, 1.045), (3.20, 0.96), (3.35, 0.82), (3.40, 0.66)]
        sheet(m, bow, a, b)
        for x in (0.10, 0.30, 0.50):      # pressed ribs of the front mudguard, a rolled edge and its bolts
            wire(m, [(s * (W + x), y, z + 0.012) for y, z in bow], 0.016, "plain", 4)
        wire(m, [(b if s > 0 else a, y, z) for y, z in bow], 0.016, "plain", 4)
        row(m, (s * 1.14, 3.405, 0.72), (s * 1.64, 3.405, 0.72), 4, (0, 1, 0.2), 0.014)
        slab(m, [(a + 0.02, 3.39, 0.67), (b - 0.02, 3.39, 0.67), (b - 0.02, 3.30, 0.50), (a + 0.02, 3.30, 0.50)], (0, 1, -0.4), 0.012, DARKG)
        sheet(m, [(-3.34, 0.80), (-3.27, 0.95), (-3.12, 1.045), (-2.75, FENDER)], a, b)
        slab(m, [(a + 0.02, -3.33, 0.81), (b - 0.02, -3.33, 0.81), (b - 0.02, -3.31, 0.48), (a + 0.02, -3.31, 0.48)], (0, -1, 0), 0.015, DARKG)
        if not skirts:
            continue
        x = s * 1.715       # rubber skirts on a steel rail; every sheet hangs a little differently
        m.box(x, 0.0, 0.97, 0.025, 5.2, 0.09, "plain", P)
        for i in range(5):
            y0, y1 = 2.58 - i * 1.035, 2.58 - i * 1.035 - 1.02
            k = (0.012, 0.028, 0.006, 0.022, 0.016)[i]
            q = [(x, y0, 0.98), (x, y1, 0.98), (x + s * k, y1 + 0.03, 0.62), (x + s * k * 1.5, y0 - (0.16 if i == 0 else 0.0), 0.62)]
            facing(m, q, DARKG, (0, 0, 0.8))
            facing(m, q, DARKG, (s * 9, 0, 0.8))
            row(m, (x + s * 0.013, y0 - 0.1, 1.015), (x + s * 0.013, y1 + 0.1, 1.015), 4, (s, 0, 0), 0.015)
            m.box(x + s * 0.012, y0 - 0.01, 0.63, 0.012, 0.03, 0.36, "plain", P)


def deck(m):
    """Engine deck: access plate, air intake, radiator louvres, fan outlet at the back."""
    m.cbox(0, -1.42, ROOF, 1.96, 0.50, 0.03, "plain", 0.01, P)
    for x in (-0.62, 0.0, 0.62):
        m.box(x, -1.42, ROOF + 0.03, 0.36, 0.28, 0.018, "plain", P)
    row(m, (-0.93, -1.20, ROOF + 0.03), (0.93, -1.20, ROOF + 0.03), 9, (0, 0, 1), 0.017)
    row(m, (-0.93, -1.64, ROOF + 0.03), (0.93, -1.64, ROOF + 0.03), 9, (0, 0, 1), 0.017)
    for x in (-0.5, 0.5):
        sk.louvre(m, x, -2.02, ROOF, 0.90, 0.58, 6)
    sk.louvre(m, 0, -2.68, ROOF, 1.86, 0.42, 5)
    for x in (-0.94, 0.94):
        loop(m, (x, -2.36, ROOF), (0, 0, 1), 0.14, 0.05, 0.011)


def boxes(m):
    """Fuel tanks on the right, stowage and the exhaust on the left, nearly level with the roof."""
    for y0, y1, h in ((2.25, 1.28, 0.28), (1.24, 0.14, 0.31), (0.10, -1.02, 0.31), (-1.06, -2.10, 0.31), (-2.14, -2.66, 0.28)):
        crate(m, 1.385, (y0 + y1) / 2, FENDER, 0.60, y0 - y1, h, 0, 2, "plain", 0.035, 2)
        m.box(1.385, (y0 + y1) / 2, FENDER + h, 0.10, 0.10, 0.02, "steel")
    for y0, y1, h in ((2.25, 1.42, 0.26), (1.38, 0.30, 0.31), (0.26, -0.95, 0.31)):
        crate(m, -1.385, (y0 + y1) / 2, FENDER, 0.60, y0 - y1, h, 180, 2, "plain", 0.035, 1)
    crate(m, -1.385, -2.38, FENDER, 0.60, 0.52, 0.28, 180, 1, "plain", 0.03, 1)
    # the exhaust leaves the hull on the left, a ribbed box with fins
    m.cbox(-1.36, -1.55, FENDER, 0.56, 1.02, 0.27, "plain", 0.02, P)
    m.box(-1.652, -1.55, FENDER + 0.05, 0.02, 0.86, 0.19, "black")
    for k in range(8):
        m.box(-1.675, -1.94 + k * 0.112, FENDER + 0.03, 0.05, 0.02, 0.22, "5b463a", bottom=True)
    for z in (FENDER + 0.03, FENDER + 0.25):
        m.box(-1.675, -1.55, z, 0.06, 0.92, 0.015, "5b463a", bottom=True)


def nose(m):
    """Front plates: splash board, ribs, lamps, hooks, cables, dozer blade, the driver's hatch."""
    for s in (-1, 1):       # V-shaped splash board, its point towards the nose
        p, q = front(s * 0.90, 0.10), front(0, 0.52)
        k = D * 0.018
        facing(m, [p, q, q + G * 0.095, p + G * 0.095], "plain", p - D, P)
        facing(m, [p - k, q - k, q - k + G * 0.095, p - k + G * 0.095], "plain", p + D, P)
        facing(m, [p - k + G * 0.095, q - k + G * 0.095, q + G * 0.095, p + G * 0.095], "plain", p - G, P)
        # lamp in its recess beside the mudguard, tow hook, marker light, cable
        headlight(m, front(s * 0.84, 0.28, 0.13), 0.088, 0.035, "plain", "cream" if s < 0 else "black")
        hook(m, front(s * 0.56, 0.80), G, D, 1.0)
        m.tube((s * 1.16, 2.60, FENDER + 0.02), (s * 1.16, 2.60, FENDER + 0.10), 0.03, "plain", seg=6, mat=P).ball(s * 1.16, 2.60, FENDER + 0.11, 0.032, "5f9a6b", 6, 4)
        wire(m, [front(s * x, t, 0.03) for x, t in ((0.56, 0.72), (0.70, 0.64), (0.74, 0.54), (0.64, 0.50), (0.40, 0.58), (0.10, 0.66 + s * 0.02), (-0.20, 0.70 + s * 0.02))], 0.017, "steel", 5)
        sk.eye(m, front(s * 0.98, 0.86), 0.045, 0.014)
    for i in range(4):
        a, b = front(-0.34 + i * 0.05, 0.10 + i * 0.075), front(0.34 - i * 0.05, 0.10 + i * 0.075)
        slab(m, [a, b, b + D * 0.035, a + D * 0.035], G, 0.016)
    row(m, front(-0.98, 0.955), front(0.98, 0.955), 12, G, 0.019)
    m.tube((-W, NOSE[0], NOSE[1] + 0.01), (W, NOSE[0], NOSE[1] + 0.01), 0.02, "plain", seg=6, mat=P)
    # blade for digging in, folded under the nose
    n = Vector((0, 0.60, -0.80))
    q = [Vector((x, y, z)) + n * 0.02 for x, y, z in ((-1.0, 3.22, 0.88), (1.0, 3.22, 0.88), (1.0, 2.78, 0.56), (-1.0, 2.78, 0.56))]
    slab(m, q, n, 0.05, "plain")
    for i in range(7):
        x = -0.84 + i * 0.28
        a, b = Vector((x, 3.20, 0.865)) + n * 0.07, Vector((x, 2.84, 0.605)) + n * 0.07
        e = Vector((0.03, 0, 0))
        slab(m, [a - e, a + e, b + e, b - e], n, 0.03, "steel" if i in (1, 5) else "plain")
    # driver in the middle, his wide periscope in a notch of the plate
    m.hull([(x * k, y, ROOF + z) for k, z in ((1, 0), (0.94, 0.045)) for x, y in ((-0.30, 1.40), (0.30, 1.40), (-0.38, 1.62), (0.38, 1.62), (-0.30, 1.88), (0.30, 1.88))], "plain", P, 0.01)
    m.hull([(x, y, z) for x in (-0.20, 0.20) for y, z in ((1.92, ROOF - 0.02), (2.17, ROOF - 0.06), (2.12, ROOF + 0.05), (1.94, ROOF + 0.07))], "plain", P, 0.008)
    m._face([(0.15, 2.166, ROOF - 0.045), (-0.15, 2.166, ROOF - 0.045), (-0.15, 2.128, ROOF + 0.035), (0.15, 2.128, ROOF + 0.035)], "black")
    loop(m, (0, 1.50, ROOF + 0.045), (0, 0, 1), 0.16, 0.04, 0.01)


def stern(m, drums=True):
    """Rear plate with lids, hooks and cables, the two fuel drums, the log."""
    n = (0, -0.98, -0.18)
    for s in (-1, 1):
        hook(m, back(s * 0.72, 0.80), n, (0, 0.1, -1), 1.0)
        m.tube(back(s * 0.98, 1.12), back(s * 0.98, 1.12, 0.06), 0.04, "warn", seg=8)
    for x, z, r in ((-0.36, 0.84, 0.13), (0.36, 0.84, 0.13)):
        m.tube(back(x, z), back(x, z, 0.025), r, "plain", seg=12, mat=P)
        sk.bolts(m, back(x, z, 0.025), n, r * 0.8, 6, 0.013)
    sk.log(m, -1.12, 1.12, -3.34, 0.98, 0.115)
    if drums:
        for x in (-0.47, 0.47):
            sk.fuel_drum(m, x, -3.56, 1.36, 0.27, 0.88)
            for e in (-0.2, 0.2):      # brackets
                m.hull([(x + e + a * 0.018, y, z) for a in (-1, 1) for y, z in ((-3.16, 1.34), (-3.14, 1.02), (-3.55, 1.07), (-3.72, 1.14), (-3.30, 1.20))], "plain", P, 0)
    wire(m, [(1.0, 0.9, ROOF + 0.02), (1.02, -0.4, ROOF + 0.03), (1.02, -2.2, ROOF + 0.03), (0.98, -2.95, ROOF + 0.02), (0.90, -3.17, 1.22), (0.72, -3.16, 0.92)], 0.02, "steel", 5)


def hull(m, skirts=True, drums=True):
    m.hull([(x, y, z) for x in (-W, W) for y, z in SIDE], "plain", P, 0.02)
    fenders(m, skirts)
    nose(m)
    boxes(m)
    deck(m)
    stern(m, drums)


# ===================================================================== turret ==
H = 0.745


class Cast:
    """A cast turret: its outline from above as {degrees: radius} and how it draws in with the height."""

    def __init__(self, at, h, plan, front_, rear, slope=0.16):
        self.at, self.h, self.slope = at, h, slope
        self.plan = sorted(plan.items())
        self.front, self.rear = front_, rear

    @staticmethod
    def _line(pts, u):
        """Smooth curve through points (x, y)."""
        for i in range(len(pts) - 1):
            if u <= pts[i + 1][0]:
                (x0, y0), (x1, y1) = pts[i], pts[i + 1]
                a, b = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 2)]
                d = x1 - x0
                m0, m1 = (y1 - a[1]) / (x1 - a[0]) * d, (b[1] - y0) / (b[0] - x0) * d
                k = (u - x0) / d
                return (2 * k ** 3 - 3 * k * k + 1) * y0 + (k ** 3 - 2 * k * k + k) * m0 + (3 * k * k - 2 * k ** 3) * y1 + (k ** 3 - k * k) * m1
        return pts[-1][1]

    def point(self, t, a):
        """t = height 0..1, a = angle, 0 to the right, a quarter turn ahead. Both sides are alike."""
        deg = math.degrees(math.atan2(math.sin(a), abs(math.cos(a))))
        r = self._line(self.plan, deg)
        k = max(0.0, math.sin(a)) ** 0.8
        q = r * (self._line(self.rear, t) * (1 - k) + self._line(self.front, t) * k)
        x, y = math.cos(a) * q, math.sin(a) * q
        return Vector((x, self.at[0] + y, self.at[1] + 0.02 + self.h * t * (1 - self.slope * max(-0.3, y / 1.4))))

    def skin(self, t, deg, out=0.0):
        """Point on the turret and the direction out of it."""
        a, e = math.radians(deg), 0.02
        p = self.point(t, a)
        n = (self.point(t, a + e) - self.point(t, a - e)).cross(self.point(min(1, t + e), a) - self.point(max(0, t - e), a)).normalized()
        return p + n * out, n

    def roof(self, x, y):
        """Height of the skin above a place."""
        dx, dy = x, y - self.at[0]
        a, r = math.atan2(dy, dx), math.hypot(dx, dy)
        lo, hi = 0.0, 1.0
        for _ in range(24):
            mid = (lo + hi) / 2
            p = self.point(mid, a)
            if math.hypot(p.x, p.y - self.at[0]) > r:
                lo = mid
            else:
                hi = mid
        return self.point(lo, a).z

    def build(self, m, rows, seg=40):
        loft(m, [[self.point(t, TAU * i / seg) for i in range(seg)] for t in rows])


T72 = Cast(RING, H, {-90: 1.24, -60: 1.26, -30: 1.22, -5: 1.23, 20: 1.33, 45: 1.46, 65: 1.46, 90: 1.36},
           [(0, 0.965), (0.12, 0.99), (0.3, 0.95), (0.5, 0.845), (0.7, 0.68), (0.85, 0.51), (1, 0.30)],
           [(0, 0.97), (0.15, 1.0), (0.4, 0.975), (0.62, 0.90), (0.8, 0.765), (0.92, 0.58), (1, 0.36)])
T72B = Cast(RING, H, {-90: 1.24, -60: 1.26, -30: 1.22, -5: 1.24, 20: 1.40, 42: 1.60, 62: 1.60, 78: 1.46, 90: 1.36},
            [(0, 0.965), (0.12, 1.0), (0.34, 0.985), (0.55, 0.885), (0.74, 0.70), (0.87, 0.51), (1, 0.30)],
            [(0, 0.97), (0.15, 1.0), (0.4, 0.975), (0.62, 0.90), (0.8, 0.765), (0.92, 0.58), (1, 0.36)])


def cupola(m, cast):
    """Commander on the right: turning cupola with periscopes, searchlight and the heavy machine gun."""
    cx, cy = 0.50, RING[0] - 0.26
    z = cast.roof(cx * 0.75, cy) - 0.02
    m.cyl(cx, cy, z - 0.22, 0.45, 0.24, "plain", 0.41, 22, P)
    m.cyl(cx, cy, z + 0.02, 0.385, 0.11, "plain", 0.355, 20, P)
    m.cyl(cx, cy - 0.06, z + 0.13, 0.27, 0.035, "plain", 0.25, 16, P)
    loop(m, (cx, cy - 0.14, z + 0.165), (0, 0, 1), 0.16, 0.04, 0.01)
    for x, rz in ((-0.17, 14), (0.17, -14)):
        scope(m, cx + x, cy + 0.27, z + 0.12, rz, 0.16, 0.10, 0.085)
    scope(m, cx, cy + 0.30, z + 0.12, 0, 0.20, 0.12, 0.12)
    sk.searchlight(m, (cx - 0.03, cy + 0.47, z + 0.24), 0.095, 0.16)
    m.tube((cx - 0.03, cy + 0.44, z - 0.02), (cx - 0.03, cy + 0.44, z + 0.16), 0.02, "plain", seg=6, mat=P)
    # machine gun on its ring mount behind the hatch, pointing over the roof
    gx, gy, gz = cx + 0.02, cy - 0.12, z + 0.50
    for e in (-1, 1):
        m.hull([(gx + e * 0.10 + a * 0.015, y, zz) for a in (-1, 1) for y, zz in ((cy - 0.36, z + 0.10), (cy - 0.22, z + 0.10), (gy + 0.02, gz - 0.04), (gy + 0.12, gz - 0.04))], "plain", P, 0)
    m.tube((gx - 0.13, gy + 0.06, gz - 0.05), (gx + 0.13, gy + 0.06, gz - 0.05), 0.03, "framed", seg=8)
    m.cbox(gx, gy, gz - 0.11, 0.10, 0.60, 0.06, "framed", 0.01)
    sk.machine_gun(m, gx, gy, gz, 0.92)
    m.cbox(gx + 0.16, gy - 0.02, gz - 0.02, 0.11, 0.17, 0.15, "plain", 0.02, P)
    m.box(gx + 0.16, gy - 0.107, gz, 0.07, 0.004, 0.10, "black")


def gunner(m, cast):
    """Gunner on the left: hatch, day sight with its hood, night sight."""
    cx, cy = -0.47, RING[0] - 0.18
    z = cast.roof(cx * 0.8, cy) - 0.02
    m.cyl(cx, cy, z - 0.18, 0.40, 0.21, "plain", 0.355, 20, P)
    m.cyl(cx, cy, z + 0.03, 0.31, 0.04, "plain", 0.29, 18, P)
    m.cyl(cx, cy - 0.04, z + 0.07, 0.11, 0.025, "plain", seg=10, mat=P)
    loop(m, (cx - 0.16, cy, z + 0.07), (0, 0, 1), 0.14, 0.04, 0.01)
    scope(m, cx - 0.06, cy + 0.36, z, 0, 0.17, 0.11, 0.11)
    for x, y, w, l, h in ((-0.36, 0.80, 0.26, 0.34, 0.19), (-0.60, 0.62, 0.20, 0.26, 0.17)):
        yy = RING[0] + y
        zz = cast.roof(x, yy) - 0.06
        m.hull([(x + a * w / 2, yy + b, zz + k) for a in (-1, 1) for b, k in ((-l / 2, 0), (l / 2, 0), (l / 2, h), (-l / 2 + 0.05, h + 0.02))], "plain", P, 0.015)
        m.box(x, yy + l / 2 + 0.004, zz + h * 0.42, w * 0.74, 0.008, h * 0.48, "black")
        row(m, (x - w * 0.4, yy + l / 2 + 0.002, zz + h * 0.92), (x + w * 0.4, yy + l / 2 + 0.002, zz + h * 0.92), 3, (0, 1, 0), 0.011)
    # aerial and wind sensor
    p, _ = cast.skin(0.80, 208)
    sk.antenna(m, p.x, p.y, p.z - 0.03, 2.0)
    p, _ = cast.skin(0.97, 262)
    m.cyl(p.x, p.y, p.z - 0.03, 0.025, 0.22, "plain", seg=6, mat=P).ball(p.x, p.y, p.z + 0.21, 0.04, "plain", 8, 4, mat=P)


def bustle(m, cast, snorkel=True, places=((-22, 0.62), (-52, 0.66), (-84, 0.70), (232, 0.62))):
    """Stowage boxes around the back of the turret, and the snorkel across it."""
    for deg, l in places:
        p, n = cast.skin(0.16, deg)
        a = math.degrees(math.atan2(n.y, n.x))
        c = Vector((n.x, n.y, 0)).normalized() * 0.15
        crate(m, p.x + c.x, p.y + c.y, RING[1] + 0.10, 0.28, l, 0.40, a, 2, "plain", 0.03, 2)
    if snorkel:
        y = RING[0] - 1.66
        for r, x0, x1 in ((0.135, -0.72, 0.36), (0.115, 0.36, 0.78)):
            m.tube((x0, y, 1.78), (x1, y, 1.78), r, "plain", seg=12, mat=P)
        for x in (-0.5, 0.2):
            m.tube((x - 0.02, y, 1.78), (x + 0.02, y, 1.78), 0.142, "steel", seg=12)
            m.hull([(x + a * 0.02, yy, z) for a in (-1, 1) for yy, z in ((y + 0.45, 1.60), (y + 0.45, 1.80), (y, 1.60), (y, 1.68))], "plain", P, 0)


def turret(m, kind="a"):
    y0, z0 = RING
    cast = T72B if kind == "b" else T72
    m.part("turret", (0, y0, z0))
    m.cyl(0, y0, z0 - 0.02, 1.09, 0.06, "plain", seg=28, mat=P)
    cast.build(m, (0.0, 0.06, 0.16, 0.30, 0.45, 0.60, 0.73, 0.84, 0.93, 1.0), 44)
    cupola(m, cast)
    gunner(m, cast)
    bustle(m, cast, kind != "p")
    # handles and lifting hooks
    for t, list_ in ((0.40, (-12, 4, 176, 190)), (0.66, (246, 274, 300))):
        for a in list_:
            p, n = cast.skin(t, a)
            loop(m, p, n, 0.18, 0.05, 0.011)
    for a in (40, 140, 270):
        p, n = cast.skin(0.50, a)
        wire(m, [p, p + n * 0.08, p + n * 0.09 + Vector((0, 0, 0.08)), p + Vector((0, 0, 0.09))], 0.016, "plain", 5)
    # smoke launchers: five on the right, seven on the left in two rows
    if kind != "b":
        for deg, t in ((36, 0.30), (43, 0.46), (48, 0.28), (54, 0.44), (59, 0.27), (144, 0.30), (137, 0.46), (132, 0.28), (126, 0.45), (121, 0.27), (115, 0.43), (149, 0.48)):
            p, n = cast.skin(t, deg, 0.10)
            d = Vector((math.cos(math.radians(deg)) * 0.75, 0.75, 0.55)).normalized()
            smoke(m, p, d, 1, 0.27, 0.044)
            q, _ = cast.skin(t - 0.04, deg, -0.01)
            slab(m, [q + Vector((a * 0.05, 0, b * 0.05)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))], n, 0.08)
    else:
        for i in range(8):       # moved to the left side behind the bricks
            p, n = cast.skin(0.22 + 0.22 * (i % 2), 168 + i * 4.6, 0.12)
            smoke(m, p, Vector((n.x * 0.7, 0.45, 0.6)), 1, 0.27, 0.044)
    if kind == "p":      # raised snorkel of the diving kit behind the gunner's hatch
        x, y = -0.50, RING[0] - 0.62
        z = cast.roof(x, y) - 0.05
        m.cyl(x, y, z, 0.20, 0.10, "plain", 0.16, 14, P).cyl(x, y, z + 0.1, 0.135, 1.15, "plain", seg=14, mat=P).cyl(x, y, z + 1.25, 0.12, 1.05, "plain", seg=14, mat=P)
        m.cyl(x, y, z + 1.20, 0.155, 0.07, "steel", seg=14).cyl(x, y, z + 2.30, 0.145, 0.06, "plain", seg=14, mat=P).cyl(x, y, z + 2.36, 0.10, 0.002, "black", seg=14)
        for a in (0.6, 2.7, 4.7):
            wire(m, [(x, y, z + 1.22), (x + math.cos(a) * 0.45, y + math.sin(a) * 0.45, cast.roof(x * 0.6, y + 0.1))], 0.008, "steel", 3)


def gun(m):
    y, z = GUN
    m.part("barrel", (0, y, z))
    # canvas cover over the mantlet, in folds
    body = []
    for yy, rx, rz in ((y - 0.02, 0.43, 0.30), (y + 0.14, 0.42, 0.295), (y + 0.24, 0.33, 0.26), (y + 0.32, 0.345, 0.27), (y + 0.42, 0.25, 0.215), (y + 0.50, 0.235, 0.215), (y + 0.60, 0.16, 0.16)):
        body.append([(-math.cos(TAU * i / 18) * rx, yy, z + math.sin(TAU * i / 18) * rz * (1.06 if i % 3 else 1.0)) for i in range(18)])
    loft(m, body, "tarpb", "body")
    for yy, rx, rz in ((y + 0.08, 0.44, 0.31), (y + 0.57, 0.175, 0.17)):     # wire that ties it down
        wire(m, [(math.cos(TAU * i / 12) * rx, yy, z + math.sin(TAU * i / 12) * rz) for i in range(13)], 0.012, "steel", 4)
    a, b = y + 0.55, MUZZLE
    sk.barrel(m, a, b, z, 0.103, 0.088, steps=(0.01, 0.17, 0.33, 0.345, 0.59, 0.605, 0.80, 0.815, 0.955), evac=0.465, er=1.42, el=0.86, seg=18)
    sk.mouth(m, b + 0.06, z, 0.094, 0.062, seg=18)
    slab(m, [(-0.02, a + 0.1, z + 0.10), (0.02, a + 0.1, z + 0.10), (0.02, a + 1.4, z + 0.098), (-0.02, a + 1.4, z + 0.098)], (0, 0, 1), 0.012)
    # infrared searchlight on the right, it follows the gun
    x = 0.52
    sk.searchlight(m, (x, y + 0.40, z + 0.04), 0.195, 0.26)
    wire(m, [(0.30, y + 0.30, z - 0.12), (x, y + 0.34, z - 0.17), (x + 0.02, y + 0.34, z - 0.10)], 0.026, "plain", 6)
    wire(m, [(0.30, y + 0.28, z + 0.16), (x, y + 0.33, z + 0.23)], 0.016, "plain", 5)


# ============================================================ what goes on top ==
def brick(m, p, u, v, n, w, h, t):
    """Block of reactive armour: p is the middle of its upper edge, u across, v down, n out of the armour."""
    u, v, n = Vector(u).normalized(), Vector(v).normalized(), Vector(n).normalized()
    q = [p + u * a * w / 2 + v * b * h for a, b in ((-1, 0), (1, 0), (1, 1), (-1, 1))]
    slab(m, q, n, t)
    for a in (-0.32, 0.32):
        bolt(m, p + u * a * w + v * h * 0.5 + n * t, n, 0.016)


def bricks(m):
    """The blocks on the hull: front plate, sides, and the boxes over the tracks."""
    for i in range(8):
        for j in range(4):
            x, t = -0.91 + i * 0.26, 0.13 + j * 0.205
            if abs(x) < 0.28 and j == 0:      # the driver wants to see
                continue
            brick(m, front(x, t, 0.04 if j else 0.02), (1, 0, 0), D, G, 0.24, 0.215, 0.085)
    for s in (-1, 1):
        for i in range(11):
            for j in range(2):
                brick(m, Vector((s * 1.735, 2.30 - i * 0.29, 0.99 - j * 0.235)), (0, -s, 0), (0, 0, -1), (s, 0, 0), 0.275, 0.215, 0.075)
        for i in range(6):
            brick(m, Vector((s * 1.60, 2.10 - i * 0.30, FENDER + 0.33)), (0, 1, 0), (-s, 0, 0), (0, 0, 1), 0.28, 0.22, 0.07)


def turret_bricks(m):
    """Wedge of blocks around the front of the turret, and more on its roof."""
    cast = T72B
    for j, (t, size) in enumerate(((0.36, 0.22), (0.66, 0.22))):
        for s in (-1, 1):
            for i in range(8 - j):
                deg = 72 - i * 10.2 - j * 2
                p, n = cast.skin(t, deg if s > 0 else 180 - deg, 0.03)
                n = Vector((n.x, n.y, -0.10 if j == 0 else 0.55)).normalized()
                u = Vector((0, 0, 1)).cross(n).normalized()
                brick(m, p, u, u.cross(n), n, 0.25, size, 0.085)
    for x, y in ((-0.16, 0.62), (0.10, 0.62), (-0.02, 0.36), (0.24, 0.36), (-0.02, 0.10), (-0.02, -0.18), (-0.84, 0.30), (-0.88, 0.02), (0.36, 0.62), (0.62, 0.58)):
        z = cast.roof(x, RING[0] + y)
        n = Vector((x * 0.35, 0.16 + y * 0.12, 1)).normalized()
        u = Vector((1, 0, -n.x)).normalized()
        brick(m, Vector((x, RING[0] + y + 0.12, z)), u, u.cross(n), n, 0.24, 0.23, 0.06)


def plough(m):
    """Mine plough KMT-6: two tines of three knives before the tracks on a frame that hangs on the nose."""
    for s in (-1, 1):
        x = s * TX
        for e in (-0.36, 0.36):       # lifting arms from the nose
            m.hull([(x + e + a * 0.03, y, z) for a in (-1, 1) for y, z in ((3.18, 0.80), (3.18, 1.00), (3.62, 0.86), (4.16, 0.52), (4.16, 0.38), (3.62, 0.68))], "plain", P, 0.01)
        m.tube((x - 0.50, 3.62, 0.76), (x + 0.50, 3.62, 0.76), 0.065, "plain", seg=10, mat=P)
        m.hull([(x + a, y, z) for a in (-0.50, 0.50) for y, z in ((4.04, 0.30), (4.22, 0.36), (4.16, 0.56), (4.00, 0.52))], "plain", P, 0.015)
        for k in range(3):            # knives, worn bright at the tip
            q = x + (k - 1) * 0.32
            m.hull([(q + a * 0.028, y, z) for a in (-1, 1) for y, z in ((4.02, 0.50), (4.20, 0.50), (4.30, 0.10), (4.42, 0.03), (4.24, 0.02))], "steel", "body", 0)
            m.hull([(q + a * 0.06, y, z) for a in (-1, 1) for y, z in ((4.24, 0.10), (4.46, 0.02), (4.22, 0.02))], "steell", "body", 0)
        for k in (0, 1):              # mouldboards throw the earth outwards
            a, b = x - s * 0.52 + s * k * 0.50, x + s * 0.06 + s * k * 0.52
            m.hull([(a, 4.16, 0.04), (a, 4.10, 0.42), (b, 3.86, 0.04), (b, 3.80, 0.46), (a, 4.12, 0.04), (a, 4.06, 0.42), (b, 3.82, 0.04), (b, 3.76, 0.46)], "rust" if k else "plain", "body" if k else P, 0)
        m.hull([(x + a * 0.14, y, z) for a in (-1, 1) for y, z in ((3.46, 0.60), (3.80, 0.46), (3.84, 0.56), (3.48, 0.72))], "framed")
        m.tube((x, 3.30, 1.00), (x, 3.98, 0.62), 0.045, "steell", seg=8)      # spring and chain that lift it
        m.tube((x, 3.30, 1.00), (x, 3.66, 0.80), 0.07, "plain", seg=10, mat=P)
        wire(m, [(x - s * 0.30, 3.36, 0.96), (x - s * 0.34, 3.9, 0.74), (x - s * 0.30, 4.10, 0.54)], 0.014, "steel", 4)
    m.tube((-TX, 3.40, 0.82), (TX, 3.40, 0.82), 0.05, "plain", seg=8, mat=P)


# ===================================================================== models ==
def build(m, kind="a"):
    running_gear(m)
    hull(m, True, kind != "p")
    if kind == "b":
        bricks(m)
    if kind == "p":
        plough(m)
    turret(m, kind)
    if kind == "b":
        turret_bricks(m)
    gun(m)
    return m


def track_steel():
    """One link of the track of the T-72."""
    return sk.link("track_steel", 0.58, 0.137, 0.088, 0.026, True)


def tank_body():
    """Hull, turret and gun without any running gear. The game puts them over the open chassis of chassis.py."""
    m = Model("tank_body")
    hull(m)
    for s in (-1, 1):     # housing of the final drive, it ends at the hub of the sprocket
        m.tube((s * W, SPROCKET[0], SPROCKET[1]), (s * 1.16, SPROCKET[0], SPROCKET[1]), 0.27, "plain", 0.2, seg=20, mat=P)
    turret(m)
    gun(m)
    return m


for _n, _k in (("tank", "a"), ("tank_b", "b"), ("tank_p", "p")):
    sk.family(_n, build, _k)
REG["track_steel"] = track_steel
REG["tank_body"] = tank_body
