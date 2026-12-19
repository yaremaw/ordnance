"""The railway: rolling stock, the goods station with its helpers, and what stands beside the track.

Rolling stock is made after the types of the Soviet Railways and faces +Y, rail head at z = 0, gauge 1520 mm. Parts:
  body            frame and superstructure, sways on its springs
  bogie_a/b       front and rear, follow the curve, their wheels turn with the way (see kit_core.spinning)
  door_a/b        leaves of the covered wagon on the side of the platform, slide apart along Y
  load            coal in the gondola
Length over the couplers: scripts/data/rails.gd LENGTH.
Buildings back on to the loading siding: its middle runs SIDING metres beyond the back edge.
"""
import math

from mathutils import Vector

from buildings import tank_v, text
from halls import coil, ibeams, mast, plates
from interior import frame, shelves, slots, walls
from kit import Model
from kit_core import C
from stroy import (arches, block, board, canopy, car, crown, entrance, gates, grow, hipped, lantern,
                   pilasters, ribbon, shells, slate, wins)

REG = {}
SIDING = 3.0     # from the back edge of a building to the middle of the loading siding, as Rails.EDGE
GAUGE = 0.795    # from the middle of the track to the middle of a rail head
PI = math.pi

for _n, _c in {"locog": ("45604a", "plain"), "locod": ("33473a", "plain"), "locoy": ("b98f34", "plain"), "locor": ("8a3327", "plain"), "under": ("3b3a38", "plain"),
               "boxr": ("7b4536", "plain"), "boxrd": ("6a3a2e", "plain"), "gond": ("5d4a42", "rust"), "gonp": ("6e5a50", "plain"), "oil": ("a39a7e", "plain"), "flat": ("54504a", "plain"),
               "coal": ("232221", "ballast"), "plka": ("7a6850", "wood"), "plkb": ("6e5e4a", "wood"), "plkc": ("837157", "wood"), "railr": ("6e4b3a", "rust"), "railh": ("b9b9b4", "metal"), "creo": ("4a3f36", "wood"), "sleeper": ("827d71", "conc")}.items():
    C.setdefault(_n, _c)


def model(fn):
    REG[fn.__name__] = fn
    return fn


# =================================================================== running gear ==
def wheelset(m, y, k, r, x=GAUGE):
    """Two wheels on an axle at y, k metres from the middle of their bogie."""
    m.spinning(k, r)
    m.tube((-x, y, r), (x, y, r), 0.085, "steel", seg=8, caps=False)
    for s in (-1, 1):
        m.tube((s * (x - 0.065), y, r), (s * (x + 0.07), y, r), r, "steell", seg=18, caps=False)
        m.tube((s * (x - 0.095), y, r), (s * (x - 0.065), y, r), r + 0.03, "steel", seg=18)
        m._face([(s * (x + 0.07), y + s * math.cos(2 * PI * i / 18) * r, r + math.sin(2 * PI * i / 18) * r) for i in range(18)], "railr")
        m.tube((s * (x + 0.07), y, r), (s * (x + 0.16), y, r), 0.17, "under", 0.13, seg=8)
        for a in range(3):   # dirt and chalk marks on the disc, so that it is seen turning
            t = a * 2 * PI / 3
            c, d = Vector((s * (x + 0.075), y, r)), Vector((0, math.cos(t), math.sin(t)))
            e = Vector((0, -d.z, d.y)) * 0.05
            q = [c + d * 0.2 - e, c + d * r * 0.8 - e * 1.6, c + d * r * 0.8 + e * 1.6, c + d * 0.2 + e]
            m._face(q if s > 0 else q[::-1], "under" if a else "frame")
    return m.spinning(None, 0)


def bogie(m, name, y, r=0.475, base=1.85):
    """Freight bogie 18-100: two cast side frames on roller bearings, seven springs a side and the bolster."""
    m.part("bogie_" + name, (0, y, 0))
    d = base / 2
    for k in (-d, d):
        wheelset(m, y + k, k, r)
    for s in (-1, 1):
        x0, x1 = s * 0.98, s * 1.14
        for k in (-d, d):   # the arch over the bearing
            q = 1 if k > 0 else -1
            m.hull([(x, y + k + q * a, z) for x in (x0, x1) for a, z in ((-0.2, 0.7), (0.3, 0.62), (0.3, 0.72), (-0.2, 0.86))], "under")
            m.hull([(x, y + k + q * a, z) for x in (x0, x1) for a, z in ((-0.2, 0.7), (-0.2, 0.86), (-0.62, 0.92), (-0.62, 0.76))], "under")
            m.hull([(x, y + k + q * a, z) for x in (x0, x1) for a, z in ((-0.16, 0.74), (-0.3, 0.74), (-0.66, 0.24), (-0.52, 0.2))], "under")
            m.cbox((x0 + x1) / 2, y + k, r - 0.14, 0.24, 0.3, 0.3, "under", 0.05)
            m.tube((s * 1.12, y + k, r), (s * 1.2, y + k, r), 0.11, "steel", seg=12)
        m.cbox((x0 + x1) / 2, y, 0.16, 0.2, 0.74, 0.1, "under", 0.02).cbox((x0 + x1) / 2, y, 0.78, 0.18, 0.7, 0.14, "under", 0.02)
        for k in (-0.2, 0, 0.2):
            for j in range(3):   # coils
                m.tube((s * 1.08, y + k, 0.27 + j * 0.115), (s * 1.08, y + k, 0.35 + j * 0.115), 0.09, "rust", 0.075, seg=7, caps=False)
        for k in (-1, 1):   # shoes and their hangers
            m.hull([(s * (GAUGE + a), y + k * b, z) for a in (-0.05, 0.05) for b, z in ((d - r - 0.02, r - 0.16), (d - r - 0.08, r - 0.16), (d - r + 0.02, r + 0.16), (d - r - 0.06, r + 0.16))], "rust")
    m.cbox(0, y, 0.5, 2.3, 0.44, 0.28, "under", 0.05)
    for k in (-0.34, 0.34):
        m.tube((-0.78, y + k, r - 0.08), (0.78, y + k, r - 0.08), 0.035, "under", seg=5)
    m.cyl(0, y, 0.78, 0.19, 0.12, "steel", seg=12)
    return m.part("body")


def coupler(m, l, z=1.06):
    """Automatic coupler SA-3 and the air hose at both ends. l: half the length over the couplers."""
    for s in (-1, 1):
        o = m.push(0, s * l, 0, 0 if s > 0 else 180)
        m.cbox(0, -0.46, z - 0.1, 0.19, 0.7, 0.2, "steel", 0.03)
        m.hull([(x, y, z + h) for h in (-0.15, 0.15) for x, y in ((-0.2, -0.3), (0.15, -0.3), (0.2, -0.12), (0.02, -0.08), (-0.2, 0.06))], "steel", bev=0.02)
        m.hull([(x, y, z + h) for h in (-0.15, 0.15) for x, y in ((0.13, -0.26), (0.24, -0.2), (0.25, 0.02), (0.19, 0.04))], "steel", bev=0.02)
        m.box(0, -0.72, z - 0.2, 0.46, 0.1, 0.4, "under", bottom=True)
        m.pipe([(0.42, -0.62, z - 0.16), (0.42, -0.4, z - 0.3), (0.34, -0.16, z - 0.5), (0.2, 0.0, z - 0.54)], 0.028, "black", 6)
        m.tube((0.42, -0.74, z - 0.16), (0.42, -0.62, z - 0.16), 0.04, "locor", seg=6)
        m.tube((-0.24, -0.76, z + 0.18), (-0.9, -0.76, z + 0.12), 0.016, "steel", seg=4)
        m.pop(o)
    return m


def brakes(m, x=-0.5, y=0.9, z=0.72):
    """Air tank, distributor and brake cylinder with its rods below the floor."""
    m.tube((x, y - 0.6, z), (x, y + 0.6, z), 0.2, "under", seg=12).tube((x + 0.95, y - 1.4, z), (x + 0.95, y - 0.85, z), 0.19, "under", seg=12)
    m.cbox(x + 0.9, y + 0.1, z - 0.16, 0.34, 0.4, 0.3, "steel", 0.04)
    m.tube((x + 0.95, y - 0.85, z), (x + 0.5, y + 2.6, z - 0.14), 0.025, "steel", seg=4).tube((x + 0.95, y - 1.4, z), (x + 0.5, y - 4.4, z - 0.14), 0.025, "steel", seg=4)
    return m.tube((0.16, -5.6, z + 0.12), (0.16, 5.6, z + 0.12), 0.03, "under", seg=5)


def stirrup(m, x, y, s, z=1.1):
    """Step of round iron below a corner."""
    for k in (-0.2, 0.2):
        m.tube((x, y + k, z), (x + s * 0.03, y + k, z - 0.62), 0.016, "steel", seg=4)
    return m.box(x + s * 0.04, y, z - 0.64, 0.14, 0.42, 0.03, "steel", bottom=True)


