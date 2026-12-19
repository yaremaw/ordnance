"""Wheeled soviet vehicles: the Ural-4320 in its versions, the cabs of the long-haul lorries for fleet.py, the UAZ-469.

truck: flatbed with wooden drop sides. supply_truck: the same loaded with crates. truck_k: with a canvas tilt.
Front axle at y 2.35, bogie at -1.175 and -2.575, the physics in scripts/play/rover.gd uses the same numbers.
"""
import math

from mathutils import Vector

import soviet_kit as sk
from kit import Model
from kit_core import C
from soviet_kit import facing, loft, row, sheet, slab, wire
from vehicles import REG

C.setdefault("boardg", ("5d6746", "wood"))      # planks under old green paint
C.setdefault("boardo", ("6b6d48", "wood"))
R, TX = 0.61, 0.99
FRONT, REAR = 2.35, (-2.575, -1.175)
FLOOR = 1.36
B0, B1 = -3.72, 0.18            # ends of the bed
G = "olive"


def glass(m, a, b, c, d, out):
    """Window pane from the lower left corner, turned so that it looks along `out`, with a dark rubber frame."""
    a, b, c, d = map(Vector, (a, b, c, d))
    if (b - a).cross(d - a).dot(Vector(out)) < 0:
        a, b, c, d = b, a, d, c
    m.quad(a, b, c, d, "blue", "glass", panes=17)
    return m


def round_lamp(m, x, y, z, r=0.085, rim="steell"):
    """Head lamp with a bright rim, sunk into a front that looks ahead."""
    m.tube((x, y - 0.04, z), (x, y + 0.02, z), r * 1.15, rim, seg=12).tube((x, y + 0.02, z), (x, y + 0.035, z), r * 0.95, "cream", r * 0.7, 12)


def mirror(m, s, x, y, z, h=0.34):
    wire(m, [(s * x, y, z - 0.10), (s * (x + 0.24), y + 0.10, z - 0.08), (s * (x + 0.24), y + 0.10, z + h), (s * (x - 0.02), y, z + h)], 0.011, "black", 4)
    m.cbox(s * (x + 0.24), y + 0.12, z, 0.16, 0.035, h * 0.86, "black", 0.01)


# ======================================================================== Ural ==
def chassis(m):
    for s in (-1, 1):
        m.box(s * 0.42, -0.25, 0.86, 0.09, 6.9, 0.22, "framed", bottom=True)
        for i, y in enumerate(REAR + (FRONT,)):
            sk.own(m, i, s * TX, y, R)
            sk.tyre(m, s * TX, y, R, R, 0.36, "5f6146", lugs=10, seg=13, deep=0.24, nuts=5)
            m.part("body")
            m.tube((s * 0.2, y, R), (s * 0.84, y, R), 0.085, "framed", 0.07, 6, caps=False)
        for y0, y1 in ((FRONT - 0.62, FRONT + 0.62), (REAR[0] - 0.1, REAR[1] + 0.1)):      # leaf springs
            c = (y0 + y1) / 2
            m.hull([(s * 0.60 + a * 0.04, y, z) for a in (-1, 1) for y, z in ((y0, 0.86), (c, 0.70), (y1, 0.86), (c, 0.82))], "black", bev=0)
        m.box(s * 0.98, B0 + 0.10, 0.62, 0.44, 0.02, 0.50, "rubber", bottom=True)
        m.cbox(s * 0.86, B0 - 0.02, 1.02, 0.30, 0.05, 0.11, "warn", 0.01)
    for y in (FRONT,) + REAR:
        m.ball(0.0, y, R, 0.19, "framed", 8, 5)
    m.tube((0, -2.4, 0.66), (0, 1.9, 0.80), 0.045, "framed", seg=6, caps=False)
    # fuel tank, battery box, air bottles, spare wheel between cab and bed
    m.tube((1.0, -0.28, 0.86), (1.0, 0.84, 0.86), 0.30, "black", seg=12)
    for y in (-0.05, 0.60):
        m.tube((1.0, y - 0.025, 0.86), (1.0, y + 0.025, 0.86), 0.308, "steel", seg=12, caps=False)
    m.cbox(-0.98, 0.16, 0.66, 0.44, 0.72, 0.42, "framed", 0.03)
    m.tube((-1.0, 0.60, 0.72), (-1.0, 0.98, 0.72), 0.12, "black", seg=8)
    m.box(0, B0 - 0.04, 0.78, 2.2, 0.08, 0.12, "framed", bottom=True).cbox(0, B0 - 0.10, 0.82, 0.20, 0.16, 0.16, "steel", 0.02)
    # flat wide bumper with the tow hooks
    m.cbox(0, 3.50, 0.80, 2.36, 0.10, 0.27, "black", 0.02)
    for x in (-0.58, 0.58):
        sk.hook(m, (x, 3.56, 0.95), (0, 1, 0), (0, 0, -1), 0.9)
    m.box(0, 3.56, 0.86, 0.50, 0.012, 0.12, "cream")


