"""Vehicles that move goods inside the plant, and what stands in a loading bay. Generic designs, not copies of real types.

A vehicle faces +Y and its origin is the fixed axle on the ground, the point that follows the lane (Fleet.TYPES in the game).
Parts the game moves: body, steer (one steered wheel with its hub at the origin of the part), rail (the outer mast, its
origin is the joint it tilts around), mast (the inner mast), forks (the carriage, forks at floor height), boom and arm (telehandler and crane), hook. Moving parts have their origin in
the joint. Wheels that only roll are part of the body and turn in the shader.
"""
import math

from buildings import text
from kit import Model

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


def _steer(m, r, w, hub, lugs=0):
    """A single steered wheel around the origin of its part, the game places one left and one right."""
    m.part("steer")
    m.wheel(0.0001, 0, 0, r, w, hub=hub, lugs=lugs)
    m.spinning(None, 0)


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
    m.hull([(x + a, y + b, z + h) for a, b, h in ((-0.2, -0.16, 0.02), (0.2, -0.16, 0.02), (-0.17, 0.08, 0.02), (0.17, 0.08, 0.02), (-0.23, -0.2, 0.48), (0.23, -0.2, 0.48), (-0.2, 0.04, 0.46), (0.2, 0.04, 0.46))], "hivis", bev=0.04)
    m.ball(x, y - 0.06, z + 0.66, 0.115, "skin", 10, 6, 1.15).ball(x, y - 0.06, z + 0.7, 0.14, "frame", 10, 6, 0.9, half=True)
    for s in (-1, 1):
        m.tube((x + s * 0.11, y, z + 0.06), (x + s * 0.13, y + 0.4, z + 0.08), 0.085, "denim", 0.07, 6).tube((x + s * 0.13, y + 0.4, z + 0.08), (x + s * 0.12, y + 0.46, z - 0.3), 0.065, "denim", 0.05, 6)
        m.tube((x + s * 0.24, y - 0.1, z + 0.42), (x + s * 0.2, y + 0.16, z + 0.24), 0.055, "hivis", 0.045, 6).tube((x + s * 0.2, y + 0.16, z + 0.24), (x + s * 0.08, y + 0.36, z + 0.34), 0.045, "skin", 0.035, 6)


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
    """Three-wheel-like compact electric truck, 2.5 t."""
    m = Model("fork_electric")
    P = "orange"
    m.cbox(0, -0.5, 0.2, 1.06, 1.35, 0.42, P, 0.05).hull([(a * 0.53, y, z) for a in (-1, 1) for y, z in ((-1.62, 0.28), (-1.74, 0.45), (-1.74, 0.85), (-1.5, 1.12), (-0.95, 1.12), (-0.95, 0.25), (-1.3, 0.22))], "framed", bev=0.08)
    m.cbox(0, -0.72, 0.6, 0.98, 0.62, 0.5, P, 0.05).box(0, 0.02, 0.28, 0.9, 0.5, 0.05, "rubber").hull([(a * 0.46, y, z) for a in (-1, 1) for y, z in ((0.2, 0.3), (0.34, 0.3), (0.3, 1.02), (0.16, 1.0))], P, bev=0.04)
    m.box(0, -1.745, 0.5, 0.6, 0.02, 0.22, "warn").box(0, -0.4, 0.45, 1.075, 0.5, 0.12, "cream")
    for s in (-1, 1):
        m.wheel(s * 0.5, 0, 0.27, 0.27, 0.2, hub="cream").spinning(None, 0)
        m.hull([(s * x, y, z) for x in (0.4, 0.6) for y, z in ((-0.36, 0.42), (-0.28, 0.58), (0.28, 0.58), (0.36, 0.42), (0.28, 0.6), (-0.28, 0.6))], "framed")
    _seat(m, 0, -0.72, 1.08)
    _driver(m, 0, -0.66, 1.18)
    _wheelhouse(m, 0, -0.2, 1.32)
    _guard(m, 0.52, -1.28, 0.3, 1.0, 2.06)
    _lights(m, 0.44, 0.3, 1.5, (0.4, -1.7, 0.98))
    m.tube((0, -1.0, 2.06), (0, -1.0, 2.16), 0.05, "orange", seg=8, mat="hot")
    _mast(m, 0.5, 0.33, 1.95)
    _forks(m, 0.5, 0.46, 1.12, 0.24, rack=0.9)
    _steer(m, 0.21, 0.16, "cream")
    return m