# ======================================================================= diesel ==
@model
def locomotive():
    """Shunting and goods diesel TEM2: 120 t, 883 kW, six driven axles, 100 km/h."""
    m = Model("locomotive")
    r = 0.525
    for n, y in (("a", 4.3), ("b", -4.3)):
        m.part("bogie_" + n, (0, y, 0))
        for k in (-2.1, 0, 2.1):
            wheelset(m, y + k, k, r)
            for s in (-1, 1):
                m.cbox(s * 1.06, y + k, r - 0.2, 0.26, 0.42, 0.42, "under", 0.05).tube((s * 1.18, y + k, r), (s * 1.24, y + k, r), 0.13, "steel", seg=12)
                m.box(s * 1.06, y + k - 0.27, 0.22, 0.2, 0.07, 0.6, "under").box(s * 1.06, y + k + 0.27, 0.22, 0.2, 0.07, 0.6, "under")
        for s in (-1, 1):
            m.cbox(s * 1.06, y, 0.74, 0.2, 5.5, 0.24, "under", 0.04)
            for k in (-1.05, 1.05):   # leaf springs and their coils
                for j in range(4):
                    m.box(s * 1.08, y + k, 0.52 + j * 0.045, 0.12, 1.1 - j * 0.2, 0.035, "rust", bottom=True)
                for q in (-0.62, 0.62):
                    m.tube((s * 1.08, y + k + q, 0.36), (s * 1.08, y + k + q, 0.72), 0.075, "rust", seg=8)
            for k in (-1.5, 0.7):
                m.tube((s * 1.2, y + k, 0.86), (s * 1.2, y + k + 0.5, 0.86), 0.11, "under", seg=10)
            for q in (-1, 1):   # sand pipes
                m.pipe([(s * 1.0, y + q * 2.85, 0.95), (s * 0.95, y + q * 2.8, 0.4), (s * 0.84, y + q * 2.66, 0.12)], 0.025, "steel", 5)
        m.box(0, y, 0.66, 1.9, 0.6, 0.3, "under", bottom=True).box(0, y + 2.6, 0.7, 2.1, 0.14, 0.24, "under", bottom=True).box(0, y - 2.6, 0.7, 2.1, 0.14, 0.24, "under", bottom=True)
    m.part("body")
    coupler(m, 8.48)
    # frame, its apron and the fuel tank between the bogies
    m.box(0, 0, 1.22, 2.9, 15.3, 0.16, "under", bottom=True, top="diamond").box(0, 0, 1.02, 1.6, 14.6, 0.2, "under", bottom=True)
    for s in (-1, 1):
        m.box(s * 1.46, 0, 1.1, 0.06, 15.3, 0.3, "locog", bottom=True).box(s * 1.495, 0, 1.2, 0.02, 15.3, 0.09, "locoy", bottom=True)
    m.hull([(s * a, b, z) for s in (-1, 1) for b in (-1.6, 1.6) for a, z in ((1.34, 1.02), (1.34, 0.5), (1.0, 0.24))], "under", bev=0.05)
    for s in (-1, 1):
        for b in (-0.9, 0, 0.9):
            m.box(s * 1.35, b, 0.46, 0.02, 0.05, 0.54, "steel")
        m.tube((s * 1.2, 1.75, 0.8), (s * 1.2, 2.2, 0.8), 0.14, "locor", seg=10)
    # buffer beams: red and white, rail guards, steps at every corner
    for s in (-1, 1):
        m.box(0, s * 7.68, 0.72, 2.9, 0.1, 0.68, "locor", bottom=True)
        for k in range(5):
            x = -1.4 + k * 0.57
            m.hull([(x + a, s * y, z) for a, z in ((0, 0.74), (0.24, 0.74), (0.5, 1.38), (0.26, 1.38)) for y in (7.7, 7.738)], "frame")
        m.hull([(x, s * y, z) for x in (-1.25, 1.25) for y, z in ((7.5, 0.7), (7.72, 0.7), (7.78, 0.16), (7.7, 0.16))], "under")
        for t in (-1, 1):
            for j in range(3):
                m.box(t * 1.3, s * 7.32, 0.34 + j * 0.32, 0.44, 0.5, 0.04, "diamond", bottom=True)
            for b in (-0.26, 0.26):
                m.box(t * 1.5, s * 7.32 + b, 0.3, 0.04, 0.04, 1.0, "steel")
            m.tube((t * 1.42, s * 7.6, 1.38), (t * 1.42, s * 7.6, 2.42), 0.022, "frame", seg=5).tube((t * 0.5, s * 7.6, 1.38), (t * 0.5, s * 7.6, 2.42), 0.022, "frame", seg=5)
            m.tube((t * 1.42, s * 7.6, 2.42), (t * 0.5, s * 7.6, 2.42), 0.022, "frame", seg=5).tube((t * 1.42, s * 7.6, 1.9), (t * 0.5, s * 7.6, 1.9), 0.018, "frame", seg=5)
            m.tube((t * 0.98, s * 7.7, 1.22), (t * 0.98, s * 7.78, 1.22), 0.1, "cream", seg=12)
    # hood of the diesel: doors with louvres, the cooler at the front with shutters and the fan on its roof
    W = 0.98
    m.cbox(0, 1.75, 1.38, W * 2, 6.7, 2.42, "locog", 0.14)
    m.hull([(s * a, b, z) for s in (-1, 1) for b in (5.0, 7.05) for a, z in ((1.12, 1.38), (1.12, 3.75), (0.92, 4.02))] + [(s * a, 7.24, z) for s in (-1, 1) for a, z in ((0.98, 1.38), (0.98, 3.6))], "locog", bev=0.06)
    for s in (-1, 1):
        m.box(s * (W + 0.005), 1.72, 2.5, 0.015, 6.5, 0.24, "locoy").box(s * 1.125, 6.02, 2.5, 0.015, 2.0, 0.24, "locoy")
        for i in range(7):
            y = -1.12 + i * 0.93
            m.box(s * (W + 0.012), y, 1.52, 0.03, 0.87, 0.94, "locog").box(s * (W + 0.012), y, 2.78, 0.03, 0.87, 0.82, "locog")
            if i in (1, 2, 4, 5):
                m.box(s * (W + 0.03), y, 2.86, 0.02, 0.66, 0.62, "grilled")
            if i in (0, 3, 6):
                m.box(s * (W + 0.03), y, 1.62, 0.02, 0.6, 0.5, "grilled")
            for z in (1.96, 3.16):
                m.box(s * (W + 0.045), y + 0.36, z, 0.03, 0.04, 0.14, "steel")
        for j in range(2):
            m.box(s * 1.135, 6.03, 1.55 + j * 1.22, 0.04, 1.75, 0.9 if j == 0 else 0.98, "grilled")
        # running board with its railing
        m.rail([(s * 1.42, -1.8, 1.38), (s * 1.42, 7.1, 1.38)], 1.02, "frame")
        for y in (0.6, 3.4, 5.4):
            m.cbox(s * 1.22, y, 1.38, 0.36, 0.7, 0.36, "locod", 0.03)
    m.quad((0.62, 7.25, 2.0), (-0.62, 7.25, 2.0), (-0.62, 7.25, 3.0), (0.62, 7.25, 3.0), "grilled")
    m.box(0, 7.26, 1.5, 1.94, 0.03, 0.3, "locor").box(0, 7.25, 3.1, 1.9, 0.02, 0.2, "locoy")
    # headlamp, number and bell of the horn
    m.tube((0, 7.0, 3.92), (0, 7.36, 3.92), 0.24, "locod", seg=18).tube((0, 7.36, 3.92), (0, 7.38, 3.92), 0.2, "cream", seg=18)
    m.lampbox(0, 7.37, 3.82, 0.2, 0.05, 0.2)
    for s in (-1, 1):
        m.lampbox(s * 0.72, 7.3, 3.2, 0.16, 0.08, 0.16)
        text(m, "ТЭМ2-1857", "y", s * 1.137, s, 6.03, 2.53, 0.14, "frame")
    m.cyl(0, 6.05, 4.0, 0.86, 0.16, "locod", seg=28).cyl(0, 6.05, 4.16, 0.78, 0.02, "grilled", seg=28)
    for a in range(6):
        m.tube((0, 6.05, 4.2), (math.cos(a * PI / 3) * 0.8, 6.05 + math.sin(a * PI / 3) * 0.8, 4.2), 0.02, "steel", seg=4)
    for y in (-0.6, 0.9, 2.4):
        m.cbox(0, y, 3.78, 1.3, 1.2, 0.1, "locod", 0.03)
    m.cbox(0.2, 3.6, 3.78, 0.5, 0.8, 0.22, "under", 0.03).box(0.2, 3.6, 4.0, 0.32, 0.6, 0.015, "black")
    m.cyl(-0.45, 3.9, 3.78, 0.2, 0.3, "under", seg=12)
    # cab: windows over both hoods, sliding windows at the sides, a vaulted roof
    Y0, Y1, Z0, Z1 = -4.5, -1.9, 1.38, 4.0
    m.cbox(0, (Y0 + Y1) / 2, Z0, 2.94, Y1 - Y0, Z1 - Z0, "locog", 0.05)
    prof = [(-1.6, 3.98), (-1.4, 4.22), (-0.95, 4.42), (-0.4, 4.52), (0.4, 4.52), (0.95, 4.42), (1.4, 4.22), (1.6, 3.98)]
    m.hull([(x, y, z) for x, z in prof for y in (Y0 - 0.22, Y1 + 0.22)] + [(x, y, 3.93) for x in (-1.6, 1.6) for y in (Y0 - 0.22, Y1 + 0.22)], "locod")
    for y, out in ((Y1, 1), (Y0, -1)):
        for s in (-1, 1):
            m.pane("x", y, out, s * 1.2, 2.95, 0.4, 0.85, 0.02, 17)
            m.wbox("x", y, out, s * 1.2, 0, 2.9, 0.48, 0.015, 0.95, "locod")
        if out < 0:
            m.wbox("x", y, out, 0, 0, 3.12, 1.7, 0.015, 0.78, "locod").pane("x", y, out, 0, 3.16, 1.6, 0.7, 0.02, 33)
    for s in (-1, 1):
        m.box(s * 1.475, -3.2, 2.5, 0.015, 2.5, 0.24, "locoy")
        for k, w in ((-3.65, 0.8), (-2.75, 0.8)):
            m.wbox("y", s * 1.47, s, k, 0, 2.92, w + 0.1, 0.02, 0.92, "locod").pane("y", s * 1.47, s, k, 2.97, w, 0.82, 0.03, 17)
        m.box(s * 1.6, -3.2, 3.86, 0.3, 2.2, 0.03, "locod", bottom=True).box(s * 1.5, -3.2, 2.84, 0.1, 1.7, 0.05, "wood", bottom=True)
        text(m, "СЖД", "y", s * 1.475, s, -3.2, 1.72, 0.2, "frame")
        m.rail([(s * 1.42, -4.5, 1.38), (s * 1.42, -7.5, 1.38)], 1.02, "frame")
    # short hood over the batteries
    m.cbox(0, -5.86, 1.38, 2.0, 2.72, 1.7, "locog", 0.1).box(0, -7.23, 2.1, 1.96, 0.03, 0.24, "locoy")
    for s in (-1, 1):
        m.box(s * 1.005, -5.86, 2.1, 0.015, 2.6, 0.24, "locoy")
        for y in (-6.7, -5.86, -5.02):
            m.box(s * 1.012, y, 1.5, 0.03, 0.78, 0.56, "locog").box(s * 1.03, y, 1.6, 0.02, 0.56, 0.34, "grilled")
        m.lampbox(s * 0.72, -7.26, 2.7, 0.16, 0.08, 0.16)
    m.tube((0, -4.55, 4.62), (0, -4.82, 4.62), 0.2, "locod", seg=16).lampbox(0, -4.84, 4.53, 0.18, 0.04, 0.18)
    for x, l in ((-0.5, 0.62), (-0.32, 0.46)):   # horns
        m.tube((x, -2.9, 4.62), (x, -2.9 + l, 4.62), 0.03, "brass", 0.09, seg=10)
    m.cyl(0.6, -3.4, 4.5, 0.02, 0.9, "steel", seg=4)
    return m


# ======================================================================= wagons ==
@model
def flatcar():
    """Flat wagon 13-401, 14.62 m over the couplers, for 70 t."""
    m = Model("flatcar")
    for n, y in (("a", 4.86), ("b", -4.86)):
        bogie(m, n, y)
    coupler(m, 7.31)
    brakes(m)
    L_ = 13.4
    m.box(0, 0, 1.06, 2.7, L_, 0.14, "flat", bottom=True, step=4)
    n = 44
    for i in range(n):   # planks, not two the same
        y = -L_ / 2 + (i + 0.5) * L_ / n
        m.box(0, y, 1.2, 2.72, L_ / n - 0.015, 0.06 + m.rnd.uniform(-0.008, 0.008), ("plka", "plkb", "plkc")[int(m.rnd.random() * 3)], step=3)
    for k in (-0.25, 0.25):   # spine
        m.hull([(k + a, b, z) for a in (-0.05, 0.05) for b, z in ((-6.5, 1.06), (6.5, 1.06), (-6.5, 0.8), (6.5, 0.8), (-2.6, 0.5), (2.6, 0.5))], "flat")
    for s in (-1, 1):   # fish-bellied sills with pockets for stakes, the sides are folded down
        m.hull([(s * 1.38 + a, b, z) for a in (-0.04, 0.04) for b, z in ((-L_ / 2, 1.24), (L_ / 2, 1.24), (-L_ / 2, 0.98), (L_ / 2, 0.98), (-2.8, 0.66), (2.8, 0.66))], "flat")
        for i in range(8):
            y = -5.95 + i * 1.7
            m.cbox(s * 1.46, y, 0.96, 0.1, 0.16, 0.26, "flat", 0.02)
        for i in range(7):
            y = -5.1 + i * 1.7
            m.tube((s * 1.45, y - 0.25, 1.1), (s * 1.45, y + 0.25, 1.1), 0.02, "steel", seg=4)
        text(m, "СЖД  432-1965", "y", s * 1.425, s, 0, 0.86, 0.16, "frame")
        for q in (-1, 1):
            stirrup(m, s * 1.36, q * 6.4, s)
            m.box(s * 0.9, q * 6.76, 1.0, 0.8, 0.08, 0.2, "flat", bottom=True)
    for y in (-3.2, -1.6, 0, 1.6, 3.2):
        m.box(0, y, 0.9, 2.7, 0.1, 0.16, "flat", bottom=True)
    return m


