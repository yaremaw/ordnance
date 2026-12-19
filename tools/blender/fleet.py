"""Vehicles that move goods inside the plant, after soviet machines, and what stands in a loading bay.

A vehicle faces +Y and its origin is the fixed axle on the ground, the point that follows the lane (Fleet.TYPES in the game).
Parts the game moves: body, steer (one steered wheel with its hub at the origin of the part), rail (the outer mast, its
origin is the joint it tilts around), mast (the inner mast), forks (the carriage, forks at floor height), boom and arm (telehandler and crane), hook. Moving parts have their origin in
the joint. Wheels that only roll are part of the body and turn in the shader.
"""
import math

from buildings import text
from kit import Model
import soviet_kit as sk
from soviet_kit import loft, sheet, wire
from soviet_truck import cabover, glass

REG = {}
OCHRE, MINT, TRACTOR = "937639", "748276", "48606e"     # worn machine paints: Lviv works, battery trucks, tractors


def model(fn):
    REG[fn.__name__] = fn
    return fn


def _steer(m, r, w, hub, lugs=0):
    """A single steered wheel around the origin of its part, the game places one left and one right."""
    m.part("steer")
    sk.tyre(m, 0.0001, 0, 0, r, w, hub, lugs=lugs, seg=14, nuts=5)


def _weight(m, w, y0, y1, z0, z1, c, n=3):
    """Cast counterweight from y0 back to y1: round corners in plan, the upper edge drawn in."""
    d = y0 - y1
    rows = []
    for z, k in ((z0, 0.90), (z0 + 0.10, 1.0), (z1 - 0.14, 1.0), (z1 - 0.04, 0.95), (z1, 0.84)):
        r = min(d * 0.8, w * 0.5)
        half = [(w, y0)] + [(w - r + math.cos(math.pi / 2 * i / n) * r, y1 + r - math.sin(math.pi / 2 * i / n) * r) for i in range(n + 1)]
        ring = [(x * (0.9 + 0.1 * k) if k < 1 else x, y0 + (y - y0) * k, z) for x, y in half]
        rows.append([(-x, y, zz) for x, y, zz in ring] + [(x, y, zz) for x, y, zz in ring[::-1]])
    return loft(m, rows, c, "body", True)


def _hood(m, w, y0, y1, z0, z1, c):
    """Engine hood from y0 back to y1 with round shoulders, it falls a little to the back."""
    rows = []
    for y, k in ((y1, 0.955), (y1 + 0.08, 0.985), (y0, 1.0)):
        h = z0 + (z1 - z0) * k
        half = [(w * k, z0), (w * k, h - 0.20), (w * k - 0.05, h - 0.08), (w * k - 0.18, h - 0.01), (0, h)]
        rows.append([(-x, y, z) for x, z in half] + [(x, y, z) for x, z in half[-2::-1]])
    return loft(m, rows, c, "body", True)


def _guard(m, x, y0, y1, z0, z1, c="framed", r=0.035, bars=5, lean=0.12):
    """Overhead guard: four posts and a roof grid."""
    for s in (-1, 1):
        m.tube((s * x, y0, z0), (s * x * 0.94, y0 + lean, z1), r, c, seg=5).tube((s * x, y1, z0), (s * x * 0.94, y1 - lean * 2.2, z1), r, c, seg=5)
        m.tube((s * x * 0.94, y0 + lean - 0.1, z1), (s * x * 0.94, y1 - lean * 2.2 + 0.1, z1), r, c, seg=5)
    a, b = y0 + lean - 0.1, y1 - lean * 2.2 + 0.1
    for i in range(bars):
        y = a + (b - a) * i / (bars - 1)
        m.box(0, y, z1 - 0.025, x * 1.88, 0.05, 0.05, c, bottom=True)


def _seat(m, x, y, z, c="black"):
    m.cbox(x, y, z, 0.46, 0.46, 0.12, c, 0.04).hull([(x + a, y + b, z + h) for a in (-0.22, 0.22) for b, h in ((-0.26, 0.08), (-0.16, 0.08), (-0.36, 0.58), (-0.28, 0.6))], c, bev=0.03)


def _driver(m, x, y, z):
    """Seated driver, hands on the wheel."""
    m.hull([(x + a, y + b, z + h) for a, b, h in ((-0.2, -0.16, 0.02), (0.2, -0.16, 0.02), (-0.17, 0.08, 0.02), (0.17, 0.08, 0.02), (-0.23, -0.2, 0.48), (0.23, -0.2, 0.48), (-0.2, 0.04, 0.46), (0.2, 0.04, 0.46))], "uniform", bev=0.04)
    m.ball(x, y - 0.06, z + 0.66, 0.115, "skin", 10, 6, 1.15).ball(x, y - 0.06, z + 0.7, 0.14, "framed", 10, 6, 0.8, half=True)
    for s in (-1, 1):
        m.tube((x + s * 0.11, y, z + 0.06), (x + s * 0.13, y + 0.4, z + 0.08), 0.085, "denim", 0.07, 6).tube((x + s * 0.13, y + 0.4, z + 0.08), (x + s * 0.12, y + 0.46, z - 0.3), 0.065, "denim", 0.05, 6)
        m.tube((x + s * 0.24, y - 0.1, z + 0.42), (x + s * 0.2, y + 0.16, z + 0.24), 0.055, "uniform", 0.045, 6).tube((x + s * 0.2, y + 0.16, z + 0.24), (x + s * 0.08, y + 0.36, z + 0.34), 0.045, "skin", 0.035, 6)


def _wheelhouse(m, x, y, z):
    m.tube((x, y + 0.12, z - 0.35), (x, y, z), 0.03, "black", seg=5)
    for i in range(10):
        a, b = math.tau * i / 10, math.tau * (i + 1) / 10
        m.tube((x + math.cos(a) * 0.16, y - math.sin(a) * 0.06, z + math.sin(a) * 0.15), (x + math.cos(b) * 0.16, y - math.sin(b) * 0.06, z + math.sin(b) * 0.15), 0.014, "black", seg=4, caps=False)


def _mast(m, y, w, h, tilt=0.0, c="framed"):
    """Outer mast, inner mast and carriage as moving parts. y: front face of the mast."""
    m.part("rail", (0, y - 0.1, 0.25))
    for s in (-1, 1):
        m.box(s * w, y - 0.09, 0.12, 0.09, 0.16, h, c)
        m.tube((s * w * 0.62, y - 0.12, 0.2), (s * w * 0.62, y - 0.12, h * 0.94), 0.045, "steell", seg=8)
        m.tube((s * w * 0.9, y - 0.16, h * 0.42), (s * w * 0.8, y - 0.75, h * 0.3), 0.045, "framed", seg=6)
    for z in (0.16, h - 0.06, h * 0.55):
        m.box(0, y - 0.13, z, w * 2, 0.06, 0.12, c, bottom=True)
    m.part("mast")
    for s in (-1, 1):
        m.box(s * (w - 0.1), y - 0.08, 0.14, 0.07, 0.13, h - 0.06, "steel")
        m.tube((s * 0.09, y - 0.07, 0.3), (s * 0.09, y - 0.07, h), 0.016, "black", seg=4)
    m.box(0, y - 0.07, h + 0.02, w * 2 - 0.2, 0.08, 0.09, "steel", bottom=True).tube((-0.16, y - 0.07, h - 0.02), (0.16, y - 0.07, h - 0.02), 0.07, "steell", seg=10)