@model
def fork_diesel():
    """Counterbalanced truck with a cab, 5 t."""
    m = Model("fork_diesel")
    P = "yellow"
    m.cbox(0, -0.75, 0.32, 1.3, 2.1, 0.5, P, 0.06)
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((0.74, -2.5, 0.36), (0.76, -2.66, 0.6), (0.76, -2.68, 1.1), (0.72, -2.45, 1.42), (0.7, -1.75, 1.36), (0.76, -1.75, 0.34))], "framed", bev=0.1)
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((0.66, -2.15, 0.8), (0.66, -0.95, 0.8), (0.64, -2.1, 1.4), (0.62, -0.95, 1.34))], P, bev=0.05)
    for i in range(6):
        m.box(0, -2.672 + abs(i - 2.5) * 0.004, 0.62 + i * 0.075, 0.8, 0.02, 0.03, "black")
    m.box(0, 0.1, 0.5, 1.2, 0.9, 0.05, "rubber").hull([(a * 0.6, y, z) for a in (-1, 1) for y, z in ((0.42, 0.5), (0.58, 0.5), (0.52, 1.26), (0.34, 1.22))], P, bev=0.05)
    for s in (-1, 1):
        m.wheel(s * 0.63, 0, 0.42, 0.42, 0.34, hub="cream", lugs=14).spinning(None, 0)
        m.hull([(s * x, y, z) for x in (0.46, 0.82) for y, z in ((-0.56, 0.6), (-0.4, 0.9), (0.4, 0.9), (0.56, 0.6), (0.4, 0.93), (-0.4, 0.93))], P)
        m.box(s * 0.74, -0.75, 0.36, 0.2, 0.42, 0.05, "grilled", bottom=True).box(s * 0.665, -1.5, 0.95, 0.02, 0.9, 0.18, "framed")
    m.tube((0.5, -2.2, 1.35), (0.5, -2.2, 2.0), 0.05, "steel", seg=8).tube((0.5, -2.2, 1.95), (0.5, -2.32, 2.08), 0.05, "steel", seg=8)
    _seat(m, 0, -0.85, 1.36)
    _driver(m, 0, -0.78, 1.46)
    _wheelhouse(m, 0, -0.28, 1.62)
    _guard(m, 0.64, -1.5, 0.5, 1.28, 2.38, r=0.042, bars=6)
    m.quad((0.6, 0.36, 1.32), (-0.6, 0.36, 1.32), (-0.58, 0.24, 2.3), (0.58, 0.24, 2.3), "blue", "glass", panes=17)
    _lights(m, 0.56, 0.5, 1.6, (0.6, -2.6, 1.22))
    m.tube((-0.3, -1.3, 2.38), (-0.3, -1.3, 2.5), 0.06, "orange", seg=8, mat="hot")
    _mast(m, 0.74, 0.46, 2.3)
    _forks(m, 0.74, 0.72, 1.2, 0.36, rack=1.0)
    _steer(m, 0.34, 0.28, "cream", 12)
    return m