@model
def boxcar():
    """Covered wagon like the 11-K001: double doors of nearly four metres, pressed side panels, vaulted roof."""
    m = Model("boxcar")
    for n, y in (("a", 5.0), ("b", -5.0)):
        bogie(m, n, y)
    coupler(m, 7.36)
    brakes(m)
    L_, X, Z0, Z1, D = 13.8, 1.42, 1.28, 3.92, 1.95
    H = L_ / 2
    m.box(0, 0, 1.04, 2.8, L_, 0.2, "under", bottom=True, step=4).box(0, 0, 1.24, 2.74, L_ - 0.1, 0.04, "woodd", step=3)
    for k in (-0.25, 0.25):
        m.box(k, 0, 0.8, 0.1, 12.8, 0.26, "under", bottom=True, step=6)
    for s in (-1, 1):
        for q in (-1, 1):   # pressed panels between posts on both sides of the door
            y0, y1 = q * D, q * H
            yc, w = (y0 + y1) / 2, abs(y1 - y0)
            m.box(s * (X - 0.02), yc, Z0, 0.05, w, Z1 - Z0, "boxr", step=3)
            for i in range(6):
                m.box(s * (X + 0.025), y0 + q * i * w / 5, Z0 - 0.12, 0.09, 0.1, Z1 - Z0 + 0.12, "boxrd", step=9)
            for i in range(5):
                for j in range(5):
                    z = Z0 + 0.22 + j * 0.48
                    y = y0 + q * (i + 0.5) * w / 5
                    m.hull([(s * (X + a), y + b, z + c) for a, b, c in ((0.0, -0.4, 0.0), (0.0, 0.4, 0.0), (0.0, -0.4, 0.26), (0.0, 0.4, 0.26), (0.04, -0.34, 0.13), (0.04, 0.34, 0.13))], "boxr")
            if q < 0:
                m.ladder(s * (X + 0.16), q * (H - 0.35), 0.8, 4.1, s, 0)
            m.cbox(s * (X + 0.03), y0 + q * 1.8, 3.28, 0.04, 0.62, 0.4, "boxrd", 0.01)   # hatch
            stirrup(m, s * 1.36, q * 6.5, s)
        m.box(s * (X - 0.02), 0, 3.6, 0.07, 2 * D, Z1 - 3.6, "boxrd", step=4).box(s * (X + 0.02), 0, Z1 - 0.06, 0.12, L_, 0.1, "boxrd", bottom=True, step=6)
        m.box(s * (X + 0.02), 0, 1.06, 0.1, L_, 0.18, "boxrd", bottom=True, step=6)
        m.box(s * (X + 0.11), 0, 3.6, 0.09, 4 * D, 0.07, "steel", bottom=True, step=8).box(s * (X + 0.09), 0, 1.2, 0.09, 4 * D, 0.05, "steel", bottom=True, step=8)
        text(m, "241-7036", "y", s * (X + 0.07), s, 4.4, 3.05, 0.26, "frame")
        text(m, "СЖД", "y", s * (X + 0.07), s, -4.4, 3.05, 0.26, "frame")
        for q in (0, 1):   # two leaves a side, those of the platform side are parts that slide
            y = (q - 0.5) * 2 * D / 2
            if s > 0:
                m.part("door_" + "ab"[q], (0, y, 0))
            m.box(s * (X + 0.09), y, 1.26, 0.05, D - 0.02, 2.36, "boxr", bottom=True, step=3)
            for k in (-0.44, 0, 0.44):
                m.box(s * (X + 0.125), y + k * D, 1.28, 0.03, 0.07, 2.32, "boxrd")
            for z in (1.3, 2.0, 2.75, 3.5):
                m.box(s * (X + 0.125), y, z, 0.03, D - 0.04, 0.07, "boxrd", bottom=True)
            for k in (-0.6, 0.6):
                m.tube((s * (X + 0.1), y + k, 3.66), (s * (X + 0.15), y + k, 3.66), 0.07, "steel", seg=8)
            m.box(s * (X + 0.16), y + (0.5 - q) * 1.5, 2.2, 0.05, 0.05, 0.4, "steel", bottom=True)
            m.part("body")
    # ends with their ribs, the roof in sheets with its running board
    prof = [(-X - 0.02, Z1), (-1.2, 4.16), (-0.8, 4.34), (-0.3, 4.43), (0.3, 4.43), (0.8, 4.34), (1.2, 4.16), (X + 0.02, Z1)]
    for s in (-1, 1):
        q = [(-X, s * H, Z0), (X, s * H, Z0)] + [(x, s * H, z) for x, z in prof[::-1]]
        m._face(q if s < 0 else q[::-1], "boxr")
        for j in range(5):
            m.cbox(0, s * (H + 0.02), Z0 + 0.3 + j * 0.5, 2.6, 0.08, 0.14, "boxrd", 0.03)
        for k in (-0.95, 0.95):
            m.box(k, s * (H + 0.05), Z0 - 0.2, 0.12, 0.1, 2.95, "boxrd")
    for i in range(10):
        a, b = -H - 0.08 + i * (L_ + 0.16) / 10, -H - 0.08 + (i + 1) * (L_ + 0.16) / 10
        for (xa, za), (xb, zb) in zip(prof, prof[1:]):
            m._face([(xa, a, za), (xb, a, zb), (xb, b, zb), (xa, b, za)], "roof")
        if i:
            for (xa, za), (xb, zb) in zip(prof, prof[1:]):
                m._face([(xa, a - 0.03, za + 0.025), (xb, a - 0.03, zb + 0.025), (xb, a + 0.03, zb + 0.025), (xa, a + 0.03, za + 0.025)], "roofl")
    for k in (-0.19, 0.0, 0.19):
        m.box(k, 0, 4.5, 0.15, L_ - 0.3, 0.03, "woodd", bottom=True, step=8)
    for i in range(9):
        m.box(0, -6.2 + i * 1.55, 4.42, 0.6, 0.06, 0.08, "steel")
    # the inside, seen while the doors are open
    for s in (-1, 1):
        for y0, y1 in ((-H + 0.05, -D), (D, H - 0.05)):
            q = [(s * (X - 0.07), y0, Z0), (s * (X - 0.07), y1, Z0), (s * (X - 0.07), y1, Z1), (s * (X - 0.07), y0, Z1)]
            m._face(q if s < 0 else q[::-1], "woodd")
        q = [(-X, s * (H - 0.06), Z0), (X, s * (H - 0.06), Z0), (X, s * (H - 0.06), Z1), (-X, s * (H - 0.06), Z1)]
        m._face(q if s > 0 else q[::-1], "woodd")
    m._face([(X, -H, Z1), (-X, -H, Z1), (-X, H, Z1), (X, H, Z1)][::-1], "grey")
    q = [(-X + 0.01, -D, Z0), (-X + 0.01, D, Z0), (-X + 0.01, D, 3.6), (-X + 0.01, -D, 3.6)]
    m._face(q, "under")
    return m


@model
def gondola():
    """Open wagon 12-119 with fourteen hatches in the floor."""
    m = Model("gondola")
    for n, y in (("a", 4.325), ("b", -4.325)):
        bogie(m, n, y)
    coupler(m, 6.96)
    brakes(m)
    L_, X, Z0, Z1 = 12.75, 1.46, 1.36, 3.42
    H = L_ / 2
    m.box(0, 0, 0.94, 0.5, 13.0, 0.34, "gonp", bottom=True, step=5)
    m.box(0, 0, 1.3, 2.86, L_, 0.06, "gond", bottom=True, step=3)
    for s in (-1, 1):
        for a, f in ((X - 0.07, -s), (X, s)):
            q = [(s * a, -H, Z0), (s * a, H, Z0), (s * a, H, Z1), (s * a, -H, Z1)]
            m.quad(*(q if f > 0 else [q[1], q[0], q[3], q[2]]), "gond")
        for i in range(8):
            y = -H + 0.1 + i * (L_ - 0.2) / 7
            m.hull([(s * (X + a), y + b, z) for a, b, z in ((0, -0.1, 1.1), (0, 0.1, 1.1), (0.13, -0.07, 1.1), (0.13, 0.07, 1.1), (0, -0.1, Z1), (0, 0.1, Z1), (0.07, -0.07, Z1), (0.07, 0.07, Z1))], "gonp")
            if i < 7:
                y += (L_ - 0.2) / 14
                m.box(s * (X + 0.01), y, 2.3, 0.05, 1.62, 0.1, "gonp", bottom=True)
                m.hull([(s * (x), y + b, z) for b in (-0.72, 0.72) for x, z in ((1.42, 1.3), (1.36, 1.3), (0.3, 1.28), (0.3, 1.24), (1.42, 1.2))], "gonp")
                m.tube((s * 1.44, y - 0.5, 1.16), (s * 1.44, y - 0.5, 1.4), 0.03, "steel", seg=5).tube((s * 1.44, y + 0.5, 1.16), (s * 1.44, y + 0.5, 1.4), 0.03, "steel", seg=5)
        m.cbox(s * (X + 0.0), 0, Z1 - 0.06, 0.2, L_ + 0.1, 0.15, "gonp", 0.03).box(s * (X + 0.02), 0, 1.16, 0.1, L_, 0.2, "gonp", bottom=True, step=6)
        text(m, "612-4471", "y", s * (X + 0.012), s, 0.0, 2.75, 0.2, "frame")
        text(m, "СЖД", "y", s * (X + 0.012), s, 1.8, 2.75, 0.2, "frame")
        for q in (-1, 1):
            stirrup(m, s * 1.4, q * 6.0, s)
        m.ladder(s * (X + 0.16), -s * (H - 0.5), 0.8, 3.3, s, 0)
        for a, f in ((H - 0.06, -s), (H, s)):
            q = [(-X, s * a, Z0), (X, s * a, Z0), (X, s * a, Z1), (-X, s * a, Z1)]
            m.quad(*(q if f < 0 else [q[1], q[0], q[3], q[2]]), "gond")
        for j in range(4):
            m.cbox(0, s * (H + 0.03), 1.5 + j * 0.5, 2.8, 0.1, 0.12, "gonp", 0.02)
        for k in (-0.9, 0, 0.9):
            m.box(k, s * (H + 0.05), 1.1, 0.12, 0.12, Z1 - 1.1, "gonp")
        m.box(0, s * H, Z1 - 0.06, 2.98, 0.2, 0.14, "gonp", bottom=True)
    m.part("load")   # coal, heaped in two piles
    nx, ny = 6, 20
    def top(i, j):
        x, y = -1 + 2 * i / nx, -1 + 2 * j / ny
        edge = (1 - x ** 4) * (1 - y ** 8)
        return Vector((x * (X - 0.08), y * (H - 0.07), 2.95 + edge * (0.34 + 0.2 * math.cos(y * 8.5)) + math.sin(i * 12.9 + j * 78.2) * 0.07 * edge))
    for i in range(nx):
        for j in range(ny):
            m._face([top(i, j), top(i + 1, j), top(i + 1, j + 1), top(i, j + 1)], "coal")
    for _ in range(26):
        x, y, a = m.rnd.uniform(-1.2, 1.2), m.rnd.uniform(-5.8, 5.8), m.rnd.uniform(0.07, 0.16)
        z = 3.1 + 0.2 * math.cos(y / H * 8.5) + 0.06
        m.hull([(x + m.rnd.uniform(-a, a), y + m.rnd.uniform(-a, a), z + m.rnd.uniform(-a, a)) for _ in range(7)], "coal")
    return m.part("body")


