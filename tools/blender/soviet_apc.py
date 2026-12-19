"""The armoured carrier: a BTR-70 after photographs. apc_k: command car with mast, whips, generator and an awning.

Boat hull on eight large wheels, a long bow with the wave board, a small turret like a cut cone with the 14.5 mm machine
gun, exhausts with their grilles along the back. The physics in scripts/play/rover.gd uses the same numbers.
"""
import math

from mathutils import Vector

import soviet_kit as sk
from soviet_kit import TAU, crate, facing, headlight, loft, loop, row, scope, slab, wire
from vehicles import P

TX, R, TW = 1.19, 0.56, 0.34
AXLES = (-2.20, -0.85, 0.675, 2.025)     # wheel 0 is the rear one
RING = (0.62, 1.96)
GUN = (1.06, 2.13)
TIP = 3.77                   # tip of the bow


def hull(m, command=False):
    # lower hull between the wheels, then the boat body that leans out to the belt and in to the roof
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.52, 2.72, 0.50), (0.52, -3.30, 0.50), (0.80, 3.10, 0.80), (0.80, -3.62, 0.86), (0.84, 3.30, 1.14), (0.84, -3.66, 1.14))], "plain", P, 0.02)
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in (
        (0.86, TIP, 1.10), (1.36, 2.80, 1.14), (1.40, 1.80, 1.16), (0.84, TIP + 0.01, 1.14), (1.38, 2.75, 1.30), (1.40, 1.80, 1.32), (1.20, 2.0, 1.58), (1.22, 1.80, 1.58))], "plain", P, 0.015)
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in (
        (1.40, 2.05, 1.16), (1.40, -3.30, 1.16), (0.96, -3.70, 1.16), (1.40, 2.05, 1.31), (1.40, -3.40, 1.32), (1.02, -3.76, 1.30),
        (1.20, 2.0, 1.58), (0.98, 1.66, 1.96), (0.98, -2.60, 1.96), (0.94, -3.42, 1.80))], "plain", P, 0.015)
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.80, 3.06, 0.78), (0.80, TIP - 0.06, 1.08), (0.82, 2.6, 1.14), (0.62, 2.7, 0.54))], "plain", P, 0.015)
    for s in (-1, 1):
        # mudguards: a flat edge over each pair of wheels, arches between
        for y0, y1 in ((2.82, -0.02), (-0.10, -3.06)):
            slab(m, [(s * 1.39, y0, 1.14), (s * 1.39, y1, 1.14), (s * 1.39, y1, 1.24), (s * 1.39, y0, 1.24)], (s, 0, 0), 0.05)
            for e, d in ((y0, 1), (y1, -1)):
                if abs(e) < 1:
                    continue
                slab(m, [(s * 0.86, e - d * 0.02, 1.16), (s * 1.42, e - d * 0.02, 1.16), (s * 1.42, e + d * 0.10, 1.02), (s * 0.86, e + d * 0.10, 1.02)], (0, d, 0.5), 0.015)
        for y in AXLES:     # arms of the suspension and shock absorbers
            m.tube((s * 0.50, y, 0.60), (s * 1.06, y, R), 0.075, "framed", seg=6, caps=False)
            m.tube((s * 0.78, y + 0.16, 0.62), (s * 0.86, y + 0.10, 1.12), 0.045, "framed", seg=6, caps=False)
        # low door between the second and the third axle, steps, handles
        n = Vector((s * 0.84, 0, 0.54))
        q = [(s * 1.385, 0.20, 1.33), (s * 1.385, -0.36, 1.33), (s * 1.13, -0.36, 1.73), (s * 1.13, 0.20, 1.73)]
        slab(m, q, n, 0.03)
        for y in (0.13, -0.29):
            p = Vector((s * 1.36, y, 1.40))
            m.tube(p + Vector((0, 0.05, 0)), p - Vector((0, 0.05, 0)), 0.026, "steel", seg=6)
        for y in (1.05, -0.62, -1.22):       # firing ports and vision blocks
            p = Vector((s * 1.215, y, 1.59))
            m.tube(p, p + n * 0.035, 0.085, "plain", 0.075, 10, P).tube(p + n * 0.035, p + n * 0.05, 0.028, "steel", seg=6)
        for y in (0.80, -0.95):
            loop(m, (s * 1.03, y, 1.87), n, 0.24, 0.05, 0.011)
        row(m, (s * 1.425, 2.6, 1.19), (s * 1.425, 0.1, 1.19), 8, (s, 0, 0), 0.016)
        row(m, (s * 1.425, -0.2, 1.19), (s * 1.425, -2.95, 1.19), 8, (s, 0, 0), 0.016)
        # exhaust: a long box with fins under its cover on each flank of the engine room
        for k in range(2):
            y0 = -1.66 - k * 0.80
            q = [(s * 1.39, y0, 1.31), (s * 1.39, y0 - 0.74, 1.31), (s * 1.17, y0 - 0.74, 1.66), (s * 1.17, y0, 1.66)]
            slab(m, q, n, 0.10)
            for i in range(6):
                y = y0 - 0.09 - i * 0.112
                a, b = Vector((s * 1.385, y, 1.335)) + n * 0.10, Vector((s * 1.185, y, 1.645)) + n * 0.10
                slab(m, [a + Vector((0, 0.022, 0)), a - Vector((0, 0.022, 0)), b - Vector((0, 0.022, 0)), b + Vector((0, 0.022, 0))], n, 0.018, "5b463a")
        m.tube((s * 1.33, -3.18, 1.52), (s * 1.30, -3.52, 1.50), 0.06, "5b463a", seg=8)
        # lamps on the bow under their guards
        headlight(m, (s * 1.02, 3.22, 1.48), 0.105, 0.05, "plain", "cream" if s > 0 else "black")
        m.tube((s * 1.02, 3.18, 1.24), (s * 1.02, 3.18, 1.40), 0.03, "plain", seg=6, mat=P)
        m.tube((s * 1.27, 2.86, 1.32), (s * 1.27, 2.86, 1.43), 0.026, "plain", seg=6, mat=P).ball(s * 1.27, 2.86, 1.45, 0.034, "5f9a6b", 6, 4)
        sk.hook(m, (s * 0.60, 3.40, 0.90), (0, 0.75, -0.66), (0, -0.6, -0.75), 1.1)
        sk.hook(m, (s * 0.60, -3.67, 1.00), (0, -1, 0), (0, 0, -1), 1.1)
        # windscreens with their armoured flaps propped open
        x = s * 0.44
        slab(m, [(x - 0.33, 1.965, 1.63), (x + 0.33, 1.965, 1.63), (x + 0.33, 1.72, 1.89), (x - 0.33, 1.72, 1.89)], (0, 0.73, 0.68), 0.03)
        m._face([(x + 0.25, 1.945, 1.705), (x - 0.25, 1.945, 1.705), (x - 0.25, 1.79, 1.87), (x + 0.25, 1.79, 1.87)], "black")
        slab(m, [(x - 0.31, 1.70, 1.955), (x + 0.31, 1.70, 1.955), (x + 0.31, 2.02, 2.02), (x - 0.31, 2.02, 2.02)], (0, -0.2, 1), 0.02, "plain", P, True)
        for e in (-0.27, 0.27):
            m.tube((x + e, 1.80, 1.86), (x + e, 1.95, 2.0), 0.011, "steel", seg=4, caps=False)
        for a, rz in ((-0.18, 12), (0.18, -12)):
            scope(m, x + a, 1.48, 1.955, rz, 0.17, 0.10, 0.10)
        m.cyl(x, 1.20 - 0.02, 1.955, 0.27, 0.05, "plain", 0.25, 16, P).cyl(x, 1.18, 2.0, 0.05, 0.02, "steel", seg=6)
        # mirrors, lamps at the back
        wire(m, [(s * 1.12, 1.94, 1.66), (s * 1.34, 2.06, 1.84)], 0.013, "steel", 4)
        m.cbox(s * 1.37, 2.07, 1.76, 0.13, 0.03, 0.20, "black", 0.01)
        m.tube((s * 1.16, -3.60, 1.28), (s * 1.16, -3.66, 1.28), 0.05, "warn", seg=8)
        # roof hatches for the squad, engine covers
        m.cbox(s * 0.50, -0.62, 1.955, 0.62, 0.66, 0.045, "plain", 0.015, P)
        m.tube((s * 0.78, -0.88, 2.0), (s * 0.78, -0.36, 2.0), 0.022, "steel", seg=5)
        loop(m, (s * 0.34, -0.62, 2.0), (0, 0, 1), 0.16, 0.045, 0.011)
    # bow: wave board folded on the glacis, winch lid, tow rope
    def bow(x, t, h=0.0):
        return Vector((x, 2.02 + (TIP - 2.02) * t, 1.565 + (1.15 - 1.565) * t)) + Vector((0, 0.23, 0.97)) * h
    g = (0, 0.23, 0.97)
    slab(m, [bow(-0.82, 0.60), bow(0.82, 0.60), bow(0.78, 0.97), bow(-0.78, 0.97)], g, 0.035)
    for x in (-0.5, 0, 0.5):
        slab(m, [bow(x - 0.03, 0.62, 0.035), bow(x + 0.03, 0.62, 0.035), bow(x + 0.03, 0.95, 0.035), bow(x - 0.03, 0.95, 0.035)], g, 0.02)
    for x in (-0.66, 0.66):
        m.tube(bow(x - 0.07, 0.975, 0.01), bow(x + 0.07, 0.975, 0.01), 0.03, "plain", seg=6, mat=P)
    slab(m, [bow(-0.36, 0.18), bow(0.36, 0.18), bow(0.36, 0.50), bow(-0.36, 0.50)], g, 0.03)
    row(m, bow(-0.32, 0.21, 0.03), bow(0.32, 0.21, 0.03), 4, g, 0.016)
    row(m, bow(-0.32, 0.47, 0.03), bow(0.32, 0.47, 0.03), 4, g, 0.016)
    wire(m, [bow(x, t, 0.02) for x, t in ((-0.80, 0.56), (-0.60, 0.30), (-0.50, 0.12), (0.50, 0.12), (0.60, 0.30), (0.80, 0.56))], 0.016, "steel", 5)
    # engine deck: two lids with louvres, air inlets, stern with its water jet flap
    for x in (-0.46, 0.46):
        sk.louvre(m, x, -2.20, 1.955, 0.74, 0.56, 4)
        m.cbox(x, -1.56, 1.955, 0.78, 0.46, 0.04, "plain", 0.012, P)
        row(m, (x - 0.33, -1.38, 1.995), (x + 0.33, -1.38, 1.995), 4, (0, 0, 1), 0.016)
        m.cbox(x, -3.0, 1.86, 0.62, 0.36, 0.08, "plain", 0.012, P)
    m.tube((0, -3.64, 0.92), (0, -3.72, 0.92), 0.28, "plain", seg=14, mat=P).tube((0, -3.72, 0.92), (0, -3.74, 0.92), 0.06, "steel", seg=8)
    m.tube((-0.62, -3.62, 1.66), (0.62, -3.62, 1.66), 0.11, "tarp", seg=10)
    for x in (-0.4, 0.4):
        m.tube((x - 0.02, -3.62, 1.66), (x + 0.02, -3.62, 1.66), 0.118, "framed", seg=10)
    if not command:
        sk.antenna(m, -0.90, 1.16, 1.95, 2.0)
        return
    # command car: telescopic mast, whips on their insulators, generator, rolled awning with poles, map boxes
    m.cyl(0.78, -1.06, 1.95, 0.085, 0.95, "plain", seg=10, mat=P).cyl(0.78, -1.06, 2.90, 0.06, 0.85, "plain", seg=10, mat=P).cyl(0.78, -1.06, 3.75, 0.04, 0.75, "steell", seg=8)
    for z in (2.88, 3.72):
        m.cyl(0.78, -1.06, z, 0.10, 0.05, "framed", seg=10)
    for a in range(6):
        t = TAU * a / 6
        m.tube((0.78, -1.06, 4.46), (0.78 + math.cos(t) * 0.55, -1.06 + math.sin(t) * 0.55, 4.62), 0.010, "black", seg=4, caps=False)
    for x, y in ((-0.88, 1.16), (-0.90, -2.70), (0.90, -2.75)):
        sk.antenna(m, x, y, 1.95 if y > 0 else 1.90, 2.7, 0.05)
    # rail antenna round the roof
    for s in (-1, 1):
        wire(m, [(s * 0.80, -2.9, 2.24), (s * 0.94, -2.4, 2.24), (s * 0.94, -0.30, 2.24)], 0.018, "framed", 5)
        for y in (-0.4, -1.4, -2.4):
            m.tube((s * 0.93, y, 1.93), (s * 0.94, y, 2.24), 0.016, "black", seg=5, caps=False)
    wire(m, [(-0.80, -2.9, 2.24), (0.80, -2.9, 2.24)], 0.018, "framed", 5)
    m.cbox(0.0, -2.62, 2.0, 0.92, 0.46, 0.38, "plain", 0.03, P)
    m.box(0.0, -2.855, 2.08, 0.60, 0.02, 0.22, "grilled").box(-0.30, -2.38, 2.10, 0.22, 0.02, 0.16, "framed")
    m.tube((0.40, -2.62, 2.38), (0.40, -2.62, 2.50), 0.035, "5b463a", seg=8)
    m.tube((-0.72, -0.25, 2.12), (-0.72, -2.25, 2.12), 0.12, "tarpb", seg=10)
    for y in (-0.6, -1.25, -1.9):
        m.tube((-0.72, y - 0.02, 2.12), (-0.72, y + 0.02, 2.12), 0.128, "framed", seg=10)
    for k in range(3):
        m.tube((-0.50 + k * 0.05, -0.3, 2.06), (-0.50 + k * 0.05, -2.2, 2.06), 0.018, "steell", seg=5)
    crate(m, 0.34, -1.15, 2.0, 0.46, 0.70, 0.26, 0, 2, "plain", 0.02, 1)