def cab(m, c=G):
    """Cab of the Ural behind its long bonnet, open flat wings."""
    x1 = 1.02
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((x1, 0.42, 1.06), (x1, 1.80, 1.06), (x1, 0.42, 1.86), (x1, 1.84, 1.86))], c, bev=0.03)
    # posts and roof; between them the panes
    top = 2.62
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.98, 0.42, top - 0.05), (0.98, 1.66, top - 0.05), (0.84, 0.50, top + 0.10), (0.84, 1.50, top + 0.10))], c, bev=0.04)
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((x1, 0.42, 1.84), (x1, 0.50, 1.84), (0.98, 0.42, top), (0.98, 0.50, top))], c, bev=0)
    for s in (-1, 1):
        for (ya, yb) in ((1.83, 1.66), (1.00, 0.98)):
            m.hull([(s * (x1 - a), ya + b, 1.84) for a in (0, 0.05) for b in (-0.06, 0.0)] + [(s * (0.97 - a), yb + b, top - 0.04) for a in (0, 0.05) for b in (-0.06, 0.0)], c, bev=0)
        glass(m, (s * 1.005, 1.06, 1.87), (s * 1.005, 1.76, 1.87), (s * 0.965, 1.60, top - 0.04), (s * 0.965, 1.04, top - 0.04), (s, 0, 0))
        glass(m, (s * 1.005, 0.52, 1.87), (s * 1.005, 0.93, 1.87), (s * 0.965, 0.92, top - 0.04), (s * 0.965, 0.52, top - 0.04), (s, 0, 0))
        glass(m, (s * 0.03, 1.835, 1.87), (s * 0.96, 1.835, 1.87), (s * 0.92, 1.655, top - 0.05), (s * 0.03, 1.655, top - 0.05), (0, 1, 0))
        m.tube((s * 0.45, 1.87, 1.88), (s * 0.25, 1.75, 2.28), 0.009, "black", seg=3, caps=False)
        # door: seams, handle, hinges, the yellow stripe
        for y in (0.94, 1.78):
            m.box(s * (x1 + 0.004), y, 1.12, 0.012, 0.016, 0.74, "black")
        m.box(s * (x1 + 0.012), 1.04, 1.70, 0.025, 0.14, 0.03, "black", bottom=True)
        m.box(s * (x1 + 0.005), 1.12, 1.50, 0.012, 1.36, 0.06, "yellow", bottom=True)
        m.cbox(s * 0.98, 1.36, 0.66, 0.24, 0.56, 0.05, "diamond", 0.01)
        m.tube((s * 0.98, 1.36, 0.70), (s * 0.94, 1.36, 1.06), 0.02, "framed", seg=4, caps=False)
        mirror(m, s, 1.0, 1.72, 1.98)
        # wing: flat plate over the wheel that turns down in front
        sheet(m, [(1.60, 1.20), (1.72, 1.46), (1.86, 1.50), (2.95, 1.46), (3.16, 1.36), (3.26, 1.16)], *sorted((s * 0.56, s * 1.20)), 0.02, c, "body")
        for y in (2.0, 2.5, 3.0):
            m.box(s * 0.88, y, 1.485 - max(0, y - 2.6) * 0.06, 0.56, 0.025, 0.015, c)
        m.hull([(s * x, y, z) for x in (0.72, 1.00) for y, z in ((3.14, 1.30), (3.30, 1.30), (3.30, 1.56), (3.06, 1.60), (3.00, 1.46))], c, bev=0.03)
        round_lamp(m, s * 0.86, 3.31, 1.43, 0.095)
        m.tube((s * 1.08, 3.12, 1.40), (s * 1.08, 3.20, 1.40), 0.05, "orange", seg=8)
        # louvres in the side of the bonnet
        for i in range(7):
            y = 2.06 + i * 0.15
            k = (y - 1.84) / 1.5
            m.box(s * (0.637 - 0.10 * k), y, 1.50, 0.025, 0.05, 0.26, "black")
    # bonnet: a loft that narrows and falls to the grille, rounded over its edges
    rows = []
    for y, w, z in ((1.82, 0.64, 2.02), (2.40, 0.61, 1.96), (3.05, 0.565, 1.86), (3.26, 0.54, 1.78), (3.33, 0.50, 1.70)):
        half = [(w, 1.20), (w, z - 0.22), (w - 0.05, z - 0.09), (w - 0.18, z - 0.02), (0.0, z)]
        rows.append([(-x, y, zz) for x, zz in half] + [(x, y, zz) for x, zz in half[-2::-1]])
    loft(m, rows, c, "body", False)
    # grille of upright bars in its frame
    m.box(0, 3.315, 1.08, 1.00, 0.03, 0.60, "black")
    for i in range(11):
        m.box(-0.45 + i * 0.09, 3.335, 1.10, 0.026, 0.03, 0.55, c)
    m.box(0, 3.345, 1.66, 1.06, 0.04, 0.05, c, bottom=True).box(0, 3.345, 1.06, 1.06, 0.04, 0.05, c, bottom=True)
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.50, 3.31, 1.70), (0.50, 3.31, 1.08), (0.54, 3.1, 1.70), (0.56, 3.1, 1.08))], c, bev=0)
    for s in (-1, 1):
        m.box(s * 0.44, 2.45, 1.955, 0.10, 0.02, 0.03, "steel")
    m.tube((-0.40, 1.02, top + 0.09), (-0.40, 1.02, top + 0.22), 0.055, "orange", seg=8, mat="hot")
    m.tube((0.78, 0.34, 1.00), (0.78, 0.34, 2.45), 0.055, "5b463a", seg=8).tube((0.78, 0.34, 1.3), (0.78, 0.34, 1.95), 0.085, "steel", seg=8)