@model
def tankcar():
    """Oil tank wagon 15-1443 without a frame between the bogies, 120 t of barrel diameter three metres."""
    m = Model("tankcar")
    for n, y in (("a", 3.9), ("b", -3.9)):
        bogie(m, n, y)
    coupler(m, 6.01)
    R, Z, H, seg = 1.5, 2.72, 5.1, 22
    rings = [(H + 0.42, 0.0), (H + 0.4, 0.55), (H + 0.3, 1.0), (H + 0.12, 1.34), (H, R)]
    prof = rings + [(H - 1.7 * i, R) for i in range(1, 6)] + [(-y, r) for y, r in rings[::-1]]
    dirs = [(math.cos(2 * PI * i / seg), math.sin(2 * PI * i / seg)) for i in range(seg + 1)]
    for k, ((ya, ra), (yb, rb)) in enumerate(zip(prof, prof[1:])):
        sl = (ra - rb) / max(1e-6, abs(ya - yb))
        body = abs(ra - rb) < 1e-6
        for i in range(seg):
            (ca, sa), (cb, sb) = dirs[i], dirs[i + 1]
            q = [(ca * ra, ya, Z + sa * ra), (cb * ra, ya, Z + sb * ra), (cb * rb, yb, Z + sb * rb), (ca * rb, yb, Z + sa * rb)]
            nn = [Vector((c, 0, s)) if body else Vector((c * (r_ / R) ** 2, math.copysign(1 - (r_ / R) ** 2 * 0.9, ya), s * (r_ / R) ** 2)) for (c, s), r_ in ((dirs[i], ra), (dirs[i + 1], ra), (dirs[i + 1], rb), (dirs[i], rb))]
            uv = [(i * 0.428, ya), ((i + 1) * 0.428, ya), ((i + 1) * 0.428, yb), (i * 0.428, yb)]
            if ra < 1e-6:
                q, nn, uv = q[1:], nn[1:], uv[1:]
            elif rb < 1e-6:
                q, nn, uv = q[:3], nn[:3], uv[:3]
            spill = abs(ya + yb) < 3.5 and body and sa > -0.2 and (i * 7 + k) % 5 < 2
            m._face(q[::-1], "under" if spill and abs(ya + yb) < 1.8 else "oil", nrm=nn[::-1], uv=uv[::-1])
    m._solid([(-R, -H, 1.2), (R, H, 4.2)])
    for y in (-3.4, -1.7, 0, 1.7, 3.4):
        m.tube((0, y - 0.03, Z), (0, y + 0.03, Z), R + 0.012, "oil", seg=22, caps=False)
    # ends of the frame with saddles and straps, and the ladders to the dome
    for s in (-1, 1):
        m.box(0, s * 4.85, 0.9, 0.5, 2.1, 0.34, "under", bottom=True).box(0, s * 5.55, 0.9, 2.8, 0.24, 0.34, "under", bottom=True).box(0, s * 3.9, 0.9, 2.6, 0.5, 0.2, "under", bottom=True)
        for x in (-1, 1):
            m.hull([(x * a, s * 3.9 + b, z) for b in (-0.2, 0.2) for a, z in ((0.3, 1.08), (1.28, 1.08), (1.34, 1.95), (1.22, 1.98), (0.3, 1.28))], "under")
            stirrup(m, x * 1.3, s * 5.5, x)
            m.box(x * 1.3, s * 5.0, 0.98, 0.1, 1.4, 0.14, "under", bottom=True)
        for a in range(12):
            t0, t1 = PI * a / 12 - 0.1, PI * (a + 1) / 12 - 0.1
            m._face([(math.cos(t) * (R + 0.03), s * 3.9 + b, Z + math.sin(t) * (R + 0.03)) for t, b in ((t0, -0.06), (t0, 0.06), (t1, 0.06), (t1, -0.06))], "steel")
    m.box(0, 0, 1.0, 0.3, 7.6, 0.16, "under", bottom=True, step=6)
    m.cyl(0, 0, Z + R - 0.12, 0.36, 0.42, "under", seg=18).cyl(0, 0, Z + R + 0.3, 0.42, 0.07, "steel", seg=18)
    for a in range(8):
        m.cyl(math.cos(a * PI / 4) * 0.38, math.sin(a * PI / 4) * 0.38, Z + R + 0.36, 0.03, 0.06, "steel", seg=5)
    m.cyl(0.0, -0.8, Z + R - 0.05, 0.09, 0.4, "locor", seg=8)
    for s in (-1, 1):
        m.box(s * 0.78, 0, Z + R - 0.12, 0.5, 2.0, 0.04, "diamond", bottom=True).rail([(s * 1.02, -1.0, Z + R - 0.1), (s * 1.02, 1.0, Z + R - 0.1)], 0.8, "steel", posts=True)
        pts = [(s * math.cos(t) * (R + 0.12), Z + math.sin(t) * (R + 0.12)) for t in (PI * (0.46 - 0.092 * k) for k in range(9))]
        for k in (-0.2, 0.2):
            for a, b in zip(pts, pts[1:]):
                m.tube((a[0], k, a[1]), (b[0], k, b[1]), 0.02, "steel", seg=4, caps=False)
        for a in pts[1:]:
            m.tube((a[0], -0.2, a[1]), (a[0], 0.2, a[1]), 0.016, "steel", seg=4, caps=False)
        # what it carries, in a frame on the barrel
        t = 0.16
        text(m, "СЖД 731-0482", "y", s * (R + 0.01), s, -2.55, Z - 0.1, 0.24, "under")
        text(m, "НЕФТЬ", "y", s * (R + 0.01), s, 2.55, Z - 0.1, 0.3, "under")
    m.cyl(0, 0, 1.0, 0.12, 0.3, "steel", seg=8)
    return m


# ==================================================================== buildings ==
def gantry(m, name, x, y0, y1, h, over=3.5, w=6.4, tag="32 т", c="yellow", run=None, part=None):
    """Gantry crane of the type KK-32: a lattice bridge that stands out on both sides, on slanting legs. The game moves its
    four parts, see interior.hoist. part: draw all of it into this part instead, it stands still."""
    k, cy, a, b = name, (y0 + y1) / 2, y0 - over, y1 + over
    if not part:
        m.note("hoist", x, cy, h, part=k, run=run, span=round((y1 - y0) / 2 + over - 1.6, 2), mid=-cy)
    m.part(part or "crane_" + k, (0, 0, 0) if part else (x, 0, 0.15))
    for y in (y0, y1):
        for s in (-1, 1):
            m.hull([(x + s * q + e, y + f, z) for q, z in ((w / 2 - 0.5, 0.95), (1.45, h)) for e in (-0.22, 0.22) for f in (-0.2, 0.2)], c, bev=0.03)
            m.cbox(x + s * (w / 2 - 0.4), y, 0.36, 1.9, 0.42, 0.62, c, 0.05)
            for q in (-0.55, 0.55):
                m.tube((x + s * (w / 2 - 0.4) + q, y - 0.12, 0.42), (x + s * (w / 2 - 0.4) + q, y + 0.12, 0.42), 0.24, "steel", seg=12)
            m.box(x + s * (w / 2 + 0.62), y, 0.5, 0.2, 0.3, 0.3, "black")
        m.box(x, y, 1.15, w - 1.0, 0.3, 0.34, c, bottom=True)
        m.box(x, y, h * 0.6, 3.6, 0.24, 0.26, c, bottom=True)
        m.tube((x - 1.8, y, h * 0.6), (x + 1.45, y, h - 0.1), 0.07, c, seg=5).tube((x + 1.8, y, h * 0.6), (x - 1.45, y, h - 0.1), 0.07, c, seg=5)
        m.box(x, y, h - 0.1, 3.6, 0.5, 0.3, c, bottom=True)
    H = 1.9    # lattice girders, the trolley runs between them
    n = max(4, round((b - a) / 2.1))
    for s in (-1, 1):
        xx = x + s * 1.45
        m.box(xx, (a + b) / 2, h, 0.26, b - a, 0.28, c, bottom=True, step=6).box(xx, (a + b) / 2, h + H, 0.24, b - a, 0.24, c, bottom=True, step=6)
        for i in range(n + 1):
            y = a + 0.15 + (b - a - 0.3) * i / n
            m.box(xx, y, h + 0.28, 0.12, 0.14, H - 0.28, c)
            if i < n:
                z0, z1 = (h + 0.2, h + H) if i % 2 else (h + H, h + 0.2)
                m.tube((xx, y, z0), (xx, y + (b - a - 0.3) / n, z1), 0.06, c, seg=5, caps=False)
        m.box(xx - s * 0.2, (a + b) / 2, h + 0.28, 0.08, b - a - 0.6, 0.1, "steel", step=8)
    for i in range(0, n + 1, 2):
        y = a + 0.15 + (b - a - 0.3) * i / n
        m.box(x, y, h + H + 0.02, 2.8, 0.12, 0.14, c, bottom=True)
    m.box(x + 2.0, (a + b) / 2, h + 0.1, 0.8, b - a, 0.05, "diamond", bottom=True, step=6).rail([(x + 2.4, a, h + 0.14), (x + 2.4, b, h + 0.14)], 1.0, "steell")
    m.ladder(x + 2.6, y0, 1.3, h + 0.2, 1, 0)
    for s in (-1, 1):
        m.box(x + s * 1.6, cy, h + 0.62, 0.03, 4.6, 0.95, "framed", bottom=True)
        text(m, "КК " + tag, "y", x + s * 1.62, s, cy, h + 0.86, 0.46, "frame")
    cab = y0 + 2.2
    m.cbox(x - 0.4, cab, h - 2.5, 1.8, 1.9, 2.1, "cream", 0.06).box(x - 0.4, cab, h - 0.42, 2.1, 2.2, 0.08, "framed", bottom=True)
    m.pane("x", cab + 0.95, 1, x - 0.4, h - 1.75, 1.5, 1.15, 0.02, 33).pane("y", x + 0.5, 1, cab, h - 1.75, 1.6, 1.15, 0.02, 33).pane("y", x - 1.3, -1, cab, h - 1.75, 1.6, 1.15, 0.02, 33)
    m.part(part or "trolley_" + k, (0, 0, 0) if part else (x, cy, h))
    m.cbox(x, cy, h + 0.4, 2.3, 2.4, 0.3, "grey", 0.04).tube((x - 0.8, cy, h + 1.15), (x + 0.6, cy, h + 1.15), 0.36, "steel", seg=14).cbox(x + 0.75, cy + 0.5, h + 0.7, 0.6, 1.0, 0.7, "framed", 0.04)
    m.cbox(x - 0.8, cy - 0.7, h + 0.7, 0.5, 0.7, 0.5, "locor", 0.04)
    if part:
        for p in (-0.5, 0.5):
            m.tube((x + p, cy, h + 0.8), (x + p, cy, h - 1.6), 0.03, "black", seg=4, caps=False)
        z = h - 2.1
    else:
        m.part("rope_" + k, (x, cy, h + 0.8))
        for p in (-0.5, 0.5):
            for q in (-0.2, 0.2):
                m.tube((x + p, cy + q, h + 0.8), (x + p, cy + q, h - 0.2), 0.025, "black", seg=4, caps=False)
        m.part("hook_" + k, (x, cy, h))
        z = h
    m.cbox(x, cy, z, 1.5, 0.6, 0.6, c, 0.05).box(x, cy, z - 0.4, 4.4, 0.24, 0.3, c, bottom=True)
    for p in (-1, 1):
        for q in (-1, 1):
            m.tube((x + p * 2.1, cy, z - 0.4), (x + p * 1.9, cy + q * 0.9, z - 1.3), 0.025, "black", seg=4)
    return m.part("body")


def craneway(m, x0, x1, *ys):
    """Rails of a gantry crane on their concrete beam, with stops at the ends."""
    for y in ys:
        m.box((x0 + x1) / 2, y, 0.0, x1 - x0, 0.9, 0.17, "conc", step=5).box((x0 + x1) / 2, y, 0.16, x1 - x0, 0.14, 0.05, "railr", step=8).box((x0 + x1) / 2, y, 0.21, x1 - x0, 0.07, 0.03, "railh", step=8)
        for x in (x0 + 0.3, x1 - 0.3):
            m.hull([(x + a, y + b, z) for a, z in ((-0.25, 0.17), (0.25, 0.17), (0, 0.9)) for b in (-0.16, 0.16)], "locor")
    return m