@model
def fork_heavy():
    """16 t truck for castings and guns."""
    m = Model("fork_heavy")
    P = "yellow"
    m.cbox(0, -1.6, 0.55, 1.7, 3.6, 0.6, P, 0.08)
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((1.16, -3.85, 0.5), (1.2, -4.06, 0.8), (1.2, -4.08, 1.55), (1.12, -3.8, 2.0), (1.1, -2.75, 1.95), (1.2, -2.75, 0.5))], "framed", bev=0.14)
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((0.95, -3.3, 1.1), (0.95, -1.7, 1.1), (0.92, -3.25, 2.02), (0.9, -1.7, 1.9))], P, bev=0.07)
    for s in (-1, 1):
        for k in range(6):
            m.box(s * 0.955, -2.9 + k * 0.17, 1.35, 0.02, 0.06, 0.42, "black")
        for x in (0.72, 1.06):
            m.wheel(s * x, 0, 0.62, 0.62, 0.32, hub="cream", lugs=16)
        m.spinning(None, 0)
        m.hull([(s * x, y, z) for x in (0.5, 1.24) for y, z in ((-0.8, 0.9), (-0.55, 1.3), (0.55, 1.3), (0.8, 0.9), (0.55, 1.34), (-0.55, 1.34))], P)
        m.box(s * 1.08, -1.2, 0.5, 0.3, 0.6, 0.05, "grilled", bottom=True).box(s * 1.06, -1.2, 0.85, 0.3, 0.6, 0.05, "grilled", bottom=True)
        m.tube((s * 0.5, 0.72, 2.1), (s * 0.42, -0.5, 1.5), 0.07, "steell", seg=8)
    # cab
    m.cbox(0, -0.95, 1.5, 1.34, 1.3, 0.5, P, 0.05).box(0, -0.95, 2.98, 1.36, 1.36, 0.08, "framed", bottom=True)
    for a in (-0.65, 0.65):
        for b in (-1.56, -0.34):
            m.box(a, b, 1.98, 0.08, 0.08, 1.02, "framed")
    for q, n in ((((0.62, -0.3, 2.02), (-0.62, -0.3, 2.02), (-0.62, -0.3, 2.96), (0.62, -0.3, 2.96)), 17), (((-0.62, -1.6, 2.02), (0.62, -1.6, 2.02), (0.62, -1.6, 2.96), (-0.62, -1.6, 2.96)), 17)):
        m.quad(*q, "blue", "glass", panes=n)
    for s in (-1, 1):
        q = [(s * 0.69, -1.54, 2.02), (s * 0.69, -0.36, 2.02), (s * 0.69, -0.36, 2.96), (s * 0.69, -1.54, 2.96)]
        m.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "blue", "glass", panes=17)
    _lights(m, 0.9, 0.55, 2.2, (0.95, -4.06, 1.7))
    m.tube((-0.7, -2.2, 1.9), (-0.7, -2.2, 2.9), 0.08, "steel", seg=8).tube((0.4, -1.3, 3.06), (0.4, -1.3, 3.2), 0.07, "orange", seg=8, mat="hot")
    _mast(m, 1.12, 0.72, 3.0)
    _forks(m, 1.12, 1.16, 1.88, 0.58, z=0.06, rack=1.1)
    _steer(m, 0.55, 0.36, "cream", 14)
    return m