def bed(m, tilt=False):
    """Flat bed of planks with wooden sides that fold down on their hinges."""
    ym, ln = (B0 + B1) / 2, B1 - B0
    m.box(0, ym, FLOOR - 0.09, 2.42, ln, 0.09, "woodd", bottom=True)
    for i in range(5):
        m.box(0, B0 + 0.25 + i * 0.85, FLOOR - 0.23, 2.30, 0.09, 0.14, "framed", bottom=True)
    h = 0.64
    for s in (-1, 1):
        m.box(s * 1.21, ym, FLOOR - 0.10, 0.05, ln + 0.04, 0.10, "framed", bottom=True)
        for k in range(3):       # three boards with a gap, posts outside
            m.box(s * 1.205, ym, FLOOR + 0.015 + k * 0.212, 0.045, ln, 0.197, "boardg", bottom=True)
        for i in range(6):
            m.box(s * 1.24, B0 + 0.08 + i * (ln - 0.16) / 5, FLOOR - 0.06, 0.03, 0.07, h + 0.05, G)
        for i in range(2):
            m.box(s * 1.25, B0 + ln * (0.27 + 0.46 * i), FLOOR + h - 0.10, 0.03, 0.12, 0.06, "steel", bottom=True)
        sheet(m, [(REAR[0] - 0.64, FLOOR - 0.32), (REAR[0] - 0.5, FLOOR - 0.13), (REAR[1] + 0.5, FLOOR - 0.13), (REAR[1] + 0.64, FLOOR - 0.32)], *sorted((s * 0.76, s * 1.20)), 0.015, "black", "body")
    for y in (B0, B1):
        hh = h if y == B0 else h + 0.22
        for k in range(3 if y == B0 else 4):
            m.box(0, y, FLOOR + 0.015 + k * 0.212, 2.40, 0.045, 0.197, "boardg", bottom=True)
        for x in (-0.9, 0, 0.9):
            m.box(x, y + (0.035 if y > 0 else -0.035), FLOOR - 0.06, 0.07, 0.03, hh + 0.05, G)
    if not tilt:
        return
    # canvas over five bows, it sags between them and is tied down over the sides
    prof = [(1.23, FLOOR + h - 0.10), (1.22, 2.55), (1.08, 2.80), (0.62, 2.95), (0, 3.0)]
    prof = [(-x, z) for x, z in prof] + prof[-2::-1]
    n = 16
    rows = []
    for i in range(n + 1):
        k = 1 - 0.018 * abs(math.sin(math.pi * 4 * i / n))
        rows.append([(x * k, B0 - 0.03 + (ln + 0.06) * i / n, FLOOR + (z - FLOOR) * (1 - (1 - k) * (z > 2.5))) for x, z in prof])
    loft(m, rows, "tarp", "body", False)
    for y, d in ((B1 + 0.03, 1), (B0 - 0.03, -1)):
        facing(m, [(x, y, z) for x, z in prof], "tarp", (0, y - d, 2))
    facing(m, [(-0.62, B0 - 0.036, 2.02), (0.62, B0 - 0.036, 2.02), (0.58, B0 - 0.036, 2.72), (-0.58, B0 - 0.036, 2.72)], "black", (0, 0, 2))
    for s in (-1, 1):
        for i in range(9):
            y = B0 + 0.2 + i * 0.44
            m.tube((s * 1.245, y, FLOOR + h - 0.06), (s * 1.255, y + 0.1, FLOOR + 0.28), 0.007, "cream", seg=3, caps=False)
        m.box(s * 1.236, ym, FLOOR + h - 0.09, 0.012, ln, 0.04, "4a4f39", bottom=True)