def _forks(m, y, half, length, spread, z=0.05, c="steel", rack=1.0, rolls=False):
    """Carriage with two forks; the blades lie at the height z."""
    m.part("forks")
    for k in (0.22, 0.62):
        m.box(0, y + 0.03, z + k, half * 2, 0.07, 0.12, "framed", bottom=True)
    for s in (-1, 1):
        x = s * spread
        m.box(x, y + 0.1, z, 0.13, 0.06, 0.78, c)
        m.hull([(x + a * 0.065, y + b, z + k) for a in (-1, 1) for b, k in ((0.08, 0), (0.08, 0.055), (length * 0.6, 0.0), (length * 0.6, 0.05), (length, 0.012), (length, 0.024))], c)
        if rack:
            m.box(s * half * 0.94, y + 0.05, z + 0.7, 0.05, 0.05, rack * 0.55, "framed")
    if rack:
        for i in range(5):
            m.box(-half * 0.8 + i * half * 0.4, y + 0.05, z + 0.74, 0.03, 0.03, rack * 0.5, "framed")
        m.box(0, y + 0.05, z + 0.7 + rack * 0.52, half * 1.95, 0.05, 0.05, "framed", bottom=True)


def _lights(m, x, y, z, back=None):
    for s in (-1, 1):
        m.tube((s * x, y - 0.04, z), (s * x, y + 0.05, z), 0.075, "black", seg=8).tube((s * x, y + 0.04, z), (s * x, y + 0.055, z), 0.06, "cream", seg=8)
        if back:
            m.box(s * back[0], back[1], back[2], 0.1, 0.03, 0.16, "warn")


@model
def fork_electric():
    """Battery truck after the EP-103: a flat box with the cells under the seat, round iron weight behind. 2.5 t."""
    m = Model("fork_electric")
    P = OCHRE
    # frame and battery box, its lid with handles, air slots
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((0.53, 0.18, 0.18), (0.53, -1.28, 0.22), (0.53, 0.18, 0.60), (0.53, -1.28, 0.60))], P, bev=0.02)
    m.cbox(0, -0.72, 0.60, 1.00, 0.96, 0.46, P, 0.03).box(0, -0.72, 1.06, 0.94, 0.88, 0.02, "framed")
    for s in (-1, 1):
        for k in range(5):
            m.box(s * 0.502, -1.02 + k * 0.15, 0.72, 0.014, 0.09, 0.20, "black", bottom=True)
        m.box(s * 0.50, -0.72, 0.96, 0.03, 0.20, 0.03, "steel", bottom=True)
        m.box(s * 0.534, -0.62, 0.30, 0.012, 0.50, 0.20, "framed")
    _weight(m, 0.53, -1.22, -1.74, 0.24, 1.08, "framed")
    m.box(0, 0.02, 0.30, 0.9, 0.46, 0.04, "diamond")
    # dashboard, a plain sheet with the switch box and one round dial
    m.hull([(a * 0.46, y, z) for a in (-1, 1) for y, z in ((0.22, 0.3), (0.30, 0.3), (0.26, 1.06), (0.18, 1.04))], P, bev=0.015)
    m.cbox(0.26, 0.14, 0.92, 0.22, 0.10, 0.18, "framed", 0.01).tube((-0.16, 0.185, 0.96), (-0.16, 0.165, 0.96), 0.06, "cream", seg=10)
    for k in range(3):
        m.tube((0.12 + k * 0.08, 0.08, 1.0), (0.12 + k * 0.08, 0.02, 1.22), 0.012, "steel", seg=4).ball(0.12 + k * 0.08, 0.02, 1.23, 0.025, "black", 6, 4)
    for s in (-1, 1):
        sk.tyre(m, s * 0.5, 0, 0.27, 0.27, 0.2, "cream", lugs=0, seg=14, nuts=5)
        sheet(m, [(-0.36, 0.40), (-0.28, 0.56), (0.0, 0.61), (0.28, 0.56), (0.36, 0.40)], *sorted((s * 0.38, s * 0.61)), 0.02, P, "body")
    _seat(m, 0, -0.72, 1.06)
    _driver(m, 0, -0.66, 1.18)
    _wheelhouse(m, 0, -0.2, 1.32)
    _guard(m, 0.50, -1.24, 0.24, 1.0, 2.06, P, 0.028, 4)
    _lights(m, 0.42, 0.28, 1.30, (0.36, -1.75, 0.92))
    _mast(m, 0.5, 0.33, 1.95)
    _forks(m, 0.5, 0.46, 1.12, 0.24, rack=0.9)
    _steer(m, 0.21, 0.16, "cream")
    return m