def floodmast(m, x, y, h=19, rz=0):
    """Lattice mast with a platform of floodlights that lights a yard."""
    o = m.push(x, y, 0, rz)
    m.box(0, 0, 0.1, 1.9, 1.9, 0.45, "concd").truss((0, 0, 0.5), (0, 0, h), 0.95, "steell", int(h / 1.5))
    m.ladder(0.58, 0, 0.6, h, 1, 0)
    m.box(0, 0, h, 2.2, 2.2, 0.08, "diamond", bottom=True).rail([(-1.1, -1.1, h), (1.1, -1.1, h), (1.1, 1.1, h), (-1.1, 1.1, h), (-1.1, -1.1, h)], 1.0, "steell", posts=True)
    for s in (-1, 1):
        for k in (-0.75, 0, 0.75):
            m.hull([(k + a, s * b, z) for a in (-0.26, 0.26) for b, z in ((1.0, h + 1.1), (1.0, h + 1.6), (1.3, h + 0.95), (1.36, h + 1.45))], "framed")
            e = -s * 0.22
            m.quad((k - e * s * s, s * 1.315, h + 0.99), (k + e, s * 1.315, h + 0.99), (k + e, s * 1.365, h + 1.41), (k - e, s * 1.365, h + 1.41), "cream", "glass", panes=0)
    return m.pop(o)


def clock(m, axis, fixed, out, a, z, r=0.8):
    """Dial with hands and strokes for the hours."""
    f = m._on_wall(axis, fixed, out)
    v = Vector((0, out, 0) if axis == "x" else (out, 0, 0))
    p = Vector(f(a, 0, z))
    m.tube(p, p + v * 0.1, r + 0.1, "framed", seg=24).tube(p + v * 0.1, p + v * 0.115, r, "frame", seg=24)
    for k in range(12):
        t = k * PI / 6
        m.wbox(axis, fixed, out, a + math.sin(t) * r * 0.84, 0.115, z + math.cos(t) * r * 0.84 - 0.06, 0.07, 0.01, 0.12, "black")
    for t, l, w in ((-0.95, 0.5, 0.09), (0.62, 0.76, 0.06)):
        g = [f(a + math.sin(t) * u + math.cos(t) * w * e, 0.135, z + math.cos(t) * u - math.sin(t) * w * e) for u, e in ((-0.12, -0.5), (-0.12, 0.5), (r * l, 0.3), (r * l, -0.3))]
        n = (Vector(g[1]) - Vector(g[0])).cross(Vector(g[2]) - Vector(g[0]))
        m._face(g if n.dot(v) > 0 else g[::-1], "black")
    return m


def column(m, x, y, z, h, r=0.34, c="renderw"):
    m.box(x, y, z, r * 2.9, r * 2.9, 0.28, c).cyl(x, y, z + 0.28, r * 1.25, 0.16, c, seg=16).cyl(x, y, z + 0.44, r, h - 0.9, c, r2=r * 0.86, seg=16)
    return m.cyl(x, y, z + h - 0.46, r * 0.95, 0.18, c, r2=r * 1.3, seg=16).box(x, y, z + h - 0.28, r * 2.9, r * 2.9, 0.28, c)


def stationhouse(m, X, Y):
    """Station house of a provincial town, early fifties: ochre plaster with white mouldings, a portico of four columns,
    arched windows in the wings and a clock turret."""
    wall, white = "rendery", "renderw"
    for s in (-1, 1):   # wings
        x = X + s * 11.6
        m.box(x, Y, 0.15, 11.4, 7.4, 5.0, wall, step=4).box(x, Y, 0.15, 11.56, 7.56, 0.8, "plinth", step=5)
        f = Y - 3.7
        arches(m, "x", f, -1, x - 5.2, x + 5.2, 1.5, 2.9, 4, 1.35, wall, white, white)
        arches(m, "x", Y + 3.7, 1, x - 5.2, x + 5.2, 1.5, 2.9, 4, 1.35, wall, white, white)
        arches(m, "y", x + s * 5.7, s, Y - 3.0, Y + 3.0, 1.5, 2.9, 2, 1.35, wall, white, white)
        pilasters(m, "x", f, -1, x - 5.35, x + 5.35, 4, 0.95, 4.1, wall, white, 0.5, 0.12)
        crown(m, x, Y, 11.4, 7.4, 4.75, white, True, "sn" + ("e" if s > 0 else "w"))
        hipped(m, x, Y, 5.5, 11.5, 7.5, 2.0, "roofr", 0.45)
        m.box(x + s * 2.0, Y + 1.2, 6.2, 0.7, 0.7, 2.3, "brick").box(x + s * 2.0, Y + 1.2, 8.5, 0.9, 0.9, 0.16, "concl", bottom=True)
        m.pipe([(x + s * 5.5, f - 0.3, 5.4), (x + s * 5.5, f - 0.12, 5.0), (x + s * 5.5, f - 0.12, 0.3)], 0.06, "galv", 6)
    D = 8.4   # middle part, two floors
    m.box(X, Y, 0.15, 12.2, D, 8.6, wall, step=4).box(X, Y, 0.15, 12.36, D + 0.16, 0.8, "plinth", step=5)
    f = Y - D / 2
    m.box(X, Y, 4.55, 12.36, D + 0.16, 0.2, white, bottom=True, step=8)
    for y, o in ((f, -1), (Y + D / 2, 1)):
        arches(m, "x", y, o, X - 5.6, X + 5.6, 1.3, 2.9, 5, 1.3, wall, white, white, skip=(1, 2, 3) if o < 0 else (2,))
        wins(m, "x", y, o, X - 5.6, X + 5.6, 5.5, 2.0, 5, 1.2, "frame")
    for s in (-1, 1):
        wins(m, "y", X + s * 6.1, s, Y - 3.6, Y + 3.6, 6.0, 1.7, 3, 1.1, "frame")
        for a in (-1, 1):
            m.box(X + s * 6.0, Y + a * (D / 2 - 0.1), 0.95, 0.7, 0.7, 7.6, white)
    crown(m, X, Y, 12.2, D, 8.3, white, True, "snwe")
    hipped(m, X, Y, 9.05, 12.3, D + 0.1, 2.2, "roofr", 0.5)
    entrance(m, "x", Y + D / 2, 1, X, 1.8, 2.4, 0.15)
    for k in (-1, 0, 1):
        entrance(m, "x", f, -1, X + k * 2.3, 1.5, 2.5, 0.6)
    # portico: steps, columns, entablature with the name, pediment with a star
    m.box(X, f - 0.9, 0.15, 9.2, 1.8, 0.45, "concl").box(X, f - 1.95, 0.15, 9.8, 0.35, 0.3, "concl").box(X, f - 2.25, 0.15, 10.2, 0.35, 0.15, "concl")
    for k in (-3.9, -1.35, 1.35, 3.9):
        column(m, X + k, f - 1.4, 0.6, 6.9, 0.36, white)
        m.wbox("x", f, -1, X + k, 0, 0.6, 0.6, 0.14, 6.9, white)
    m.box(X, f - 0.95, 7.5, 9.1, 1.9, 0.95, white, bottom=True).box(X, f - 0.98, 8.4, 9.6, 2.2, 0.16, white, bottom=True)
    text(m, "СТАНЦИЯ ЗАВОДСКАЯ", "x", f - 1.91, -1, X, 7.78, 0.36, "framed")
    m.hull([(X + a, y, 8.56 + b) for a, b in ((-4.8, 0), (4.8, 0), (0, 1.9)) for y in (f - 2.0, f + 1.5)], white)
    for s in (-1, 1):
        m.hull([(X + a, y, 8.64 + b) for a, b in ((s * 5.0, 0.0), (0, 2.02), (s * 5.0, 0.12), (0, 2.16)) for y in (f - 2.15, f + 1.6)], "roofr")
    m.tube((X, f - 2.0, 9.3), (X, f - 2.06, 9.3), 0.56, "renderw", seg=20)
    star(m, X, f - 2.07, 9.3, 0.46)
    # turret
    m.box(X, Y, 10.0, 3.7, 3.7, 2.3, wall).box(X, Y, 12.3, 4.1, 4.1, 0.2, white, bottom=True).box(X, Y, 12.5, 3.0, 3.0, 2.5, wall)
    for s in (-1, 1):
        for a in (-1, 1):
            m.box(X + s * 1.5, Y + a * 1.5, 12.5, 0.36, 0.36, 2.5, white)
        clock(m, "x", Y + s * 1.5, s, X, 13.75, 0.86)
        clock(m, "y", X + s * 1.5, s, Y, 13.75, 0.86)
    crown(m, X, Y, 3.0, 3.0, 14.8, white, False)
    hipped(m, X, Y, 15.45, 3.2, 3.2, 1.5, "roofr", 0.45)
    m.cyl(X, Y, 16.7, 0.09, 3.4, "steell", 0.05, seg=8).ball(X, Y, 17.2, 0.16, "brass", 10, 6)
    star(m, X, Y - 0.02, 20.4, 0.5)
    star(m, X, Y + 0.02, 20.4, 0.5, 1)
    for s in (-1, 1):   # lanterns beside the steps
        m.cyl(X + s * 6.4, f - 1.6, 0.15, 0.07, 3.0, "framed", seg=8).ball(X + s * 6.4, f - 1.6, 3.35, 0.24, "cream", 12, 8, mat="glass")
    return m


def star(m, x, y, z, r, out=-1):
    """Red star in relief on the plane at y."""
    for k in range(10):
        t0, t1 = PI / 2 + k * PI / 5, PI / 2 + (k + 1) * PI / 5
        r0, r1 = (r, r * 0.4) if k % 2 == 0 else (r * 0.4, r)
        q = [(x, y + out * r * 0.2, z), (x + math.cos(t0) * r0, y, z + math.sin(t0) * r0), (x + math.cos(t1) * r1, y, z + math.sin(t1) * r1)]
        m._face(q if out > 0 else q[::-1], "locor")
    return m


def signalbox(m, x, y, name="ПОСТ ЭЦ"):
    """Signal box: a brick tower, its upper floor all of glass, with a balcony towards the tracks."""
    m.box(x, y, 0.15, 5.0, 5.6, 5.4, "brickw", step=3).box(x, y, 0.15, 5.14, 5.74, 0.7, "concd")
    wins(m, "x", y - 2.8, -1, x - 2.2, x + 2.2, 3.4, 1.3, 2, 1.1).wbox("x", y - 2.8, -1, x, 0, 2.75, 5.1, 0.04, 0.14, "brick")
    wins(m, "y", x - 2.5, -1, y - 2.5, y + 2.5, 1.2, 1.3, 2, 1.1)
    m.door("x", y - 2.8, x - 1.2, 1.0, 2.1, "green", out=-1)
    m.box(x, y, 5.55, 7.2, 7.8, 0.22, "concl", bottom=True).rail([(x - 3.5, y - 3.8, 5.77), (x + 3.5, y - 3.8, 5.77), (x + 3.5, y + 3.8, 5.77), (x - 3.5, y + 3.8, 5.77), (x - 3.5, y - 3.8, 5.77)], 1.0, "steell")
    m.box(x, y, 5.77, 5.2, 5.8, 0.85, "panel").box(x, y, 8.55, 5.2, 5.8, 0.3, "panel", bottom=True).box(x, y, 6.62, 4.9, 5.5, 1.94, "framed")
    for axis, fx, o, a, l in (("x", y - 2.75, -1, x, 4.8), ("x", y + 2.75, 1, x, 4.8), ("y", x - 2.45, -1, y, 5.4), ("y", x + 2.45, 1, y, 5.4)):
        ribbon(m, axis, fx, o, a - l / 2, a + l / 2, 6.66, 1.8, 1.8)
    m.box(x, y, 8.85, 6.6, 7.2, 0.2, "concl", bottom=True).box(x, y, 9.05, 6.4, 7.0, 0.05, "felt")
    for i in range(14):   # stairs outside
        m.box(x + 2.95, y - 2.6 + i * 0.33, 0.35 + i * 0.4, 0.8, 0.32, 0.05, "diamond", bottom=True)
    for q in (2.58, 3.34):
        m.tube((x + q, y - 2.7, 0.2), (x + q, y + 1.9, 5.6), 0.05, "steel", seg=4)
    m.tube((x + 3.34, y - 2.7, 1.3), (x + 3.34, y + 1.9, 6.6), 0.03, "steell", seg=4)
    m.box(x, y + 3.92, 5.2, 3.0, 0.06, 0.5, "framed", bottom=True)
    text(m, name, "x", y + 3.96, 1, x, 5.28, 0.3, "frame")
    for k in (-2.6, 2.6):   # loudspeakers
        m.hull([(x + k + a, y + b, z) for a in (-0.16, 0.16) for b, z in ((3.8, 5.2), (3.8, 5.5), (4.3, 5.1), (4.3, 5.55))], "framed")
    return m.cyl(x + 1.6, y + 1.6, 9.05, 0.04, 4.0, "steell", seg=5)