def truck(m, tilt=False, load=False):
    chassis(m)
    cab(m)
    bed(m, tilt)
    if load:          # crates with rope handles, strapped down
        for x, y, w, l, h, c in ((-0.56, -3.05, 1.0, 1.1, 0.5, "boardo"), (0.56, -3.05, 1.0, 1.1, 0.5, "boardo"), (-0.56, -1.80, 1.0, 1.1, 0.62, "wood"), (0.56, -1.80, 1.0, 1.1, 0.42, "boardo"), (0.0, -0.60, 1.9, 1.0, 0.72, "wood")):
            m.box(x, y, FLOOR, w, l, h, c)
            for e in (-0.3, 0.3):
                m.box(x, y + e * l, FLOOR + h, w * 0.98, 0.07, 0.02, "woodd" if c == "wood" else "boardg", bottom=True)
        for s in (-1, 1):
            wire(m, [(s * 1.18, -2.4, FLOOR + 0.6), (0, -2.42, FLOOR + 0.66)], 0.012, "cream", 3)
    return m


sk.family("truck", truck)
sk.family("truck_k", truck, True)
REG["supply_truck"] = lambda: truck(Model("supply_truck"), False, True)


# ============================================================== cabs of fleet.py ==
def cabover(m, c, y=0.0, band="cream", sleeper=True):
    """Cab over the engine after the KamAZ: upright front, two-part screen, a black band with the name under it, the
    lamps in the bumper. Its back wall stands at y + 2.2 (a short cab at y + 2.6), its front at y + 4.1."""
    b = 2.2 if sleeper else 2.62
    m.hull([(s * x, y + q, z) for s in (-1, 1) for x, q, z in ((1.16, b, 0.86), (1.16, 4.06, 0.80), (1.17, b, 1.72), (1.15, 4.12, 1.66))], c, bev=0.04)
    m.hull([(s * x, y + q, z) for s in (-1, 1) for x, q, z in ((1.10, b, 2.58), (1.08, 3.90, 2.58), (0.98, b + 0.06, 2.76), (0.96, 3.74, 2.76))], c, bev=0.04)
    d = 3.02 if sleeper else 3.0
    for s in (-1, 1):
        for p, q in (((1.16, b), (1.09, b)), ((1.16, d - 0.02), (1.09, d - 0.04)), ((1.13, 4.06), (1.06, 3.85))):
            m.hull([(s * (p[0] - e), y + p[1] + f, 1.70) for e in (0, 0.06) for f in (0, 0.07)] + [(s * (q[0] - e), y + q[1] + f, 2.60) for e in (0, 0.06) for f in (0, 0.07)], c, bev=0)
        glass(m, (s * 1.135, y + d + 0.06, 1.73), (s * 1.125, y + 4.04, 1.73), (s * 1.065, y + 3.84, 2.56), (s * 1.075, y + d + 0.04, 2.56), (s, 0, 0))
        if sleeper:
            slab(m, [(s * 1.14, y + b + 0.04, 1.70), (s * 1.14, y + d, 1.70), (s * 1.085, y + d - 0.02, 2.60), (s * 1.085, y + b + 0.04, 2.60)], (s, 0, 0.07), 0.015, c, "body")
            for k in range(4):
                m.box(s * 1.17, y + b + 0.4, 1.10 + k * 0.10, 0.02, 0.42, 0.03, "black", bottom=True)
        glass(m, (s * 0.03, y + 4.12, 1.73), (s * 1.06, y + 4.12, 1.73), (s * 0.98, y + 3.91, 2.55), (s * 0.03, y + 3.91, 2.55), (0, 1, 0.2))
        m.tube((s * 0.55, y + 4.15, 1.74), (s * 0.22, y + 4.05, 2.12), 0.010, "black", seg=3, caps=False)
        for q in (d, 3.98):
            m.box(s * 1.165, y + q, 0.92, 0.014, 0.018, 0.80, "black")
        m.box(s * 1.18, y + d + 0.13, 1.50, 0.03, 0.15, 0.035, "black", bottom=True)
        mirror(m, s, 1.12, y + 3.92, 2.0, 0.40)
        m.cbox(s * 1.02, y + 3.62, 0.46, 0.26, 0.50, 0.05, "diamond", 0.01)
        round_lamp(m, s * 0.86, y + 4.27, 0.60, 0.09)
        m.tube((s * 1.04, y + 4.12, 1.22), (s * 1.04, y + 4.16, 1.22), 0.05, "orange", seg=8)
    m.box(0, y + 4.125, 1.44, 2.08, 0.02, 0.17, "black")          # band with the letters
    for k in range(5):
        m.box(-0.28 + k * 0.14, y + 4.14, 1.48, 0.09, 0.015, 0.09, "steell")
    m.box(0, y + 4.09, 0.90, 1.50, 0.03, 0.46, "black")
    for k in range(4):
        m.box(0, y + 4.11, 0.94 + k * 0.11, 1.46, 0.03, 0.045, c, bottom=True)
    m.box(0, y + 3.95, 0.52, 2.1, 0.36, 0.34, "framed", bottom=True)
    m.cbox(0, y + 4.18, 0.42, 2.36, 0.18, 0.34, band, 0.03).box(0, y + 4.28, 0.50, 0.50, 0.012, 0.12, "cream")
    for k in (-0.5, 0, 0.5):
        m.box(k, y + 3.70, 2.76, 0.16, 0.06, 0.05, "orange")