@model
def fork_house():
    """Small battery stacker for the aisles inside a hall. The driver stands behind the box with the cells."""
    m = Model("fork_house")
    P = MINT
    m.cbox(0, -0.18, 0.14, 0.94, 0.90, 0.50, P, 0.02).cbox(0, -0.18, 0.64, 0.90, 0.80, 0.42, P, 0.05)
    m.box(0, -0.18, 1.06, 0.70, 0.60, 0.02, "framed")
    for s in (-1, 1):
        for k in range(4):
            m.box(s * 0.452, -0.42 + k * 0.15, 0.76, 0.014, 0.08, 0.20, "black", bottom=True)
        m.box(s * 0.474, -0.18, 0.30, 0.012, 0.60, 0.07, "yellow", bottom=True)
        # side plates of the platform, rounded at the back
        m.hull([(s * x, y, z) for x in (0.45, 0.49) for y, z in ((-0.60, 0.14), (-1.02, 0.14), (-1.13, 0.28), (-1.17, 0.60), (-1.10, 0.88), (-0.92, 1.02), (-0.60, 1.06))], P, bev=0)
        m.tube((s * 0.47, -1.06, 0.92), (s * 0.47, -0.62, 1.10), 0.022, "steel", seg=5)
        sk.tyre(m, s * 0.47, 0, 0.22, 0.22, 0.14, "cream", lugs=0, seg=14, nuts=0)
        m.box(s * 0.36, -1.175, 0.66, 0.09, 0.02, 0.09, "warn")
    m.box(0, -0.88, 0.16, 0.88, 0.54, 0.06, "diamond").box(0, -1.14, 0.14, 0.90, 0.05, 0.62, P, bottom=True)
    m.box(0, -1.10, 0.80, 0.70, 0.07, 0.22, "black")
    # control desk: dial, contactor lever, tiller
    m.hull([(a * 0.30, y, z) for a in (-1, 1) for y, z in ((-0.60, 1.06), (-0.40, 1.06), (-0.42, 1.24), (-0.56, 1.20))], "framed", bev=0.02)
    m.tube((0.14, -0.50, 1.21), (0.14, -0.52, 1.245), 0.055, "cream", seg=10).tube((-0.16, -0.5, 1.2), (-0.16, -0.52, 1.36), 0.016, "steel", seg=5).ball(-0.16, -0.52, 1.37, 0.032, "black", 6, 4)
    y, z = -0.86, 0.22
    for s in (-1, 1):
        m.tube((s * 0.1, y, z), (s * 0.1, y, z + 0.82), 0.07, "denim", 0.09, 7).box(s * 0.1, y + 0.05, z, 0.11, 0.27, 0.09, "black")
        m.tube((s * 0.24, y - 0.02, z + 1.36), (s * 0.24, y + 0.12, z + 1.1), 0.055, "denim", 0.048, 6).tube((s * 0.24, y + 0.12, z + 1.1), (s * 0.15, y + 0.34, z + 1.08), 0.045, "skin", 0.035, 6)
    m.hull([(a * u, y + b, z + h) for a in (-1, 1) for u, b, h in ((0.17, -0.11, 0.78), (0.17, 0.12, 0.78), (0.23, -0.12, 1.36), (0.23, 0.1, 1.36), (0.12, 0, 1.46))], "denim", bev=0.04)
    m.ball(0, y, z + 1.6, 0.11, "skin", 10, 6, 1.15).ball(0, y, z + 1.63, 0.125, "framed", 10, 6, 0.8, half=True)
    _guard(m, 0.46, -1.10, 0.24, 1.0, 2.16, P, 0.026, 4)
    _lights(m, 0.36, 0.24, 1.6)
    _mast(m, 0.5, 0.31, 2.0)
    _forks(m, 0.5, 0.44, 1.12, 0.24, rack=0.9)
    _steer(m, 0.17, 0.12, "cream")
    return m


@model
def fork_diesel():
    """5 t truck after the Lviv 4045: lorry engine under a round hood at the back, cast weight, wings over the front wheels."""
    m = Model("fork_diesel")
    P = OCHRE
    m.hull([(a * 0.60, y, z) for a in (-1, 1) for y, z in ((0.30, 0.34), (-1.80, 0.34), (0.30, 0.66), (-1.80, 0.74))], "framed", bev=0.02)
    _weight(m, 0.75, -2.00, -2.68, 0.34, 1.12, P)
    # hood: a loft with round shoulders, louvres in its sides, radiator grille that looks back
    _hood(m, 0.60, -0.98, -2.50, 0.74, 1.40, P)
    m.box(0, -2.515, 0.92, 0.84, 0.03, 0.38, "black", bottom=True)
    for i in range(8):
        m.box(-0.36 + i * 0.103, -2.53, 0.92, 0.03, 0.03, 0.38, P, bottom=True)
    for s in (-1, 1):
        for k in range(7):
            m.box(s * 0.605, -2.22 + k * 0.15, 0.88, 0.02, 0.05, 0.28, "black", bottom=True)
        m.box(s * 0.612, -1.6, 1.20, 0.02, 1.2, 0.03, "steel", bottom=True)
    # floor, dashboard, pedals
    m.box(0, -0.05, 0.66, 1.16, 0.96, 0.04, "diamond").hull([(a * 0.58, y, z) for a in (-1, 1) for y, z in ((0.44, 0.6), (0.54, 0.6), (0.48, 1.30), (0.36, 1.26))], P, bev=0.03)
    m.box(0.2, 0.36, 1.10, 0.46, 0.02, 0.12, "black")
    for k in range(3):
        m.tube((0.06 + k * 0.14, 0.352, 1.16), (0.06 + k * 0.14, 0.34, 1.16), 0.045, "cream", seg=8)
        m.tube((0.34 + k * 0.08, 0.02, 0.70), (0.34 + k * 0.08, -0.10, 1.28), 0.012, "steel", seg=4).ball(0.34 + k * 0.08, -0.10, 1.29, 0.027, "black", 6, 4)
    for s in (-1, 1):
        sk.tyre(m, s * 0.63, 0, 0.42, 0.42, 0.34, "cream", lugs=12, seg=14, nuts=6)
        a, b = sorted((s * 0.44, s * 0.82))
        sheet(m, [(-0.66, 0.66), (-0.54, 0.84), (-0.28, 0.96), (0.20, 0.97), (0.44, 0.88), (0.56, 0.70)], a, b, 0.025, P, "body")
        wire(m, [(s * 0.82, y, z) for y, z in ((-0.66, 0.66), (-0.54, 0.84), (-0.28, 0.96), (0.20, 0.97), (0.44, 0.88), (0.56, 0.70))], 0.014, P, 4)
        m.box(s * 0.72, -0.86, 0.44, 0.24, 0.36, 0.04, "diamond", bottom=True)
        m.hull([(s * x, y, z) for x in (0.59, 0.61) for y, z in ((-0.50, 0.66), (0.40, 0.66), (0.36, 0.98), (-0.40, 0.98))], P, bev=0)
    m.tube((0.42, -2.1, 1.36), (0.42, -2.1, 1.78), 0.07, "5b463a", seg=8).tube((0.42, -2.1, 1.78), (0.42, -2.1, 2.2), 0.035, "5b463a", seg=8)
    _seat(m, 0, -0.85, 1.38)
    _driver(m, 0, -0.78, 1.48)
    _wheelhouse(m, 0, -0.28, 1.62)
    # guard of bent pipes with a sheet roof
    for s in (-1, 1):
        wire(m, [(s * 0.56, 0.40, 1.25), (s * 0.56, 0.22, 2.26), (s * 0.54, 0.10, 2.36), (s * 0.54, -1.30, 2.36), (s * 0.56, -1.44, 2.26), (s * 0.58, -1.50, 1.36)], 0.030, P, 6)
    for y in (0.10, -0.60, -1.30):
        m.tube((-0.54, y, 2.36), (0.54, y, 2.36), 0.022, P, seg=5, caps=False)
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((0.58, 0.14, 2.385), (0.58, -1.36, 2.385), (0.40, 0.14, 2.43), (0.40, -1.36, 2.43))], P, bev=0)
    _lights(m, 0.66, 0.50, 1.10, (0.62, -2.62, 0.96))
    _mast(m, 0.74, 0.46, 2.3)
    _forks(m, 0.74, 0.72, 1.2, 0.36, rack=1.0)
    _steer(m, 0.34, 0.28, "cream", 12)
    return m