def awning(m, y0, y1, x0, x1, z0, z1, n):
    """Roof on steel brackets along a wall at y0 that reaches out to y1."""
    out = 1 if y1 > y0 else -1
    q = [(x0, y1, z1), (x1, y1, z1), (x1, y0, z0), (x0, y0, z0)]
    m.quad(*(q if out < 0 else [q[1], q[0], q[3], q[2]]), "roofl", step=4)
    d = [(a, b, c_ - 0.09) for a, b, c_ in q]
    m.quad(*([d[1], d[0], d[3], d[2]] if out < 0 else d), "plka", step=4)
    m.box((x0 + x1) / 2, y1 + out * 0.03, z1 - 0.2, x1 - x0, 0.08, 0.26, "ledge", bottom=True, step=6)
    for i in range(n + 1):
        x = x0 + 0.3 + (x1 - x0 - 0.6) * i / n
        m.hull([(x + a, y, z) for a in (-0.06, 0.06) for y, z in ((y0, z0 - 0.1), (y0, z0 - 0.3), (y1, z1 - 0.1), (y1, z1 - 0.2))], "rust")
        m.tube((x, y0, z0 - 2.0), (x, y0 + (y1 - y0) * 0.72, z0 + (z1 - z0) * 0.72 - 0.2), 0.055, "rust", seg=5)
    return m


@model
def rail_station():
    """Goods station. The loading siding runs past the back edge, 3 m outside. West of the gate for vehicles the goods shed
    with its awning over the wagons, east of it the gantry crane with the places for tanks, the station house in front."""
    m = Model("rail_station")
    m.slab(124, 32, "slabd")
    # the edge of the loading road: forklifts reach into the wagons from here
    m.box(-32.5, 16.6, 0, 55, 1.5, 0.15, "conc", top="slabl", step=5).box(-32.5, 17.26, 0.15, 55, 0.14, 0.02, "yellow", step=8)
    X, Y, W, D, H = -33.0, 5.5, 50, 14.6, 6.8
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    ways = [-53 + i * 10 for i in range(5)]
    walls(m, X, Y, W, D, H, "brick", [("n", g, 4.4) for g in ways] + [("s", g, 4.4) for g in ways])
    m.brickwork = None
    slate(m, X, Y, H + 0.15, W, D, 3.4, "roofr", "brick", 0.7)
    lantern(m, X, Y, H + 2.6, 34, 3.4, 1.9, c="rust", roof="roofl")
    for yy, o in ((y0, -1), (y1, 1)):
        pilasters(m, "x", yy, o, x0 + 2.2, x1 - 2.2, 1, 1.35, H - 1.9, "brick")
        for i, g in enumerate(ways):   # timber doors on rails, pushed aside
            m.wbox("x", yy, o, g, -0.02, 4.55, 5.0, 0.16, 0.3, "concl").wbox("x", yy, o, g + 0.9, 0.2, 4.72, 8.2, 0.06, 0.1, "steel")
            if i < 4:
                a = g + 3.4
                m.wbox("x", yy, o, a, 0.24, 1.4, 2.3, 0.07, 3.3, "plka").wbox("x", yy, o, a, 0.3, 2.9, 2.2, 0.04, 0.14, "plkc").wbox("x", yy, o, a, 0.3, 1.6, 2.2, 0.04, 0.14, "plkc").wbox("x", yy, o, a, 0.3, 4.4, 2.2, 0.04, 0.14, "plkc")
                arches(m, "x", yy, o, g + 5.0, g + 7.6, 1.9, 2.7, 1, 1.6)
    for xx, o in ((x0, -1), (x1, 1)):
        arches(m, "y", xx, o, y0 + 1, y1 - 1, 2.2, 3.4, 4, 1.8)
        m.tube((xx - o * 0.05, Y, H + 1.5), (xx + o * 0.1, Y, H + 1.5), 0.95, "concl", seg=20).tube((xx, Y, H + 1.5), (xx + o * 0.14, Y, H + 1.5), 0.76, "black", seg=20)
    text(m, "ГРУЗОВОЙ ДВОР", "x", y0 - 0.17, -1, X, 5.68, 0.5, "frame")
    awning(m, y1, 17.1, x0 - 0.4, x1 + 0.4, 6.1, 5.75, 10)
    awning(m, y0, y0 - 2.6, x0 - 0.4, X - 8.4, 5.3, 4.95, 3)
    awning(m, y0, y0 - 2.6, X + 8.4, x1 + 0.4, 5.3, 4.95, 3)
    frame(m, X, Y, W, D, 6.4, 6.6, rail=False)
    for i in range(4):   # crates wait here for the train, between the doors
        x = ways[i] + 5
        slots(m, x + 2.4, 7.0, 4, "any", 1.6, rz=180, high=2)
        slots(m, x - 2.4, 5.2, 4, "any", 1.6, rz=0, high=2)
        shelves(m, x, y0 + 1.15, 5.2, 2, rz=180)
        m.note("work", x - 4.4, 9.6, 0.15)
    m.part("body")
    for i in range(6):
        m.lampbox(x0 + i * 10, 15.9, 5.5, 0.9, 0.2, 0.07)
    # gantry crane over the parking places
    craneway(m, -2.4, 61.4, -3.2, 21.65)
    for y in (1.6, 6.0):
        for x in (14.0, 24.0, 34.0):
            for q in (-1, 1):
                m.mark(x - 4.2, y + q * 1.95, x + 4.2, y + q * 1.95, c="frame", w=0.12)
            m.note("park", x, y, 0.15, -90)
    for q in (-2.2, 2.2):
        m.mark(5.0 + q, -15.6, 5.0 + q, -4.2, c="frame", w=0.14)
    m.note("gate", 3.0, -16.0, 0.15, part="", along="x", w=5, h=5)
    for x in (15.0, 18.2, 21.4):
        slots(m, x, 12.0, 1, "gun", sx=2.8, sy=7.4)
    gantry(m, "a", 24, -3.2, 21.65, 10.8, run=[1, 47])
    gantry(m, "b", 56.4, -3.2, 21.65, 10.8, part="refit_line")
    # weighbridge in the way of the vehicles
    m.box(5.0, -9.6, 0.13, 3.6, 10.0, 0.05, "diamond", step=5)
    m.box(11.2, -11.4, 0.15, 2.6, 3.0, 2.7, "brickw").box(11.2, -11.4, 2.85, 3.2, 3.6, 0.16, "concl", bottom=True).pane("y", 9.9, -1, -11.4, 1.2, 1.8, 1.1).pane("x", -12.9, -1, 11.2, 1.2, 1.4, 1.1).door("x", -9.9, 11.2, 0.9, 2.0, "green")
    text(m, "ВЕСЫ", "y", 9.88, -1, -11.4, 2.45, 0.22, "framed")
    stationhouse(m, 34.0, -9.2)
    signalbox(m, -3.4, 11.0)
    # heavy goods in the corner, with a jib crane for lorries
    ibeams(m, 45.0, 11.6, 9, 3, 6, 0)
    plates(m, 33.0, 12.4, 6, 2.4, 4)
    coil(m, 38.8, 11.2, 0.8, 1.5)
    coil(m, 38.8, 13.4, 0.8, 1.5)
    m.container(57.2, -8.4, 0.15, "warn", 91).container(57.1, -8.2, 2.77, "maching", 88).container(60.0, -8.6, 0.15, "boxr", 90)
    m.cyl(56.0, 8.4, 0.1, 0.8, 0.4, "concd", seg=16).cyl(56.0, 8.4, 0.5, 0.26, 5.4, "yellow", seg=14).box(54.0, 8.4, 5.7, 5.2, 0.3, 0.42, "yellow", bottom=True).tube((56, 8.4, 6.9), (52.4, 8.4, 6.1), 0.05, "yellow", seg=5).cyl(56.0, 8.4, 5.9, 0.12, 1.1, "yellow", seg=8)
    m.cbox(52.6, 8.4, 5.3, 0.5, 0.5, 0.4, "grey", 0.04).tube((52.6, 8.4, 2.4), (52.6, 8.4, 5.3), 0.02, "black", seg=4)
    for i in range(3):
        m.pallet(-60.4, -4 + i * 1.6, 0.15, ("wood", "sacks", "wood")[i], 0.7)
    board(m, -59.6, -14.6, 3.0, 1.6)
    for x in (-60.6, 61.0):
        floodmast(m, x, 14.4, 19)
    for x in (-40, -14, 14.2, 54.4):
        mast(m, x, -14.9, 9)
    grow(m, 18.0, -15.7, 25.6, -14.4)
    grow(m, 42.4, -15.7, 50.0, -14.4)
    return m


@model
def rail_warehouse():
    """Transit store beside the siding: precast panels under thin concrete vaults, awnings and doors on both sides."""
    m = Model("rail_warehouse")
    m.slab(64, 24, "slabd")
    m.box(0, 12.6, 0, 62, 1.5, 0.15, "conc", top="slabl", step=5).box(0, 13.26, 0.15, 62, 0.14, 0.02, "yellow", step=8)
    X, Y, W, D, H = -2.0, 1.2, 56, 15.6, 7.4
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    m.box(X, Y, 0.15, W, D, H, "panel", step=4).box(X, Y, 0.15, W + 0.16, D + 0.16, 0.9, "concd", step=5)
    shells(m, x0, x1, y0 - 0.5, y1 + 0.5, H + 0.15, 7, 2.1, "roofl")
    for yy, o in ((y0, -1), (y1, 1)):
        for i in range(8):
            m.wbox("x", yy, o, x0 + i * 8, 0, 0.15, 0.6, 0.3, H, "concl", bottom=False)
        for i in range(7):
            x = x0 + 4 + i * 8
            if i in (0, 2, 3, 5):
                gates(m, "x", yy, x, 4.2, 4.2, ("maching", "rust", "maching", "rust")[i % 4], o, lamp=False)
            ribbon(m, "x", yy, o, x - 3.2, x + 3.2, 5.9, 1.1, 2.1)
        for i in range(4):
            m.lamp("x", yy, o, x0 + 8.6 + i * 13, 4.6)
    for xx, o in ((x0, -1), (x1, 1)):
        ribbon(m, "y", xx, o, y0 + 1.2, y1 - 1.2, 4.6, 1.6, 2.4)
        text(m, "СКЛАД № 2", "y", xx + o * 0.02, o, Y, 2.4, 1.2, "frame")
    canopy(m, "x", y1, 1, X, W - 1, 3.6, 5.3, False)
    for i in range(8):
        x = x0 + i * 8
        m.tube((x + 0.5, y1, 7.2), (x + 0.5, y1 + 3.3, 5.5), 0.04, "steel", seg=5)
    # goods on the platform and in the yard
    for i, x in enumerate((-24.4, -22.8, -11.0, -9.4, -7.8, 5.4, 12.6, 14.2, 21.8)):
        m.pallet(x, 10.1, 0.15, ("wood", "olive", "sacks", "wood", "ibc")[i % 5], 0.6 + 0.25 * (i % 3), m.rnd.uniform(-5, 5))
    # office at the east end
    block(m, 29.2, -4.6, 4.8, 9.4, 6.6, "brickw", 2, "sen", 2.6, 1.3, 1.5, units=1, band="brick")
    entrance(m, "x", -9.3, -1, 29.2, 1.5, 2.2)
    canopy(m, "x", -9.3, -1, 29.2, 2.6, 1.4, 3.0, False)
    for x, y in ((-31, -11.2), (31, 11.2), (31, -11.2)):
        mast(m, x, y, 10)
    for i in range(3):
        m.pallet(-20 + i * 1.7, -10.6, 0.15, "wood", 0.4 + 0.2 * i)
    car(m, 22.6, -9.8, 90, "maching")
    return m.dumpster(4.0, -9.6, 0.15, "maching")


