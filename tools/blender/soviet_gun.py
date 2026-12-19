"""The towed howitzer: a 122 mm D-30 after photographs.

howitzer: the legs lie together behind the gun. The game turns the body half round for the road, then they lie under the
barrel, as they do when the real one is towed by its muzzle. howitzer_fire: the legs stand 120 degrees apart on their
spades, the wheels hang in the air.
"""
import math

from mathutils import Vector

import soviet_kit as sk
from kit import Model
from soviet_kit import facing, lathe, row, slab, wire
from vehicles import P, REG

WX, R = 0.98, 0.50
GUN = (0.0, 1.22)         # trunnions
RISE = 0.107              # slope of the barrel
LEG = 3.35


def leg(m, deg, z0=0.46, l=LEG, flat=False):
    """One trail: a box that gets thinner, with its spade, sleeve and handles. deg: 0 to the right, 90 ahead."""
    t = math.radians(deg)
    u, v = Vector((math.cos(t), math.sin(t), 0)), Vector((-math.sin(t), math.cos(t), 0))
    o = Vector((0, 0, z0))

    def at(d, s, z):
        return o + u * d + v * s + Vector((0, 0, z))
    end = 0.16 - z0
    m.hull([at(0.22, a * 0.13, z) for a in (-1, 1) for z in (-0.12, 0.13)] + [at(l, a * 0.075, z) for a in (-1, 1) for z in (end - 0.07, end + 0.08)], "plain", P, 0.02)
    for d in (1.6,):        # straps of the box section
        k = d / l
        for a in (-1, 1):
            w = 0.13 + (0.075 - 0.13) * k + 0.003
            c = end * k
            slab(m, [at(d - 0.03, a * w, c - 0.11), at(d + 0.03, a * w, c - 0.11), at(d + 0.03, a * w, c + 0.11), at(d - 0.03, a * w, c + 0.11)], v * a, 0.014)
    # spade with its pile sleeve
    m.hull([at(l - 0.05, a * 0.26, -z0 + b) for a in (-1, 1) for b in (0.02, 0.10)] + [at(l + 0.22, a * 0.20, -z0 + b) for a in (-1, 1) for b in (0.02, 0.08)], "plain", P, 0)
    m.hull([at(l + 0.20, a * 0.17, -z0 + b) for a in (-1, 1) for b in (0.0, 0.34)] + [at(l + 0.24, a * 0.17, -z0 + b) for a in (-1, 1) for b in (0.0, 0.34)], "plain", P, 0)
    p = at(l + 0.07, 0, -z0)
    m.tube(p, p + Vector((0, 0, 0.40)), 0.055, "framed", seg=8, caps=False).tube(p + Vector((0, 0, 0.40)), p + Vector((0, 0, 0.46)), 0.075, "steel", seg=8)
    wire(m, [at(l * 0.80, 0.10, end * 0.8 + 0.06), at(l * 0.80, 0.16, end * 0.8 + 0.16), at(l * 0.92, 0.16, end * 0.92 + 0.15), at(l * 0.92, 0.08, end * 0.92 + 0.05)], 0.013, "steel", 4)