@model
def fork_heavy():
    """Truck for castings, guns and containers after the Lviv 4008: cab of flat panes, twin front tyres, a huge weight."""
    m = Model("fork_heavy")
    P = OCHRE
    m.hull([(a * 0.84, y, z) for a in (-1, 1) for y, z in ((0.40, 0.52), (-3.2, 0.52), (0.40, 1.0), (-3.2, 1.12))], "framed", bev=0.03)
    _weight(m, 1.18, -2.95, -4.08, 0.50, 1.62, P)
    for k in range(2):
        m.box(0, -4.09, 0.74 + k * 0.20, 1.7, 0.02, 0.06, "black", bottom=True)
    _hood(m, 0.90, -1.66, -3.86, 1.10, 2.02, P)
    m.box(0, -3.875, 1.66, 1.10, 0.03, 0.26, "black", bottom=True)
    for s in (-1, 1):
        for k in range(8):
            m.box(s * 0.905, -3.45 + k * 0.17, 1.28, 0.02, 0.06, 0.46, "black", bottom=True)
        for x in (0.72, 1.06):
            sk.tyre(m, s * x, 0, 0.62, 0.62, 0.32, "cream", lugs=12 if x > 1 else 0, seg=13, nuts=6 if x > 1 else 0)
        a, b = sorted((s * 0.54, s * 1.25))
        arc = [(-0.86, 1.02), (-0.66, 1.28), (-0.34, 1.40), (0.30, 1.40), (0.62, 1.28), (0.80, 1.02)]
        sheet(m, arc, a, b, 0.03, P, "body")
        wire(m, [(s * 1.25, y, z) for y, z in arc], 0.018, P, 4)
        m.box(s * 1.04, -1.22, 0.46, 0.34, 0.6, 0.04, "diamond", bottom=True).box(s * 1.0, -1.22, 0.86, 0.30, 0.6, 0.04, "diamond", bottom=True)
        m.tube((s * 0.5, 0.72, 2.1), (s * 0.42, -0.5, 1.5), 0.07, "steell", seg=8)
        wire(m, [(s * 0.74, -1.62, 1.6), (s * 0.80, -1.64, 1.9), (s * 0.80, -1.64, 2.5), (s * 0.72, -1.62, 2.6)], 0.014, "steel", 4)
    # cab
    m.cbox(0, -0.95, 1.36, 1.36, 1.32, 0.66, P, 0.03)
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((0.74, -0.18, 2.98), (0.74, -1.70, 2.98), (0.74, -0.18, 3.04), (0.74, -1.70, 3.04), (0.52, -0.34, 3.12), (0.52, -1.54, 3.12))], P, bev=0.01)
    for a in (-0.65, 0.65):
        for b in (-1.58, -0.32):
            m.box(a, b, 2.0, 0.07, 0.07, 1.0, P)
    for s in (-1, 1):
        glass(m, (s * 0.67, -1.54, 2.03), (s * 0.67, -0.98, 2.03), (s * 0.67, -0.98, 2.97), (s * 0.67, -1.54, 2.97), (s, 0, 0))
        glass(m, (s * 0.67, -0.94, 2.03), (s * 0.67, -0.36, 2.03), (s * 0.67, -0.36, 2.97), (s * 0.67, -0.94, 2.97), (s, 0, 0))
        m.box(s * 0.69, -0.96, 1.40, 0.02, 0.02, 1.56, "black")
    glass(m, (-0.62, -0.29, 2.03), (0.62, -0.29, 2.03), (0.62, -0.29, 2.97), (-0.62, -0.29, 2.97), (0, 1, 0))
    glass(m, (-0.62, -1.61, 2.03), (0.62, -1.61, 2.03), (0.62, -1.61, 2.97), (-0.62, -1.61, 2.97), (0, -1, 0))
    _lights(m, 0.94, 0.62, 1.52, (0.95, -4.06, 1.30))
    m.tube((-0.62, -2.4, 1.95), (-0.62, -2.4, 2.4), 0.10, "5b463a", seg=8).tube((-0.62, -2.4, 2.4), (-0.62, -2.4, 3.0), 0.05, "5b463a", seg=8)
    m.tube((0.4, -1.3, 3.10), (0.4, -1.3, 3.24), 0.06, "orange", seg=8, mat="hot")
    _mast(m, 1.12, 0.72, 3.0)
    _forks(m, 1.12, 1.16, 1.88, 0.58, z=0.06, rack=1.1)
    _steer(m, 0.55, 0.36, "cream", 14)
    return m