@model
def rail_crane():
    """Crane yard: a second gantry over the siding, for guns and tanks, rails and beams."""
    m = Model("rail_crane")
    m.slab(60, 26, "slabd")
    craneway(m, -29.4, 29.4, -8.6, 18.65)
    gantry(m, "a", -8, -8.6, 18.65, 11.6, tag="50 т", run=[-24, 24], c="locor")
    for x in (-22, -14.6, -7.2):   # sleepers in stacks under it
        for k in range(5):
            for i in range(8):
                m.box(x, 1.4 + i * 0.3, 0.15 + k * 0.28, 2.7, 0.24, 0.18, "sleeper" if x != -14.6 else "creo", bottom=True, step=4)
            for q in (-0.8, 0.8):
                m.box(x + q, 2.45, 0.33 + k * 0.28, 0.1, 2.4, 0.1, "woodd")
    for j, n in ((0, 9), (1, 7)):   # rails on timbers
        for i in range(n):
            m.box(5.5, 0.6 + (i + j) * 0.24, 0.3 + j * 0.21, 22, 0.09, 0.16, "railr", step=8)
        for x in (-3, 5, 13):
            m.box(x, 1.6, 0.15 + j * 0.31, 0.16, 2.6, 0.15 - j * 0.1, "woodd")
    ibeams(m, 24.0, 2.0, 8, 3, 5, 0)
    plates(m, -21, -4.0, 8, 2.6, 5)
    plates(m, 14, -4.2, 8, 2.6, 3)
    for x, z in ((-9.5, 0.15), (-9.5, 0.51), (-5.0, 0.15)):   # hollow slabs
        m.box(x, -4.4, z, 4.0, 1.5, 0.24, "conc").box(x, -4.4, z + 0.24, 0.12, 1.5, 0.12, "woodd")
    m.container(25, -4.6, 0.15, "signal", 2)
    # house of the crane drivers and the riggers, with their slings
    block(m, -22.0, -11.0, 13, 3.6, 3.4, "brickw", 1, "nsw", 2.6, 1.3, 1.5, units=1, skip={"n": [1]})
    m.door("x", -9.2, -23.2, 1.1, 2.1, "green")
    for i in range(6):
        m.tube((-13.6 + i * 0.5, -12.4, 1.9), (-13.6 + i * 0.5, -12.4, 0.5), 0.03, "steel", seg=5)
    m.box(-12.4, -12.4, 1.9, 3.4, 0.12, 0.12, "steel", bottom=True).box(-14, -12.4, 0.15, 0.1, 0.1, 1.8, "steel").box(-10.8, -12.4, 0.15, 0.1, 0.1, 1.8, "steel")
    board(m, 4.0, -12.2, 3.0, 1.5)
    floodmast(m, 28.6, -11.6, 18)
    floodmast(m, -28.4, 11.2, 18)
    return m


@model
def loco_shed():
    """Engine shed with an inspection pit, water tower, sand tower, fuel. Its track comes from the west, see Rails.spur()."""
    m = Model("loco_shed")
    m.slab(84, 22, "slabd")
    X, Y, W, D, H, T = 16.0, 4.0, 40, 12.6, 8.2, 5.4    # T: the track inside
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    for y, o in ((y0, -1), (y1, 1)):   # brick with tall arched windows, open to the west
        m.box(X, y - o * 0.2, 0.15, W, 0.4, H, "brick", step=4).box(X, y - o * 0.2, 0.15, W + 0.1, 0.56, 0.8, "concd", step=5)
        pilasters(m, "x", y, o, x0 + 0.4, x1 - 0.4, 7, 0.95, H - 1.4, "brick")
        arches(m, "x", y, o, x0 + 0.4, x1 - 0.4, 1.9, 5.0, 7, 2.6)
    m.box(x1 - 0.2, Y, 0.15, 0.4, D - 0.8, H, "brick", step=4)
    arches(m, "y", x1, 1, y0 + 0.8, y1 - 0.8, 1.9, 5.0, 3, 2.4)
    for a, b in ((y0 + 0.4, T - 2.5), (T + 2.5, y1 - 0.4)):
        m.box(x0 + 0.2, (a + b) / 2, 0.15, 0.4, b - a, H, "brick", step=4)
    m.box(x0 + 0.2, T, 6.0, 0.4, 5.0, H - 5.85, "brick", bottom=True, step=3).box(x0 + 0.1, T, 5.85, 0.6, 5.5, 0.3, "concl", bottom=True)
    arches(m, "y", x0, -1, y0 + 0.8, T - 3.2, 1.9, 4.6, 1, 2.4)
    text(m, "ДЕПО", "y", x0 - 0.02, -1, T, 6.7, 0.9, "frame")
    slate(m, X, Y, H + 0.15, W, D, 3.0, "roofl", "brick", 0.6)
    lantern(m, X, Y, H + 2.3, 26, 3.6, 2.2, c="rust", roof="roofl")
    for o in (-1, 1):   # the leaves of the gate stand open
        oo = m.push(x0 - 0.1, T + o * 2.45, 0.15, 180 - o * 80)
        m.box(1.2, 0, 0.05, 2.4, 0.1, 5.5, "maching", bottom=True, step=3)
        for z in (0.2, 2.6, 5.1):
            m.box(1.2, 0, z, 2.3, 0.18, 0.14, "maching", bottom=True)
        m.pop(oo)
    m.box(X - 1, T, 0.15, 30, 1.1, 0.012, "black", step=8)   # the pit, with lamps
    for s in (-1, 1):
        m.box(X - 1, T + s * 0.6, 0.15, 30, 0.1, 0.03, "steel", step=8)
        for i in range(10):
            m.lampbox(X - 14 + i * 2.9, T + s * 0.5, 0.163, 0.5, 0.05, 0.02)
    for i in range(4):   # cupboards and wheelsets along the wall
        m.cabinet(x0 + 6 + i * 7, y0 + 0.9, 0.15, 1.0, 180)
    for i in range(3):
        o = m.push(x0 + 10 + i * 4.6, y0 + 1.9, 0.15, 90)
        wheelset(m, 0, 0, 0.525)
        m.pop(o)
    # water tower of brick with a tank in timber
    wx, wy = -14.5, -4.2
    m.cyl(wx, wy, 0.1, 2.5, 0.8, "concd", seg=24).cyl(wx, wy, 0.9, 2.1, 10.6, "brick", r2=1.9, seg=24).cyl(wx, wy, 11.5, 2.0, 0.9, "brickd", r2=2.9, seg=24)
    m.cyl(wx, wy, 12.4, 3.0, 4.2, "plka", seg=24).cyl(wx, wy, 12.4, 3.1, 0.2, "concl", seg=24).cyl(wx, wy, 14.4, 3.04, 0.1, "steel", seg=24).cyl(wx, wy, 16.6, 3.5, 1.8, "roofr", r2=0.4, seg=24).cyl(wx, wy, 18.4, 0.4, 0.7, "galv", seg=12).cyl(wx, wy, 19.1, 0.6, 0.4, "galv", 0.05, seg=12)
    for k in range(4):
        t = k * PI / 2 - PI / 2 - 0.5
        for z in (3.6, 8.0):
            o = m.push(wx + math.cos(t) * 2.02, wy + math.sin(t) * 2.02, 0, math.degrees(t) + 90)
            m.box(0, 0.05, z - 0.1, 1.0, 0.3, 1.9, "concl", bottom=True).pane("x", -0.11, -1, 0, z, 0.74, 1.6, 0.0, 2 * 16 + 4)
            m.pop(o)
    # sand tower with its hopper and the pipe to the engines
    sx, sy = -24.0, -2.6
    for a in (-1, 1):
        for b in (-1, 1):
            m.tube((sx + a * 1.5, sy + b * 1.5, 0.1), (sx + a * 1.1, sy + b * 1.1, 7.4), 0.13, "steel", seg=6)
        m.tube((sx + a * 1.5, sy - 1.5, 0.6), (sx + a * 1.15, sy + 1.15, 6.6), 0.05, "steel", seg=4).tube((sx - 1.5, sy + a * 1.5, 0.6), (sx + 1.15, sy + a * 1.15, 6.6), 0.05, "steel", seg=4)
    m.cyl(sx, sy, 5.2, 0.3, 2.0, "oil", r2=1.6, seg=20).cyl(sx, sy, 7.2, 1.6, 4.0, "oil", seg=20).cyl(sx, sy, 11.2, 1.7, 0.9, "galv", r2=0.2, seg=20)
    m.ladder(sx, sy - 1.72, 0.4, 11.4).pipe([(sx, sy, 5.3), (sx, sy + 1.6, 5.2), (sx, sy + 4.0, 5.9), (sx, sy + 4.6, 5.5)], 0.12, "steel", 8)
    m.box(sx + 4.0, sy - 1.6, 0.15, 3.6, 3.4, 3.0, "brickw").hull([(sx + 4.0 + a, sy - 1.6 + b, z) for a, z in ((-2.0, 3.15), (2.0, 3.15), (2.0, 3.35), (-2.0, 4.1)) for b in (-1.9, 1.9)], "roofl").door("x", sy - 3.3, sx + 4.0, 1.4, 2.1, "green", out=-1)
    # fuel: two tanks in their basin, the pump
    for i in range(2):
        tank_v(m, -36.5 + i * 5.4, -6.6, 2.1, 4.6, "oil")
    for x, y, a, b in ((-33.8, -10.2, 12.4, 0.2), (-33.8, -3.6, 12.4, 0.2), (-40.0, -6.9, 0.2, 6.6), (-27.8, -6.9, 0.2, 6.6)):
        m.box(x, y, 0.15, a, b, 0.7, "conc")
    m.cbox(-31.2, -1.6, 0.15, 1.0, 0.7, 1.7, "locor", 0.05).box(-31.2, -1.24, 1.1, 0.7, 0.03, 0.5, "frame")
    for i in range(4):
        m.tube((-38 + i * 0.7, -2.4, 0.45), (-38 + i * 0.7, -1.5, 0.45), 0.3, ("locor", "signal", "rust", "locog")[i], seg=12)
    # offices and the rest room of the drivers
    block(m, 24.0, -6.9, 16, 5.6, 6.8, "brickw", 2, "swe", 2.7, 1.4, 1.6, units=2, band="brick", skip={"s": [2]})
    entrance(m, "x", -9.7, -1, 23.6, 1.6, 2.3)
    canopy(m, "x", -9.7, -1, 23.6, 2.8, 1.3, 3.1, False)
    for i in range(2):   # sleepers for repairs
        for k in range(4):
            m.box(5 + i * 3.4, -7.6, 0.15 + k * 0.24, 2.7, 1.8, 0.2, "creo", bottom=True, step=4)
    floodmast(m, -40.4, 9.6, 17)
    mast(m, 38.6, -9.6, 10)
    return m