@model
def telehandler():
    """Boom truck: the boom turns around a joint at the back, the arm slides out of it, the forks stay level."""
    m = Model("telehandler")
    P = "8a3a2c"
    m.cbox(0, -0.62, 0.5, 1.0, 3.3, 0.45, "framed", 0.06)
    m.hull([(x, y, z) for x in (0.2, 1.1) for y, z in ((-2.1, 0.62), (0.75, 0.62), (0.75, 1.0), (0.3, 1.2), (-2.05, 1.28))], P, bev=0.06)
    m.hull([(x, y, z) for x in (-1.1, 1.1) for y, z in ((-2.32, 0.6), (-2.34, 1.05), (-1.9, 1.1), (-1.9, 0.55))], P, bev=0.08)
    for k in range(7):
        m.box(1.105, -1.6 + k * 0.2, 0.82, 0.02, 0.07, 0.28, "black")
    # cab on the left
    m.hull([(x, y, z) for x in (-1.12, -0.28) for y, z in ((-1.3, 0.6), (0.65, 0.6), (0.72, 1.2), (-1.35, 1.2))], P, bev=0.05)
    for a in (-1.08, -0.32):
        m.tube((a, -1.3, 1.2), (a, -1.1, 2.34), 0.04, "framed", seg=5).tube((a, 0.7, 1.2), (a, 0.3, 2.34), 0.04, "framed", seg=5)
    m.cbox(-0.7, -0.4, 2.32, 0.86, 1.55, 0.09, "framed", 0.03)
    m.quad((-0.32, 0.68, 1.22), (-1.08, 0.68, 1.22), (-1.08, 0.3, 2.3), (-0.32, 0.3, 2.3), "blue", "glass", panes=17)
    m.quad((-1.105, 0.62, 1.22), (-1.105, -1.25, 1.22), (-1.105, -1.08, 2.3), (-1.105, 0.28, 2.3), "blue", "glass", panes=33)
    m.quad((-1.08, -1.3, 1.22), (-0.32, -1.3, 1.22), (-0.32, -1.12, 2.3), (-1.08, -1.12, 2.3), "blue", "glass", panes=17)
    _seat(m, -0.7, -0.7, 1.15)
    _driver(m, -0.7, -0.62, 1.25)
    _wheelhouse(m, -0.7, -0.08, 1.45)
    for s in (-1, 1):
        m.wheel(s * 0.94, 0, 0.56, 0.56, 0.4, hub="cream", lugs=18).spinning(None, 0)
        for y in (0, -1.4 - 0.0):
            m.box(s * 0.94, y, 1.16, 0.42, 1.0, 0.04, "black", bottom=True)
        m.box(s * 0.12, -2.0, 0.9, 0.06, 0.5, 0.95, "framed")
    _lights(m, 0.9, 0.78, 1.0, (0.95, -2.34, 0.95))
    m.tube((-0.7, -0.9, 2.4), (-0.7, -0.9, 2.52), 0.06, "orange", seg=8, mat="hot")
    # joint at (0, -1.95, 1.75); the boom lies a little down to the front
    J = (0.0, -1.95, 1.72)
    m.part("boom", J)
    m.box(0, -0.55, 1.52, 0.34, 3.0, 0.4, P, bottom=True).tube((-0.26, J[1], J[2]), (0.26, J[1], J[2]), 0.13, "steell", seg=12)
    m.box(0, 0.93, 1.49, 0.38, 0.1, 0.46, "framed", bottom=True)
    m.part("arm", J)
    m.box(0, 0.1, 1.57, 0.25, 2.5, 0.3, "steel", bottom=True).box(0, 1.4, 1.2, 0.2, 0.18, 0.62, "steel", bottom=True)
    _forks(m, 2.3 - 0.0, 0.6, 1.18, 0.3, z=0.06, rack=0.8)
    for s in (-1, 1):  # carriage bracket up to the arm
        m.box(s * 0.12, 2.2, 0.4, 0.06, 0.24, 0.55, "framed", bottom=True)
        m.hull([(s * x, y, z) for x in (0.12, 0.2) for y, z in ((1.32, 1.18), (1.32, 1.42), (1.52, 1.44), (2.24, 0.98), (2.24, 0.6), (2.12, 0.6))], "framed")
    m.tube((-0.24, 1.42, 1.31), (0.24, 1.42, 1.31), 0.05, "steell", seg=8).tube((0, 1.45, 1.66), (0, 2.2, 0.92), 0.045, "steell", seg=8)
    m.box(0, 2.2, 0.62, 0.4, 0.1, 0.36, "framed", bottom=True)
    _steer(m, 0.56, 0.4, "cream", 18)
    return m