@model
def telehandler():
    """Loader on the base of a Minsk tractor: its cab with the round roof, the upright radiator with the lamps beside it,
    and a boom that turns around a joint at the back. The arm slides out of the boom, the forks stay level."""
    m = Model("telehandler")
    P, W = TRACTOR, "b5b1a0"
    m.cbox(0, -0.62, 0.5, 1.0, 3.3, 0.42, "framed", 0.03)
    # engine on the right under the long bonnet
    old = m.push(0.66, 0, 0)
    rows = []
    for y, h in ((-1.98, 1.24), (-1.9, 1.32), (0.62, 1.22), (0.74, 1.12)):
        half = [(0.40, 0.66), (0.40, h - 0.14), (0.34, h - 0.04), (0.0, h)]
        rows.append([(-x, y, z) for x, z in half] + [(x, y, z) for x, z in half[-2::-1]])
    loft(m, rows, P, "body", True)
    m.box(0, 0.755, 0.70, 0.60, 0.03, 0.36, "black")
    for i in range(6):
        m.box(0, 0.775, 0.72 + i * 0.058, 0.60, 0.03, 0.022, W, bottom=True)
    for k in range(7):
        m.box(0.405, -1.6 + k * 0.2, 0.80, 0.02, 0.07, 0.28, "black", bottom=True)
    m.tube((0.22, -0.55, 1.20), (0.22, -0.55, 1.62), 0.055, "5b463a", seg=8).tube((0.22, -0.55, 1.62), (0.22, -0.55, 2.15), 0.032, "5b463a", seg=8)
    m.pop(old)
    _weight(m, 1.08, -1.98, -2.36, 0.56, 1.08, "framed", 2)
    # cab on the left: light posts, large panes, roof like a lid with rounded edges
    m.hull([(x, y, z) for x in (-1.12, -0.28) for y, z in ((-1.3, 0.62), (0.65, 0.62), (0.72, 1.2), (-1.32, 1.2))], P, bev=0.02)
    for x in (-1.08, -0.32):
        for (ya, yb) in ((-1.28, -1.16), (-0.32, -0.32), (0.68, 0.46)):
            m.tube((x, ya, 1.18), (x, yb, 2.30), 0.032, W, seg=5, caps=False)
    m.hull([(-0.70 + a * x, y, z) for a in (-1, 1) for x, y, z in ((0.47, 0.60, 2.28), (0.47, -1.30, 2.28), (0.47, 0.60, 2.34), (0.47, -1.30, 2.34), (0.34, 0.44, 2.43), (0.34, -1.16, 2.43))], W, bev=0.03)
    glass(m, (-1.06, 0.69, 1.22), (-0.34, 0.69, 1.22), (-0.34, 0.48, 2.28), (-1.06, 0.48, 2.28), (0, 1, 0))
    glass(m, (-1.06, -1.29, 1.22), (-0.34, -1.29, 1.22), (-0.34, -1.17, 2.28), (-1.06, -1.17, 2.28), (0, -1, 0))
    glass(m, (-1.09, -0.30, 1.22), (-1.09, 0.64, 1.22), (-1.09, 0.44, 2.28), (-1.09, -0.30, 2.28), (-1, 0, 0))
    glass(m, (-1.09, -1.25, 1.22), (-1.09, -0.34, 1.22), (-1.09, -0.34, 2.28), (-1.09, -1.14, 2.28), (-1, 0, 0))
    glass(m, (-0.31, -1.25, 1.22), (-0.31, 0.64, 1.22), (-0.31, 0.44, 2.28), (-0.31, -1.14, 2.28), (1, 0, 0))
    _seat(m, -0.7, -0.7, 1.15)
    _driver(m, -0.7, -0.62, 1.25)
    _wheelhouse(m, -0.7, -0.08, 1.45)
    for s in (-1, 1):
        sk.tyre(m, s * 0.94, 0, 0.56, 0.56, 0.4, "8e4a38", lugs=14, seg=14, nuts=6)
        sheet(m, [(-0.62, 0.92), (-0.46, 1.10), (-0.10, 1.18), (0.36, 1.15), (0.62, 0.96)], *sorted((s * 0.74, s * 1.16)), 0.025, P, "body")
        m.box(s * 0.20, -2.0, 0.9, 0.05, 0.44, 0.98, "framed")
    m.box(-1.06, -0.82, 0.42, 0.22, 0.44, 0.04, "diamond", bottom=True)
    _lights(m, 0.95, 0.78, 0.96, (0.95, -2.35, 0.95))
    m.tube((-0.7, -0.9, 2.42), (-0.7, -0.9, 2.54), 0.055, "orange", seg=8, mat="hot")
    # joint at (0, -1.95, 1.75); the boom lies a little down to the front
    J = (0.0, -1.95, 1.72)
    m.part("boom", J)
    m.box(0, -0.55, 1.52, 0.34, 3.0, 0.4, OCHRE, bottom=True).tube((-0.26, J[1], J[2]), (0.26, J[1], J[2]), 0.13, "steell", seg=12)
    for y in (-1.5, -0.6, 0.3):
        m.box(0, y, 1.505, 0.37, 0.06, 0.43, OCHRE, bottom=True)
    m.box(0, 0.93, 1.49, 0.38, 0.1, 0.46, "framed", bottom=True)
    m.part("arm", J)
    m.box(0, 0.1, 1.57, 0.25, 2.5, 0.3, "steel", bottom=True).box(0, 1.4, 1.2, 0.2, 0.18, 0.62, "steel", bottom=True)
    _forks(m, 2.3, 0.6, 1.18, 0.3, z=0.06, rack=0.8)
    for s in (-1, 1):  # carriage bracket up to the arm
        m.box(s * 0.12, 2.2, 0.4, 0.06, 0.24, 0.55, "framed", bottom=True)
        m.hull([(s * x, y, z) for x in (0.12, 0.2) for y, z in ((1.32, 1.18), (1.32, 1.42), (1.52, 1.44), (2.24, 0.98), (2.24, 0.6), (2.12, 0.6))], "framed")
    m.tube((-0.24, 1.42, 1.31), (0.24, 1.42, 1.31), 0.05, "steell", seg=8).tube((0, 1.45, 1.66), (0, 2.2, 0.92), 0.045, "steell", seg=8)
    m.box(0, 2.2, 0.62, 0.4, 0.1, 0.36, "framed", bottom=True)
    _steer(m, 0.56, 0.4, "8e4a38", 14)
    return m


@model
def tugger():
    """Battery tractor for the trailers after the EK-2: blunt round nose with a sunken lamp, the driver sits on the cells."""
    m = Model("tugger")
    P = MINT
    m.hull([(a * 0.54, y, z) for a in (-1, 1) for y, z in ((-0.60, 0.22), (1.50, 0.22), (-0.60, 0.42), (1.50, 0.42))], "framed", bev=0.015)
    # nose: round in plan, high shoulders
    rows = []
    for z, k, d in ((0.30, 1.0, 0.0), (0.66, 1.0, 0.0), (0.84, 0.97, 0.03), (0.94, 0.86, 0.10)):
        rows.append([(0.55 * k, 0.72, z), (0.55 * k, 1.32, z), (0.50 * k, 1.54 - d, z), (0.34 * k, 1.68 - d, z), (0, 1.72 - d, z), (-0.34 * k, 1.68 - d, z), (-0.50 * k, 1.54 - d, z), (-0.55 * k, 1.32, z), (-0.55 * k, 0.72, z)])
    loft(m, rows, P, "body", True)
    for i in range(5):
        m.box(0, 1.70 - abs(i - 2) * 0.002, 0.40 + i * 0.055, 0.46, 0.03, 0.022, "black", bottom=True)
    m.tube((0, 1.64, 0.76), (0, 1.72, 0.76), 0.085, "steell", seg=12).tube((0, 1.72, 0.76), (0, 1.735, 0.76), 0.07, "cream", seg=12)
    m.hull([(a * 0.46, y, z) for a in (-1, 1) for y, z in ((0.66, 0.40), (0.74, 0.40), (0.72, 1.06), (0.62, 1.04))], P, bev=0.015)
    m.cbox(0, -0.16, 0.42, 1.02, 0.86, 0.38, P, 0.03).box(0, 0.45, 0.42, 1.0, 0.44, 0.03, "diamond")
    for k in range(6):
        m.box(0.0, -0.60, 0.48 + k * 0.045, 0.6, 0.02, 0.02, "black", bottom=True)
    m.cbox(0, 1.74, 0.26, 1.0, 0.07, 0.13, "black", 0.02)
    for s in (-1, 1):
        sk.tyre(m, s * 0.52, 0, 0.27, 0.27, 0.2, "cream", lugs=0, seg=14, nuts=5)
        sheet(m, [(-0.36, 0.46), (-0.26, 0.60), (0.0, 0.64), (0.26, 0.60), (0.36, 0.46)], *sorted((s * 0.40, s * 0.64)), 0.02, P, "body")
        sheet(m, [(0.86, 0.46), (0.96, 0.56), (1.15, 0.60), (1.34, 0.56), (1.44, 0.46)], *sorted((s * 0.50, s * 0.60)), 0.02, P, "body")
        m.box(s * 0.46, -0.615, 0.62, 0.09, 0.02, 0.09, "warn")
    _seat(m, 0, -0.12, 0.8)
    _driver(m, 0, -0.06, 0.9)
    _wheelhouse(m, 0, 0.42, 1.08)
    m.box(0, -0.66, 0.28, 0.3, 0.1, 0.12, "steel", bottom=True).tube((0, -0.62, 0.2), (0, -0.62, 0.5), 0.03, "steell", seg=6)
    m.tube((-0.45, -0.5, 0.8), (-0.45, -0.5, 1.75), 0.018, "framed", seg=5).tube((-0.45, -0.5, 1.75), (-0.45, -0.5, 1.87), 0.05, "orange", seg=8, mat="hot")
    _steer(m, 0.24, 0.16, "cream")
    return m