def carriage(m, fire=False):
    lift = 0.30 if fire else 0.0
    for s in (-1, 1):
        if not fire:
            sk.own(m, 0, s * WX, 0, R)
        sk.tyre(m, s * WX, 0, R + lift, R, 0.26, lugs=12, seg=14, deep=0.16, nuts=6)
        m.part("body")
        # cranked wheel arms with the springs
        m.hull([(s * x, y, z + lift * (x > 0.7)) for x, y, z in ((0.30, -0.10, 0.60), (0.30, 0.10, 0.60), (0.30, -0.10, 0.80), (0.30, 0.10, 0.80), (0.82, -0.07, 0.44), (0.82, 0.07, 0.44), (0.82, -0.07, 0.56), (0.82, 0.07, 0.56))], "plain", P, 0.015)
        m.tube((s * 0.80, 0, R + lift), (s * 0.94, 0, R + lift), 0.07, "framed", seg=8)
        m.tube((s * 0.40, -0.16, 0.92), (s * 0.70, -0.12, 0.58 + lift), 0.045, "framed", seg=8)
    # jack under the middle: plate, column, crank
    foot = 0.0 if fire else 0.20
    lathe_up(m, [(foot, 0.34), (foot + 0.05, 0.34), (foot + 0.09, 0.20), (foot + 0.12, 0.10), (0.36, 0.10)])
    lathe_up(m, [(0.34, 0.24), (0.62, 0.24), (0.64, 0.34), (0.72, 0.34), (0.76, 0.28), (0.80, 0.28)])
    row(m, (-0.20, 0.20, 0.725), (0.20, 0.20, 0.725), 4, (0, 0, 1), 0.02)
    if fire:
        for a in (30, 150, 270):
            leg(m, a)
    else:
        for a in (252, 270, 288):
            leg(m, a)
        wire(m, [(-0.95, -2.95, 0.36), (0.95, -2.95, 0.36)], 0.02, "steel", 5)
    # upper carriage: two cheeks that hold the trunnions
    for s in (-1, 1):
        m.hull([(s * x, y, z) for x in (0.20, 0.25) for y, z in ((0.26, 0.76), (-0.34, 0.76), (-0.36, 0.95), (-0.12, 1.34), (0.10, 1.34), (0.28, 1.0))], "plain", P, 0.01)
        m.tube((s * 0.19, 0, GUN[1]), (s * 0.29, 0, GUN[1]), 0.085, "plain", seg=12, mat=P).tube((s * 0.29, 0, GUN[1]), (s * 0.30, 0, GUN[1]), 0.05, "steel", seg=8)
        # shield of two plates with their edges folded, gap for the barrel
        q = [(s * 0.24, 0.40, 0.80), (s * 0.98, 0.34, 0.86), (s * 0.94, 0.24, 1.46), (s * 0.62, 0.17, 1.70), (s * 0.24, 0.17, 1.70)]
        for d in (-1, 1):
            facing(m, [Vector(p) + Vector((0, 0.012 * d, 0)) for p in q], "plain", (s * 0.5, -d * 9, 1.2), P)
        wire(m, q + q[:1], 0.013, "plain", 3)
        for a, b in (((s * 0.50, 0.385, 0.84), (s * 0.48, 0.20, 1.66)), ((s * 0.75, 0.365, 0.86), (s * 0.72, 0.21, 1.58))):
            m.tube(a, b, 0.016, "plain", seg=4, mat=P, caps=False)
        row(m, (s * 0.30, 0.365, 0.95), (s * 0.90, 0.345, 0.95), 5, (0, 1, 0), 0.016)
        m.tube((s * 0.22, 0.12, 1.0), (s * 0.60, 0.28, 1.1), 0.022, "framed", seg=5, caps=False)
    # hand wheels and the sight on the left
    for y, z, r in ((-0.34, 1.02, 0.14), (-0.10, 0.92, 0.12)):
        p = [(-0.44, y + math.cos(a) * r, z + math.sin(a) * r) for a in (math.tau * k / 10 for k in range(11))]
        wire(m, p, 0.014, "steel", 3)
        for k in range(3):
            a = math.tau * k / 3
            m.tube((-0.42, y, z), (-0.44, y + math.cos(a) * r, z + math.sin(a) * r), 0.010, "steel", seg=4, caps=False)
        m.tube((-0.25, y, z), (-0.43, y, z), 0.022, "steel", seg=6)
    m.cbox(-0.36, -0.22, 1.30, 0.10, 0.16, 0.22, "framed", 0.015)
    m.tube((-0.36, -0.22, 1.52), (-0.36, -0.22, 1.66), 0.035, "black", seg=8).box(-0.36, -0.135, 1.58, 0.05, 0.03, 0.05, "cream")


def lathe_up(m, prof):
    """Turned part that stands upright in the middle: prof = [(z, radius)]."""
    for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
        if abs(z1 - z0) > 1e-4:
            m.tube((0, 0, z0), (0, 0, z1), r0, "plain", r1, 12, P, caps=False)
    for (z, r), d in ((prof[0], -1), (prof[-1], 1)):
        m.tube((0, 0, z), (0, 0, z + 0.002 * d), r, "plain", seg=12, mat=P)