H = 0.36


def wall(t, a):
    """Point on the turret, t of the way up, a = angle, 0 to the right, a quarter turn ahead."""
    r = 0.60 - 0.20 * min(1, t / 0.9) - (0.10 if t >= 1 else 0)
    return Vector((math.cos(a) * r, RING[0] + math.sin(a) * r, RING[1] + 0.04 + H * t))


def turret(m, command=False):
    m.part("turret", (0, *RING))
    m.cyl(0, RING[0], RING[1] - 0.02, 0.66, 0.06, "plain", seg=24, mat=P)
    loft(m, [[wall(t, TAU * i / 24) for i in range(24)] for t in (0, 0.45, 0.9, 1.0)])
    top = RING[1] + 0.04 + H
    for a in range(8):
        t = TAU * (a + 0.5) / 8
        sk.bolt(m, wall(0.10, t), (math.cos(t), math.sin(t), 0.5), 0.02)
    m.hull([(x, RING[0] + y, z) for x in (-0.19, 0.19) for y, z in ((0.30, top - 0.32), (0.60, top - 0.32), (0.56, top - 0.10), (0.34, top - 0.02))], "plain", P, 0.015)
    sk.searchlight(m, (0.36, RING[0] + 0.30, top + 0.08), 0.085, 0.15)
    m.tube((0.34, RING[0] + 0.26, top - 0.14), (0.35, RING[0] + 0.28, top + 0.02), 0.02, "plain", seg=6, mat=P)
    m.hull([(-0.24 + a * 0.08, RING[0] + y, z) for a in (-1, 1) for y, z in ((0.14, top - 0.04), (0.36, top - 0.12), (0.33, top + 0.06), (0.16, top + 0.07))], "plain", P, 0.01)
    m.box(-0.24, RING[0] + 0.352, top - 0.03, 0.11, 0.01, 0.06, "black")
    m.cyl(0.04, RING[0] - 0.10, top - 0.01, 0.14, 0.05, "plain", 0.12, 12, P)
    for a in (200, 340):
        t = math.radians(a)
        loop(m, wall(0.6, t), (math.cos(t), math.sin(t), 0.5), 0.15, 0.05, 0.010)