@model
def gun_cart():
    """Flat electric platform that carries a gun through the halls. The gun's axle stands over its middle."""
    m = Model("gun_cart", ao_ground=False)
    m.cbox(0, 1.5, 0.12, 2.7, 5.4, 0.2, "warn", 0.04).box(0, 1.5, 0.32, 2.5, 5.2, 0.02, "steel", bottom=True)
    for s in (-1, 1):
        m.box(s * 1.36, 1.5, 0.16, 0.03, 5.2, 0.07, "black", bottom=True).box(s * 1.02, 0.42, 0.34, 0.5, 0.1, 0.14, "framed").box(s * 1.02, -0.42, 0.34, 0.5, 0.1, 0.14, "framed")
        for y in (-0.6, 0.6, 2.4, 3.6):
            m.tube((s * 1.0, y, 0.14), (s * 1.24, y, 0.14), 0.14, "black", seg=12)
        m.tube((s * 1.2, 4.1, 0.3), (s * 1.2, 4.1, 0.5), 0.05, "orange", seg=8, mat="hot")
    return m.cbox(0, 4.0, 0.34, 0.5, 0.34, 0.3, "grey", 0.03)


@model
def trailer():
    """Platform trailer. Its axle is the origin, the drawbar reaches 2.2 m ahead."""
    m = Model("trailer")
    m.box(0, 0, 0.4, 1.24, 2.74, 0.06, "grilled", bottom=True)
    for s in (-1, 1):
        m.box(s * 0.6, 0, 0.36, 0.06, 2.8, 0.12, "framed", bottom=True).box(0, s * 1.37, 0.36, 1.26, 0.06, 0.12, "framed", bottom=True)
        for y in (0.0, 0.95):
            m.wheel(s * 0.44, y, 0.17, 0.17, 0.12, hub="cream")
        m.spinning(None, 0)
        m.box(s * 0.4, 0.5, 0.28, 0.06, 1.6, 0.08, "steel", bottom=True).tube((s * 0.56, -1.32, 0.46), (s * 0.56, -1.32, 1.1), 0.02, "framed", seg=5)
    m.tube((-0.56, -1.32, 1.1), (0.56, -1.32, 1.1), 0.02, "framed", seg=5).tube((-0.56, -1.32, 0.78), (0.56, -1.32, 0.78), 0.015, "framed", seg=5)
    m.tube((-0.2, 1.36, 0.32), (0, 2.14, 0.34), 0.028, "steel", seg=5).tube((0.2, 1.36, 0.32), (0, 2.14, 0.34), 0.028, "steel", seg=5).tube((0, 2.1, 0.34), (0, 2.22, 0.34), 0.05, "steel", seg=8)
    m.box(0, -1.42, 0.3, 0.2, 0.1, 0.1, "steel", bottom=True)
    for s in (-1, 1):
        m.box(s * 0.5, -1.405, 0.38, 0.12, 0.012, 0.07, "warn")
    return m


@model
def yard_truck():
    """Flatbed with stakes after the MAZ-500: short cab over the engine. Origin between the rear axles."""
    m = Model("yard_truck")
    cabover(m, "697c7c", 1.35, "framed", False)
    m.tube((0.55, 3.72, 0.9), (0.55, 3.72, 2.5), 0.05, "5b463a", seg=8).tube((-0.2, 3.66, 0.8), (-0.2, 3.66, 1.6), 0.40, "rubber", seg=12)
    for s in (-1, 1):
        m.box(s * 0.42, 1.55, 0.66, 0.12, 7.3, 0.24, "framed", bottom=True)
        for y in (-0.65, 0.65):
            sk.tyre(m, s * 0.94, y, 0.5, 0.5, 0.46, "8c5a3a", lugs=0, seg=15, deep=0.5, nuts=6)
        m.box(s * 0.95, -1.3, 0.4, 0.5, 0.03, 0.5, "rubber").box(s * 0.85, -2.08, 0.72, 0.36, 0.05, 0.12, "warn")
        sheet(m, [(3.66, 0.72), (3.78, 0.96), (4.02, 1.06), (4.58, 1.06), (4.82, 0.96), (4.92, 0.74)], *sorted((s * 0.74, s * 1.17)), 0.02, "framed", "body")
    m.tube((1.0, 1.5, 0.78), (1.0, 2.6, 0.78), 0.27, "framed", seg=12).cbox(-0.95, 2.0, 0.5, 0.42, 1.0, 0.45, "framed", 0.03)
    for y in (1.8, 2.3):
        m.tube((1.0, y - 0.025, 0.78), (1.0, y + 0.025, 0.78), 0.278, "steel", seg=12, caps=False)
    m.tube((-0.9, 0.65, 0.5), (0.9, 0.65, 0.5), 0.07, "framed", seg=8).tube((-0.9, -0.65, 0.5), (0.9, -0.65, 0.5), 0.07, "framed", seg=8)
    m.box(0, 0.6, 0.98, 2.46, 5.4, 0.1, "woodd", bottom=True)
    for s in (-1, 1):
        m.box(s * 1.22, 0.6, 0.94, 0.06, 5.44, 0.17, "framed", bottom=True)
        for k in range(5):
            m.box(s * 1.2, -1.9 + k * 1.25, 1.1, 0.06, 0.08, 0.34, "framed")
    for k in range(4):       # headboard of planks between posts
        m.box(0, 3.28, 1.10 + k * 0.235, 2.38, 0.045, 0.215, "wood", bottom=True)
    for x in (-1.1, 0, 1.1):
        m.box(x, 3.245, 1.06, 0.07, 0.04, 1.0, "framed")
    m.box(0, -2.1, 0.55, 2.2, 0.07, 0.13, "framed", bottom=True)
    _steer(m, 0.5, 0.34, "8c5a3a", 0)
    return m