@model
def tugger():
    """Tow tractor."""
    m = Model("tugger")
    P = "signal"
    m.cbox(0, 0.15, 0.2, 1.1, 1.8, 0.35, P, 0.06)
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((0.56, 0.75, 0.22), (0.54, 1.68, 0.24), (0.52, 1.7, 0.6), (0.52, 1.5, 0.86), (0.56, 0.75, 0.95))], P, bev=0.07)
    m.hull([(a * x, y, z) for a in (-1, 1) for x, y, z in ((0.56, -0.6, 0.24), (0.56, 0.1, 0.5), (0.55, -0.62, 0.8), (0.55, 0.05, 0.8))], "framed", bev=0.05)
    m.box(0, 0.45, 0.36, 1.0, 0.55, 0.05, "rubber").box(0, 1.71, 0.3, 1.0, 0.05, 0.14, "black").box(0, 1.69, 0.5, 0.5, 0.02, 0.18, "grilled")
    for s in (-1, 1):
        m.wheel(s * 0.52, 0, 0.27, 0.27, 0.2, hub="cream").spinning(None, 0)
        m.box(s * 0.53, 0, 0.58, 0.24, 0.66, 0.04, "framed", bottom=True)
    _seat(m, 0, -0.12, 0.8)
    _driver(m, 0, -0.06, 0.9)
    _wheelhouse(m, 0, 0.42, 1.08)
    _lights(m, 0.38, 1.66, 0.62, (0.46, -0.63, 0.62))
    m.box(0, -0.66, 0.28, 0.3, 0.1, 0.12, "steel", bottom=True).tube((0, -0.62, 0.2), (0, -0.62, 0.5), 0.03, "steell", seg=6)
    m.tube((-0.45, -0.5, 0.8), (-0.45, -0.5, 1.75), 0.02, "framed", seg=5).tube((-0.45, -0.5, 1.75), (-0.45, -0.5, 1.87), 0.05, "orange", seg=8, mat="hot")
    _steer(m, 0.24, 0.16, "cream")
    return m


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
    """Flatbed with stakes. Origin between the rear axles."""
    from vehicles import _cab
    m = Model("yard_truck")
    dy = 2.0
    old = m.push(0, 1.35, 0, 0)
    _cab(m, "cream")
    m.pop(old)
    for s in (-1, 1):
        m.box(s * 0.42, 1.55, 0.66, 0.12, 7.3, 0.24, "framed", bottom=True)
        for y in (-0.65, 0.65):
            m.wheel(s * 0.94, y, 0.5, 0.5, 0.46, hub="grey", lugs=14)
        m.spinning(None, 0)
        m.box(s * 0.95, -1.3, 0.4, 0.5, 0.03, 0.5, "rubber").box(s * 0.85, -2.08, 0.72, 0.36, 0.05, 0.12, "warn")
        m.box(s * 0.95, 4.3, 1.02, 0.4, 1.15, 0.04, "black", bottom=True)
        m.cbox(s * 0.95, 2.0, 0.5, 0.42, 1.2, 0.45, "framed", 0.05)
    m.tube((-0.9, 0.65, 0.5), (0.9, 0.65, 0.5), 0.07, "framed", seg=8).tube((-0.9, -0.65, 0.5), (0.9, -0.65, 0.5), 0.07, "framed", seg=8)
    m.box(0, 0.6, 0.98, 2.46, 5.4, 0.1, "woodd", bottom=True)
    for s in (-1, 1):
        m.box(s * 1.22, 0.6, 0.94, 0.06, 5.44, 0.17, "framed", bottom=True)
        for k in range(5):
            m.box(s * 1.2, -1.9 + k * 1.25, 1.1, 0.06, 0.08, 0.34, "framed")
    for k in range(7):
        m.box(-1.08 + k * 0.36, 3.28, 1.06, 0.06, 0.05, 0.95, "framed")
    m.box(0, 3.28, 1.98, 2.4, 0.06, 0.07, "framed", bottom=True).box(0, 3.28, 1.5, 2.3, 0.05, 0.05, "framed", bottom=True).box(0, -2.1, 0.55, 2.2, 0.07, 0.13, "framed", bottom=True)
    _steer(m, 0.5, 0.34, "grey", 14)
    return m