# =================================================================== along the line ==
@model
def rail_tie():
    """Concrete sleeper with the plates, clips and bolts that hold the rails. Rail foot at z = 0."""
    m = Model("rail_tie", ao_ground=False)
    prof = [(-1.35, -0.08), (-1.0, -0.025), (-0.55, -0.025), (-0.3, -0.08), (0.3, -0.08), (0.55, -0.025), (1.0, -0.025), (1.35, -0.08)]
    w = 0.085
    for (xa, za), (xb, zb) in zip(prof, prof[1:]):
        m._face([(xa, -w, za), (xb, -w, zb), (xb, w, zb), (xa, w, za)], "sleeper")
        for s in (-1, 1):
            q = [(xa, s * 0.135, -0.22), (xb, s * 0.135, -0.22), (xb, s * w, zb), (xa, s * w, za)]
            m._face(q if s < 0 else q[::-1], "sleeper")
    for s in (-1, 1):
        q = [(s * 1.35, -0.135, -0.22), (s * 1.35, 0.135, -0.22), (s * 1.35, w, -0.08), (s * 1.35, -w, -0.08)]
        m._face(q if s > 0 else q[::-1], "sleeper")
        m.box(s * GAUGE, 0, -0.025, 0.36, 0.15, 0.025, "railr")
        for k in (-1, 1):
            m.box(s * GAUGE + k * 0.115, 0, 0, 0.07, 0.09, 0.035, "under").cyl(s * GAUGE + k * 0.12, 0, 0.035, 0.02, 0.05, "steel", seg=5)
    return m


@model
def rail_tie_wood():
    """Old sleeper soaked in creosote, with spikes."""
    m = Model("rail_tie_wood", ao_ground=False)
    m.box(0, 0, -0.2, 2.75, 0.25, 0.175, "creo", step=1.4)
    for s in (-1, 1):
        m.box(s * GAUGE, 0, -0.025, 0.34, 0.16, 0.025, "railr")
        for k in (-1, 1):
            m.box(s * GAUGE + k * 0.09, 0.03 * k, 0, 0.05, 0.035, 0.035, "under")
    return m


@model
def rail_buffer():
    """Buffer stop of old rails with a red and white beam, across the end of a track. Wagons come from -Y."""
    m = Model("rail_buffer")
    for s in (-1, 1):
        x = s * GAUGE
        m.tube((x, -0.2, 0.0), (x, 0.25, 1.25), 0.07, "railr", seg=6).tube((x, 2.0, 0.0), (x, 0.3, 1.05), 0.07, "railr", seg=6).box(x, 1.0, 0.0, 0.13, 2.6, 0.12, "railr")
        m.tube((s * 0.9, -0.2, 1.06), (s * 0.9, 0.1, 1.06), 0.17, "under", seg=12)
    m.box(0, 0.2, 0.82, 2.5, 0.26, 0.46, "frame", bottom=True)
    for k in range(4):
        m._face([(-1.25 + k * 0.66, 0.06, 0.84), (-1.0 + k * 0.66, 0.06, 0.84), (-0.75 + k * 0.66, 0.06, 1.26), (-1.0 + k * 0.66, 0.06, 1.26)], "locor")
    for i in range(6):   # heap of gravel behind it
        m.hull([(m.rnd.uniform(-1.3, 1.3), 1.4 + m.rnd.uniform(-0.2, 1.8), m.rnd.uniform(-0.3, 0.5)) for _ in range(9)], "ballast")
    return m


@model
def rail_signal():
    """Colour-light mast: green, yellow, red from the top, below them yellow and white. It faces -Y, the game puts in the
    lights (RailView.LAMPS)."""
    m = Model("rail_signal")
    m.box(0, 0, -0.5, 0.7, 0.7, 0.75, "concd").cyl(0, 0, 0.25, 0.1, 6.6, "concl", 0.08, seg=10, layer="conc")
    for z, n in ((5.15, 3), (3.85, 2)):
        h = n * 0.36 + 0.16
        m.cbox(0, -0.16, z, 0.44, 0.16, h, "black", 0.06).cbox(0, -0.13, z - 0.1, 0.62, 0.02, h + 0.2, "black", 0.0)
        for i in range(n):
            zz = z + 0.26 + i * 0.36
            m.tube((0, -0.25, zz), (0, -0.24, zz), 0.12, "framed", seg=12)
            for a in range(7):   # hoods
                t0, t1 = PI * a / 7 * 1.1 - 0.16, PI * (a + 1) / 7 * 1.1 - 0.16
                q = [(math.cos(t) * 0.145, y, zz + math.sin(t) * 0.145) for t, y in ((t0, -0.24), (t1, -0.24), (t1, -0.5), (t0, -0.5))]
                m._face(q, "black")
                m._face(q[::-1], "black")
    m.box(0, -0.12, 2.9, 0.5, 0.03, 0.42, "frame", bottom=True).box(0, -0.12, 2.1, 0.34, 0.03, 0.72, "frame", bottom=True)
    text(m, "Н", "x", -0.145, -1, 0, 2.98, 0.2, "black")
    m.cbox(0.55, 0.1, -0.2, 0.5, 0.4, 0.95, "grey", 0.04).ladder(0, 0.24, 0.1, 6.4, 0, 1)
    m.box(0, 0.5, 4.2, 0.8, 0.7, 0.04, "diamond", bottom=True).rail([(-0.4, 0.2, 4.24), (-0.4, 0.85, 4.24), (0.4, 0.85, 4.24), (0.4, 0.2, 4.24)], 0.95, "steel", posts=True)
    return m


@model
def rail_km():
    """Kilometre post with its two plates."""
    m = Model("rail_km")
    m.box(0, 0, -0.3, 0.16, 0.16, 2.6, "concl").box(0, 0, 0.1, 0.18, 0.18, 0.3, "black")
    for s, t in ((-1, "14"), (1, "15")):
        o = m.push(0, 0, 0, 90 * s)
        m.box(0, -0.1, 1.95, 0.55, 0.02, 0.36, "signal", bottom=True)
        text(m, t, "x", -0.115, -1, 0, 2.03, 0.15, "frame")
        m.pop(o)
    return m


@model
def rail_pole():
    """Telegraph pole on a concrete foot, with two arms and their insulators. The line runs along Y."""
    m = Model("rail_pole")
    m.box(0.2, 0, -0.5, 0.22, 0.2, 2.6, "conc").cyl(0, 0, -0.1, 0.13, 8.0, "creo", 0.09, seg=9)
    for z in (0.7, 1.6):
        m.cyl(0.08, 0, z, 0.24, 0.07, "rust", seg=8)
    for z in (7.2, 6.5):
        m.box(0, 0.1, z, 2.2, 0.1, 0.12, "creo", bottom=True)
        for x in (-0.95, -0.4, 0.4, 0.95):
            m.cyl(x, 0.1, z + 0.12, 0.015, 0.1, "steel", seg=4).cyl(x, 0.1, z + 0.2, 0.05, 0.12, "frame", 0.035, seg=8)
    return m


@model
def rail_switch():
    """Point machine with its rods, beside the blades. The track runs along Y, the machine stands at +X. Rail foot at z = 0."""
    m = Model("rail_switch")
    m.box(1.55, 0, -0.2, 0.9, 1.0, 0.14, "creo").cbox(1.6, 0, -0.06, 0.62, 0.9, 0.3, "under", 0.05).cbox(1.6, 0.1, 0.24, 0.4, 0.4, 0.1, "under", 0.03)
    for y in (-0.16, 0.16):
        m.box(0.45, y, -0.05, 1.8, 0.05, 0.04, "steel", bottom=True)
    return m.box(0, -0.3, -0.06, 2.9, 0.24, 0.05, "creo").box(0, 0.3, -0.06, 2.9, 0.24, 0.05, "creo")


# ============================================================ stops of the works railway ==
STOP = 1.95      # from the back edge of a stop to the middle of its track, as RailNet.GAP


@model
def rail_platform():
    """Goods platform of the works railway: a concrete deck at the height of a wagon floor, a ramp for the forklifts at the
    front, a short canopy and a hand crane. Its track runs STOP metres behind the back edge (+Y)."""
    m = Model("rail_platform")
    W, D, H = 26.0, 8.0, 1.1
    y0, y1 = -D / 2, D / 2
    deck0 = y0 + 2.6
    m.box(0, (deck0 + y1) / 2, 0, W, y1 - deck0, H, "concd", top="pour", step=4)
    m.box(0, y1 - 0.15, H, W, 0.3, 0.04, "yellow", bottom=True)   # yellow edge
    m.box(0, y1 - 0.02, 0.2, W, 0.06, H - 0.25, "concd")
    for i in range(14):   # rubbing timbers along the edge
        m.box(-W / 2 + 1.0 + i * (W - 2.0) / 13, y1 + 0.04, 0.35, 0.2, 0.12, 0.6, "creo")
    m.hull([(x, y, z) for x in (-4.5, 4.5) for y, z in ((y0, 0.0), (deck0 + 0.05, 0.0), (deck0 + 0.05, H))], "pour")   # ramp
    for s in (-1, 1):
        m.rail([(s * 4.6, y0 + 0.3, 0.25), (s * 4.6, deck0, H + 0.02)], 0.95, "steel", posts=True)
        m.box(s * 8.75, deck0 - 0.6, 0, 8.5, 1.2, 0.15, "pourd")   # steps of the front
    for x in range(-12, 13, 3):   # bollards at the foot of the front wall
        if abs(x) > 5:
            m.cyl(x, deck0 - 0.25, 0, 0.11, 0.9, "yellow", seg=8)
    # light canopy over the middle of the deck
    X0, X1, Z = -6.5, 6.5, 4.6
    for x in (X0 + 0.3, 0.0, X1 - 0.3):
        m.box(x, deck0 + 0.6, H, 0.2, 0.2, Z - H, "framed")
        m.box(x, (deck0 + y1) / 2 + 0.3, Z - 0.35, 0.16, y1 - deck0 + 0.6, 0.3, "framed")
    m.hull([(x, y, z) for x in (X0, X1) for y, z in ((deck0 + 0.2, Z + 0.25), (y1 + 0.5, Z - 0.05), (deck0 + 0.2, Z + 0.15), (y1 + 0.5, Z - 0.15))], "siding")
    m.lampbox(-3.0, y1 - 0.9, Z - 0.42, 0.6, 0.22, 0.08).lampbox(3.0, y1 - 0.9, Z - 0.42, 0.6, 0.22, 0.08)
    # hand jib crane of 3 t at the east end
    cx, cy = 10.6, y1 - 1.0
    m.cyl(cx, cy, H, 0.22, 5.2, "yellow", 0.18, seg=12)
    m.box(cx - 1.6, cy, H + 4.9, 4.4, 0.24, 0.32, "yellow").tube((cx - 0.1, cy, H + 3.3), (cx - 3.4, cy, H + 5.0), 0.05, "yellow", seg=6)
    m.cbox(cx - 3.0, cy, H + 4.6, 0.4, 0.4, 0.3, "grey", 0.03).tube((cx - 3.0, cy, H + 4.6), (cx - 3.0, cy, H + 2.4), 0.02, "black", seg=4, caps=False)
    m.cbox(cx - 3.0, cy, H + 2.15, 0.3, 0.2, 0.3, "yellow", 0.03)
    text(m, "ПЛАТФОРМА 2", "x", y0 + 2.55, -1, -9.0, 0.4, 0.32, "white")
    m.note("door", 0, y0, 0, w=8.0, car=1)
    return m


@model
def rail_gantry():
    """Gantry crane of the works railway for guns and armour: its craneway runs along the loading strip and on the far side
    of the track, which lies STOP metres behind the back edge (+Y)."""
    m = Model("rail_gantry")
    W, D = 24.0, 12.0
    y0, y1 = -D / 2, D / 2
    m.box(0, 0, 0, W, D, 0.12, "concd", top="pour", step=4)
    far = y1 + STOP + 3.4
    craneway(m, -W / 2 + 0.4, W / 2 - 0.4, y0 + 0.5, far)
    gantry(m, "a", -4.0, y0 + 0.5, far, 9.8, over=2.2, w=6.0, tag="32 т", c="yellow", run=[-8.5, 8.5])
    for x, k in ((6.5, 3), (9.5, 2)):   # timbers and chocks for the loads
        for i in range(k):
            m.box(x, -1.0 + i * 0.9, 0.12, 0.3, 3.2, 0.25, "creo")
    m.note("door", 0, y0, 0, w=10.0, car=1)
    return m