# ========================================================================= car ==
def car():
    """UAZ-469: open-country car with a canvas top, flat panels, lamps set in the wings."""
    m = Model("car")
    c = G
    for s in (-1, 1):
        for y in (-1.19, 1.19):
            sk.tyre(m, s * 0.72, y, 0.37, 0.37, 0.21, "cream", lugs=0, seg=14, nuts=0)
    m.box(0, -0.05, 0.42, 0.9, 3.5, 0.12, "framed", bottom=True)
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.84, -1.94, 0.80), (0.84, 0.72, 0.80), (0.86, -1.94, 1.10), (0.86, 0.72, 1.12), (0.84, -1.94, 1.14), (0.84, 0.74, 1.16))], c, bev=0.02)
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.84, -0.64, 0.50), (0.84, 0.60, 0.50), (0.84, -0.70, 0.82), (0.84, 0.64, 0.82))], c, bev=0.01)
    # bonnet, wings with round edges, grille
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.60, 0.70, 0.72), (0.56, 1.84, 0.62), (0.62, 0.70, 1.12), (0.55, 1.80, 1.06), (0.45, 0.70, 1.18), (0.42, 1.76, 1.11))], c, bev=0.02)
    for s in (-1, 1):
        a, b = sorted((s * 0.52, s * 0.87))
        sheet(m, [(0.62, 0.62), (0.70, 0.84), (0.86, 0.96), (1.55, 0.95), (1.78, 0.90), (1.88, 0.76), (1.89, 0.56)], a, b, 0.02, c, "body")
        sheet(m, [(-0.64, 0.60), (-0.76, 0.80), (-0.95, 0.86), (-1.45, 0.86), (-1.66, 0.78), (-1.80, 0.60)], a, b, 0.02, c, "body")
        m.hull([(s * x, y, z) for x in (0.56, 0.85) for y, z in ((1.80, 0.60), (1.88, 0.60), (1.87, 0.80), (1.72, 0.92), (1.60, 0.93))], c, bev=0.02)
        round_lamp(m, s * 0.70, 1.89, 0.76, 0.08)
        m.tube((s * 0.70, 1.80, 0.965), (s * 0.70, 1.86, 0.965), 0.035, "orange", seg=6)
        m.box(s * 0.872, -0.06, 0.52, 0.012, 0.014, 0.62, "black").box(s * 0.872, 0.62, 0.52, 0.012, 0.014, 0.62, "black").box(s * 0.872, -0.76, 0.84, 0.012, 0.014, 0.30, "black")
        m.box(s * 0.88, 0.06, 1.0, 0.02, 0.10, 0.03, "black")
        m.cbox(s * 0.95, 0.68, 1.22, 0.14, 0.03, 0.14, "black", 0.01)
        m.box(s * 0.72, -1.955, 0.92, 0.12, 0.02, 0.10, "warn")
        glass(m, (s * 0.83, -0.04, 1.15), (s * 0.83, 0.72, 1.15), (s * 0.78, 0.46, 1.71), (s * 0.78, -0.04, 1.71), (s, 0, 0))
        glass(m, (s * 0.83, -0.80, 1.15), (s * 0.83, -0.04, 1.15), (s * 0.78, -0.04, 1.71), (s * 0.78, -0.80, 1.71), (s, 0, 0))
        glass(m, (s * 0.83, -1.76, 1.20), (s * 0.83, -0.84, 1.20), (s * 0.78, -0.84, 1.71), (s * 0.78, -1.68, 1.71), (s, 0, 0))
        glass(m, (s * 0.02, 0.74, 1.15), (s * 0.82, 0.74, 1.15), (s * 0.78, 0.48, 1.71), (s * 0.02, 0.48, 1.71), (0, 1, 0.3))
        for p, q in (((0.75, 0.74), (0.46, 0.50)), ((-0.06, -0.02), (-0.06, -0.02)), ((-0.88, -0.78), (-0.88, -0.78)), ((-1.92, -1.74), (-1.86, -1.64))):
            m.hull([(s * (0.85 - e), y, 1.14) for e in (0, 0.05) for y in p] + [(s * (0.795 - e), y, 1.72) for e in (0, 0.05) for y in q], "tarp" if p[0] < 0.5 else c, bev=0)
        m.box(s * 0.835, -1.4, 1.12, 0.03, 1.05, 0.12, "tarp")
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.81, 0.48, 1.69), (0.81, -1.90, 1.67), (0.70, 0.36, 1.80), (0.70, -1.80, 1.80), (0.50, -0.7, 1.84))], "tarp", bev=0.03)
    glass(m, (-0.42, -1.90, 1.24), (0.42, -1.90, 1.24), (0.40, -1.86, 1.60), (-0.40, -1.86, 1.60), (0, -1, 0))
    m.hull([(s * x, y, z) for s in (-1, 1) for x, y, z in ((0.81, -1.94, 1.12), (0.81, -1.90, 1.12), (0.45, -1.92, 1.68), (0.80, -1.88, 1.68), (0.45, -1.92, 1.12))][:5], "tarp", bev=0)
    m.hull([(s * x, y, z) for s in (1, -1) for x, y, z in ((0.81, -1.94, 1.12), (0.81, -1.90, 1.12), (0.45, -1.92, 1.68), (0.80, -1.88, 1.68), (0.45, -1.92, 1.12))][:5], "tarp", bev=0)
    m.box(0, 1.865, 0.66, 0.98, 0.02, 0.32, "black")
    for k in range(8):
        m.box(-0.42 + k * 0.12, 1.875, 0.66, 0.05, 0.02, 0.32, c)
    m.cbox(0, 1.98, 0.46, 1.70, 0.10, 0.14, "framed", 0.02).box(0, 2.035, 0.48, 0.44, 0.01, 0.10, "cream")
    for s in (-1, 1):
        m.cbox(s * 0.70, -2.0, 0.46, 0.34, 0.08, 0.13, "framed", 0.015)
    m.tube((0.25, -1.96, 0.94), (0.25, -2.12, 0.94), 0.36, "rubber", seg=16).tube((0.25, -2.12, 0.94), (0.25, -2.14, 0.94), 0.2, "cream", seg=12)
    return m


REG["car"] = car