def gun(m):
    y0, z0 = GUN
    m.part("barrel", (0, y0, z0))

    def at(y, z=0.0, x=0.0):
        return Vector((x, y0 + y, z0 + y * RISE + z))

    def tube(a, b, r, z=0.0, r2=None, c="plain", x=0.0, seg=11, caps=True):
        m.tube(at(a, z, x), at(b, z, x), r, c, r2, seg, P if c == "plain" else "body", caps)
    # cradle under the recoil housing, breech with its wedge and handle
    m.hull([at(y, z, x) for x in (-0.15, 0.15) for y in (-0.75, 1.0) for z in (-0.18, 0.02)], "plain", P, 0.02)
    m.hull([at(y, z, x) for x in (-0.19, 0.19) for y in (-1.10, -0.66) for z in (-0.19, 0.20)], "plain", P, 0.03)
    m.hull([at(y, z, x) for x in (-0.225, 0.225) for y in (-0.98, -0.80) for z in (-0.10, 0.11)], "steel", "body", 0.01)
    m.tube(at(-1.10), at(-1.104), 0.095, "black", seg=12)
    wire(m, [at(-0.88, 0.05, 0.22), at(-0.98, 0.16, 0.30), at(-1.16, 0.18, 0.31)], 0.016, "steel", 5)
    # barrel: thick behind, the collar of the towing eye before the brake
    tube(-0.66, 0.90, 0.145, r2=0.135)
    tube(0.90, 0.98, 0.16)
    tube(0.98, 3.10, 0.108, r2=0.092, caps=False)
    # recoil housing on top: long box with a round back, two cylinders in it
    m.hull([at(y, z, x) for y in (-0.50, 1.42) for x, z in ((-0.15, 0.15), (0.15, 0.15), (-0.15, 0.30), (0.15, 0.30), (-0.09, 0.37), (0.09, 0.37))], "plain", P, 0.02)
    for x in (-0.07, 0.07):
        tube(1.40, 1.86, 0.062, 0.25, x=x, seg=10)
        tube(1.86, 1.91, 0.072, 0.25, x=x, seg=10)
    for y in (-0.30, 0.35, 1.0):      # bands round both
        m.hull([at(y + d, z, x) for d in (-0.035, 0.035) for x, z in ((-0.175, -0.10), (0.175, -0.10), (-0.175, 0.31), (0.175, 0.31), (-0.10, 0.39), (0.10, 0.39))], "plain", P, 0)
    tube(1.78, 1.88, 0.125)
    m.hull([at(y, z, x) for x in (-0.05, 0.05) for y in (1.76, 1.90) for z in (0.08, 0.22)], "plain", P, 0)
    # muzzle brake: a row of rings on a thin tube
    b = 3.10
    tube(b - 0.10, b, 0.10, r2=0.135)
    tube(b, b + 0.72, 0.082, c="black", seg=10, caps=False)
    for i in range(7):
        tube(b + i * 0.102, b + i * 0.102 + 0.058, 0.142 - 0.002 * i)
    for k in range(4):
        a = math.tau * (k + 0.5) / 4
        dx, dz = math.cos(a) * 0.105, math.sin(a) * 0.105
        m.tube(at(b, dz, dx), at(b + 0.68, dz, dx), 0.022, "plain", seg=4, mat=P, caps=False)
    tube(b + 0.70, b + 0.74, 0.12)
    m.tube(at(b + 0.74), at(b + 0.743), 0.064, "black", seg=12)
    # towing eye under the muzzle
    m.hull([at(b - 0.22 + y, z, x) for x in (-0.05, 0.05) for y in (0, 0.16) for z in (-0.22, -0.08)], "steel", "body", 0.01)
    m.tube(at(b - 0.14, -0.24, -0.045), at(b - 0.14, -0.24, 0.045), 0.075, "steel", seg=10)


def build(m, fire=False):
    carriage(m, fire)
    gun(m)
    return m


sk.family("howitzer", build)
REG["howitzer_fire"] = lambda: build(Model("howitzer_fire"), True)