@model
def lorry():
    """Road lorry after the KamAZ-5320: cab with a berth, drop sides of steel, a tarpaulin over five bows."""
    m = Model("lorry")
    cabover(m, "7b4b3c", 0.0, "cream", True)
    B0, B1 = -4.2, 1.8          # ends of the bed, its floor at 1.1
    for s in (-1, 1):
        m.box(s * 0.42, -0.4, 0.66, 0.10, 7.2, 0.24, "framed", bottom=True)
        for y in (-2.75, -1.45):
            sk.tyre(m, s * 0.94, y, 0.52, 0.52, 0.46, "8d8d83", lugs=0, seg=15, deep=0.5, nuts=6)
        m.box(s * 0.95, -3.50, 0.40, 0.5, 0.03, 0.55, "rubber").box(s * 0.85, -4.20, 0.72, 0.36, 0.05, 0.12, "warn")
        sheet(m, [(2.48, 0.76), (2.60, 0.98), (2.82, 1.08), (3.38, 1.08), (3.62, 0.98), (3.72, 0.76)], *sorted((s * 0.74, s * 1.17)), 0.02, "framed", "body")
    for y in (-1.45, -2.75, 3.1):
        m.tube((-0.9, y, 0.52), (0.9, y, 0.52), 0.07, "framed", seg=8)
    m.tube((1.0, 0.25, 0.78), (1.0, 1.45, 0.78), 0.28, "framed", seg=12)
    for y in (0.55, 1.15):
        m.tube((1.0, y - 0.025, 0.78), (1.0, y + 0.025, 0.78), 0.288, "steel", seg=12, caps=False)
    m.cbox(-1.0, 0.9, 0.52, 0.4, 0.9, 0.46, "framed", 0.03).tube((-0.3, 2.0, 1.0), (-0.3, 2.0, 1.75), 0.40, "rubber", seg=12)
    m.tube((0.80, 2.02, 0.8), (0.80, 2.02, 2.5), 0.10, "framed", seg=8)     # air intake behind the cab
    m.box(0, -4.22, 0.52, 2.2, 0.08, 0.13, "framed", bottom=True).box(0, -1.2, 0.98, 2.44, 6.0, 0.12, "woodd", bottom=True)
    for s in (-1, 1):
        m.box(s * 1.215, -1.2, 1.1, 0.05, 6.0, 0.55, "7b4b3c", bottom=True)
        for k in (1.2, 1.36, 1.52):          # pressed ribs
            m.box(s * 1.245, -1.2, k, 0.02, 5.9, 0.05, "7b4b3c", bottom=True)
        for i in range(4):
            m.box(s * 1.25, -4.16 + i * 1.97, 0.96, 0.05, 0.09, 0.72, "framed", bottom=True)
        for i in range(12):
            m.tube((s * 1.245, -4.0 + i * 0.5, 1.75), (s * 1.26, -3.85 + i * 0.5, 1.45), 0.008, "cream", seg=3, caps=False)
    prof = [(-1.225, 1.60), (-1.215, 2.60), (-1.14, 2.86), (-0.60, 3.04), (0, 3.10), (0.60, 3.04), (1.14, 2.86), (1.215, 2.60), (1.225, 1.60)]
    rows = []
    for i in range(17):
        k = 0.016 * abs(math.sin(math.pi * i / 4))
        rows.append([(x * (1 - k * (z > 1.7)), B0 + 6.0 * i / 16, z - k * z * (z > 2.7)) for x, z in prof])
    loft(m, rows, "tarp", "body", False)
    for y, d in ((B0, -1), (B1, 1)):
        sk.facing(m, [(x, y, z) for x, z in prof], "tarp", (0, y - d, 2))
    m.box(0, -4.225, 1.1, 2.42, 0.05, 0.55, "7b4b3c", bottom=True)
    for x in (-0.75, 0.75):
        m.tube((x, -4.212, 1.64), (x, -4.206, 2.9), 0.008, "cream", seg=3, caps=False)
    _steer(m, 0.52, 0.34, "8d8d83", 0)
    return m


@model
def yard_crane():
    """Mobile crane that stands on its outriggers beside a truck bay. The house turns around the origin."""
    m = Model("yard_crane")
    P = "yellow"
    for s in (-1, 1):
        m.box(s * 0.45, 0.2, 0.8, 0.16, 6.6, 0.3, "framed", bottom=True)
        for y in (-2.2, -1.0, 2.3):
            m.wheel(s * 1.0, y, 0.55, 0.55, 0.42, hub="cream", lugs=14)
        m.spinning(None, 0)
        for y in (-2.95, 1.2):  # outriggers on pads
            m.box(s * 1.5, y, 0.62, 1.6, 0.22, 0.2, P, bottom=True).tube((s * 2.2, y, 0.14), (s * 2.2, y, 0.9), 0.07, "steell", seg=8)
            m.box(s * 2.2, y, 0.02, 0.75, 0.75, 0.1, "woodd")
        m.box(s * 1.02, 0.1, 0.7, 0.46, 1.3, 0.45, P, bottom=True)
    m.box(0, -0.4, 1.06, 2.4, 5.6, 0.1, P, bottom=True).box(0, -3.18, 0.6, 2.3, 0.1, 0.3, "warn")
    # driver's cab at the front, low
    m.hull([(x, y, z) for x in (-1.15, 1.15) for y, z in ((2.55, 0.7), (3.85, 0.6), (3.95, 1.35), (3.5, 2.05), (2.6, 2.05))], P, bev=0.07)
    m.quad((1.05, 3.975, 1.36), (-1.05, 3.975, 1.36), (-1.05, 3.55, 2.0), (1.05, 3.55, 2.0), "blue", "glass", panes=33)
    _lights(m, 0.85, 3.86, 0.95)
    m.cyl(0, 0, 1.16, 0.72, 0.22, "framed", seg=20)
    m.part("house")
    m.hull([(x, y, z) for x in (-0.95, 0.95) for y, z in ((-2.1, 1.42), (-2.2, 2.1), (-1.5, 2.3), (0.5, 1.9), (0.6, 1.4))], P, bev=0.07)
    m.hull([(x, y, z) for x in (-1.05, 1.05) for y, z in ((-2.65, 1.45), (-2.7, 2.2), (-2.1, 2.25), (-2.1, 1.42))], "framed", bev=0.08)
    m.hull([(x, y, z) for x in (-1.12, -0.36) for y, z in ((-0.3, 1.6), (1.15, 1.6), (1.2, 2.1), (0.75, 2.85), (-0.3, 2.85))], P, bev=0.05)
    m.quad((-0.4, 1.23, 1.7), (-1.08, 1.23, 1.7), (-1.08, 0.82, 2.78), (-0.4, 0.82, 2.78), "blue", "glass", panes=17)
    m.quad((-1.13, 0.95, 1.95), (-1.13, -0.2, 1.95), (-1.13, -0.2, 2.75), (-1.13, 0.7, 2.75), "blue", "glass", panes=17)
    for s in (-1, 1):
        m.box(s * 0.42, -0.6, 1.9, 0.1, 0.9, 0.75, "framed")
    m.part("boom", (0, -0.75, 2.45))
    m.box(0, 2.0, 2.2, 0.56, 5.8, 0.62, P, bottom=True).tube((-0.5, -0.75, 2.45), (0.5, -0.75, 2.45), 0.12, "steell", seg=12).box(0, 4.86, 2.16, 0.62, 0.12, 0.7, "framed", bottom=True)
    text(m, "12 t", "x", 0.285, 1, 2.2, 2.38, 0.3, "black")
    m.part("arm", (0, -0.75, 2.45))
    m.box(0, 2.6, 2.28, 0.42, 5.4, 0.46, "steel", bottom=True).box(0, 5.4, 2.1, 0.36, 0.3, 0.66, "framed", bottom=True).tube((-0.12, 5.48, 2.1), (0.12, 5.48, 2.1), 0.2, "steell", seg=12)
    m.part("hook", (0, 0, 0))
    m.cbox(0, 0, 0.5, 0.3, 0.2, 0.42, P, 0.04).tube((0, 0, 0.5), (0, 0, 0.3), 0.04, "steel", seg=6)
    m.pipe([(0, 0, 0.32), (0.09, 0, 0.24), (0.07, 0, 0.12), (-0.04, 0, 0.1), (-0.08, 0, 0.18)], 0.035, "steel", 5)
    for a in (-1, 1):  # slings down to the load
        for b in (-1, 1):
            m.tube((0, 0, 0.14), (a * 0.5, b * 0.42, -0.86), 0.012, "cream", seg=3)
    return m