@model
def lorry():
    """The road truck of the depot with steered front wheels."""
    from vehicles import truck
    m = Model("lorry")
    m.skip = 2
    truck(m)
    _steer(m, 0.52, 0.34, "grey", 16)
    return m


@model
def yard_crane():
    """Mobile crane that stands on its outriggers beside a truck bay. The house turns around the origin."""
    from vehicles import _cab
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


@model
def bay_rollers():
    """Roller platform at the wall, pallets slide from it onto trailers."""
    m = Model("bay_rollers")
    for s in (-1, 1):
        m.box(0, s * 0.56, 0.3, 2.7, 0.07, 0.14, "signal", bottom=True)
        for x in (-1.2, 0, 1.2):
            m.box(x, s * 0.56, 0, 0.09, 0.09, 0.3, "framed").box(x, s * 0.56, 0, 0.2, 0.16, 0.02, "framed")
    for i in range(15):
        m.tube((-1.26 + i * 0.18, -0.52, 0.41), (-1.26 + i * 0.18, 0.52, 0.41), 0.035, "steell", seg=6, caps=False)
    return m


@model
def bay_table():
    """Roller table under a hatch at fork height. The wall is at y = 0, the table stands before it, open to the forks."""
    m = Model("bay_table")
    for s in (-1, 1):
        m.box(s * 0.68, -0.72, 0.46, 0.07, 1.5, 0.15, "signal", bottom=True)
        for y in (-0.15, -1.35):
            m.box(s * 0.68, y, 0, 0.09, 0.09, 0.46, "framed").box(s * 0.68, y, 0, 0.2, 0.2, 0.02, "framed")
        m.box(s * 0.68, -1.49, 0.36, 0.1, 0.05, 0.3, "warn")
    for i in range(8):
        m.tube((-0.64, -0.1 - i * 0.18, 0.555), (0.64, -0.1 - i * 0.18, 0.555), 0.035, "steell", seg=6, caps=False)
    return m


@model
def bay_hatch():
    """Opening in the wall with a strip curtain, 1.5 m wide and 2 m high, and the dark box behind it. The wall is at y = 0."""
    m = Model("bay_hatch")
    z0 = 0.42
    for s in (-1, 1):
        m.box(s * 0.82, -0.06, 0, 0.14, 0.24, z0 + 2.1, "yellow", bottom=True)
        for k in range(4):
            m.box(s * 0.82, -0.183, 0.35 + k * 0.6, 0.142, 0.01, 0.26, "black")
        m.box(s * 0.8, 0.66, z0, 0.06, 1.3, 2.05, "grey")
    m.box(0, -0.06, z0 + 2.0, 1.78, 0.3, 0.26, "framed", bottom=True).box(0, 0.66, z0 + 2.02, 1.66, 1.36, 0.06, "grey").box(0, 1.3, z0, 1.66, 0.06, 2.05, "grey")
    m.box(0, 0.6, z0 - 0.06, 1.66, 1.4, 0.06, "framed").box(0, -0.02, 0, 1.5, 0.14, z0 - 0.06, "warn")
    n = 11
    for i in range(n):
        x = -0.7 + 1.4 * i / (n - 1)
        m.box(x, 0.02 + (i % 2) * 0.012, z0 + 0.05, 0.145, 0.008, 1.96, "black" if i % 5 else "yellow")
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
    m.cbox(0, 0, 1.35, 3.0, 0.07, 1.1, "framed", 0.02).box(0, -0.04, 1.4, 2.9, 0.012, 1.0, "frame")
    return m