def gun(m):
    y, z = GUN
    m.part("barrel", (0, y, z))
    m.cbox(0, y - 0.02, z - 0.11, 0.30, 0.22, 0.22, "plain", 0.025, P)
    m.tube((-0.04, y + 0.06, z + 0.02), (-0.04, y + 0.58, z + 0.02), 0.058, "framed", 0.050, 10)
    for k in range(4):      # cooling jacket
        m.tube((-0.04, y + 0.14 + k * 0.11, z + 0.02), (-0.04, y + 0.18 + k * 0.11, z + 0.02), 0.064, "black", seg=10)
    m.tube((-0.04, y + 0.58, z + 0.02), (-0.04, y + 1.34, z + 0.02), 0.030, "black", 0.025, 8).tube((-0.04, y + 1.32, z + 0.02), (-0.04, y + 1.46, z + 0.02), 0.034, "black", 0.046, 8)
    m.tube((0.09, y + 0.06, z), (0.09, y + 0.50, z), 0.020, "black", seg=7)


def build(m, command=False):
    for s in (-1, 1):
        for i, y in enumerate(AXLES):
            sk.own(m, i, s * TX, y, R)
            sk.tyre(m, s * TX, y, R, R, TW, lugs=13, seg=16, flat=True)
            m.part("body")
    hull(m, command)
    turret(m, command)
    gun(m)
    return m


sk.family("apc", build)
sk.family("apc_k", build, True)