# ================================================================== loading bays ==
@model
def empty_pallet():
    m = Model("empty_pallet")
    for k in (-0.5, 0, 0.5):
        m.box(k, 0, 0, 0.1, 1.0, 0.1, "woodd")
    for i in range(6):
        m.box(0, -0.43 + i * 0.172, 0.1, 1.2, 0.13, 0.03, "wood", bottom=True)
    return m


@model
def bay_post():
    """Bollard that protects the corner of a bay."""
    m = Model("bay_post")
    m.cyl(0, 0, 0, 0.11, 1.05, "yellow", seg=10).cyl(0, 0, 0.4, 0.113, 0.16, "black", seg=10).cyl(0, 0, 0.78, 0.113, 0.16, "black", seg=10).cyl(0, 0, 0, 0.2, 0.04, "steel", seg=10)
    return m


# ---- the open ways from a bay into the house. Along y, the game sets them one behind the other ----
@model
def way_roll():
    """0.9 m of a driven roller way, the pallets ride 0.6 m high."""
    m = Model("way_roll")
    for s in (-1, 1):
        m.box(s * 0.66, 0, 0.44, 0.07, 0.9, 0.15, "signal", bottom=True).box(s * 0.66, 0, 0, 0.08, 0.08, 0.44, "framed").box(s * 0.66, 0, 0, 0.18, 0.18, 0.02, "framed")
        m.box(s * 0.705, 0, 0.6, 0.025, 0.9, 0.05, "warn", bottom=True)
    m.box(0, 0, 0.3, 1.26, 0.06, 0.07, "framed", bottom=True).box(0.3, 0, 0.36, 0.2, 0.9, 0.1, "grey", bottom=True)
    for i in range(5):
        m.tube((-0.62, -0.36 + i * 0.18, 0.563), (0.62, -0.36 + i * 0.18, 0.563), 0.036, "steell", seg=6, caps=False)
    return m


@model
def way_turn():
    """Transfer table at a corner: chains lift the pallet and send it on sideways."""
    m = Model("way_turn")
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(a * 0.6, b * 0.6, 0, 0.1, 0.1, 0.5, "framed").box(a * 0.6, b * 0.6, 0, 0.2, 0.2, 0.02, "framed")
    m.box(0, 0, 0.42, 1.3, 1.3, 0.1, "signal", bottom=True)
    for i in range(7):
        m.tube((-0.6, -0.54 + i * 0.18, 0.563), (0.6, -0.54 + i * 0.18, 0.563), 0.036, "steell", seg=6, caps=False)
    for x in (-0.33, 0.33):
        m.box(x, 0, 0.52, 0.07, 1.24, 0.07, "framed", bottom=True)
    return m.cbox(0, 0, 0.2, 0.5, 0.36, 0.24, "grey", 0.03)


@model
def way_end():
    """The end of a way: a stop for the pallets and a post with the switch. The way comes from +y."""
    m = Model("way_end")
    for s in (-1, 1):
        m.box(s * 0.55, -0.03, 0.4, 0.09, 0.07, 0.34, "warn", bottom=True)
    m.box(0.86, 0.1, 0, 0.07, 0.07, 1.15, "framed").cbox(0.86, 0.1, 1.15, 0.2, 0.14, 0.28, "yellow", 0.02)
    m.tube((0.86, 0.02, 1.3), (0.86, 0.0, 1.3), 0.04, "red", seg=8).tube((0.86, 0.1, 1.43), (0.86, 0.1, 1.55), 0.035, "orange", seg=8, mat="hot")
    return m


@model
def way_gate():
    """Opening in a wall for a roller way, 1.5 m wide. The wall runs through the origin, a strip curtain hangs on both sides."""
    m = Model("way_gate")
    z1 = 2.75
    for s in (-1, 1):
        m.box(s * 0.86, 0, 0, 0.16, 0.5, z1, "yellow", bottom=True)
        for k in range(4):
            for f in (-1, 1):
                m.box(s * 0.86, f * 0.253, 0.35 + k * 0.6, 0.162, 0.01, 0.26, "black")
    m.box(0, 0, z1 - 0.22, 1.88, 0.54, 0.26, "framed", bottom=True)
    for f in (-1, 1):
        m.box(0, f * 0.2, 0, 1.56, 0.03, 0.4, "black")
        for i in range(11):
            m.box(-0.7 + 0.14 * i, f * (0.2 + (i % 2) * 0.012), 0.66, 0.145, 0.008, z1 - 0.86, "black" if i % 5 else "yellow")
    return m


@model
def way_plate():
    """0.9 m of the steel way on which the platforms with guns drive, flat on the ground."""
    m = Model("way_plate")
    m.box(0, 0, 0, 2.7, 0.9, 0.03, "steel")
    for s in (-1, 1):
        m.box(s * 1.42, 0, 0, 0.12, 0.9, 0.05, "warn").box(s * 1.0, 0, 0.03, 0.08, 0.9, 0.012, "framed", bottom=True)
    return m


@model
def bay_rope():
    """One metre of crane rope hanging down from the origin."""
    m = Model("bay_rope")
    for s in (-0.07, 0.07):
        m.tube((s, 0, -1), (s, 0, 0), 0.014, "black", seg=4, caps=False)
    return m


@model
def bay_light():
    """Lamp and mirror on an arm beside the gate."""
    m = Model("bay_light")
    m.tube((0, 0, 3.6), (0, -0.7, 3.75), 0.04, "framed", seg=6).cbox(0, -0.75, 3.66, 0.34, 0.26, 0.14, "framed", 0.03)
    m.lampbox(0, -0.75, 3.64, 0.26, 0.18, 0.02)
    return m


@model
def section_sign():
    """Board at the entrance of a section; the game writes the name on it."""
    m = Model("section_sign")
    for s in (-1, 1):
        m.tube((s * 1.35, 0, 0), (s * 1.35, 0, 2.5), 0.05, "galv", seg=8).cyl(s * 1.35, 0, 0, 0.16, 0.08, "conc", seg=8)
    m.cbox(0, 0, 1.35, 3.0, 0.07, 1.1, "framed", 0.02).box(0, -0.04, 1.4, 2.9, 0.012, 1.0, "dark")
    return m
