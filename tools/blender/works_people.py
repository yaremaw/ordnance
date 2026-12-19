"""Headquarters, housing, canteen, design bureau and the service buildings. See works.py."""
import math

from mathutils import Vector

from buildings import hedge, tank_v, text, transformer, tree
from halls import bunting, gantry, ibeams, mast, plates
from kit import Model
from plant_kit import (air_tanks, belt, fan, fire_post, gatehouse, kiosk, lane, scrap_bins)
from stroy import (arches, coal_heap, block, canopy, car, chimney, crown, deflector, entrance, fence, gates, grow, hipped,
                   lantern, lean_to, pilasters, row, shells, slate, steps, wins)
from works import model
from works_arms import flat


def flag(m, x, y, h=9.0):
    m.cyl(x, y, 0.1, 0.3, 0.35, "concl", seg=14).cyl(x, y, 0.1, 0.07, h, "steell", 0.045, seg=10).ball(x, y, h + 0.15, 0.12, "brass", 10, 8)
    for i in range(6):
        x0, x1 = x + 0.06 + i * 0.32, x + 0.38 + i * 0.32
        y0, y1 = y + 0.14 * math.sin(i * 1.1), y + 0.14 * math.sin(i * 1.1 + 1.1)
        for za, zb, c in ((h - 1.9, h - 1.3, "cream"), (h - 1.3, h - 0.7, "signal")):
            m._face([(x0, y0, za), (x1, y1, za), (x1, y1, zb), (x0, y0, zb)], c, layer="canvas")
            m._face([(x0, y0, zb), (x1, y1, zb), (x1, y1, za), (x0, y0, za)], c, layer="canvas")
    return m


def seat(m, x, y, l=1.6, rz=0):
    o = m.push(x, y, 0.15, rz)
    for s in (-1, 1):
        m.box(s * l * 0.4, 0, 0, 0.12, 0.5, 0.42, "concl")
    for k in (-0.15, 0.05, 0.2):
        m.box(0, k, 0.42, l, 0.12, 0.05, "wood", bottom=True)
    return m.pop(o)


@model
def hq():
    """The works management: three floors, a portico with columns and a clock."""
    m = Model("hq")
    m.slab(27, 20, "slabl")
    x, y, w, d, h = 0.0, 3.0, 23.0, 10.4, 12.0
    y0 = y - d / 2
    block(m, x, y, w, d, h, "rendery", 3, "new", 2.7, 1.35, 2.0, "plinth", roof=False)
    fh = h / 3
    for k in range(3):
        z = 0.15 + k * fh + 1.15
        for a, b, n in ((x - w / 2 + 0.6, -4.4, 3), (4.4, x + w / 2 - 0.6, 3)):
            if k == 0:
                arches(m, "x", y0, -1, a, b, z, 2.1, n, 1.35, "rendery", "concl")
            else:
                wins(m, "x", y0, -1, a, b, z, 2.1, n, 1.35)
        if k:
            wins(m, "x", y0, -1, -3.9, 3.9, z, 2.2, 5, 1.1)
    m.box(x, y, 0.15 + fh - 0.12, w + 0.24, d + 0.24, 0.3, "concl", bottom=True, step=6)
    for a, b in ((x - w / 2 + 0.3, -4.4), (4.4, x + w / 2 - 0.3)):
        pilasters(m, "x", y0, -1, a, b, 3, 0.3 + fh, fh * 2 - 0.2, "concl", w=0.5, d=0.16)
    for s in (-1, 1):
        pilasters(m, "y", x + s * w / 2, s, y0 + 0.3, y0 + d - 0.3, 3, 0.3 + fh, fh * 2 - 0.2, "concl", w=0.5, d=0.16)
    crown(m, x, y, w, d, 0.15 + h, sides="swe")
    hipped(m, x, y, 0.8 + h, w, d, 2.6, "roofr", 0.6)
    # portico over two floors
    p0 = y0 - 2.2
    m.box(0, y0 - 1.2, 0.1, 9.6, 2.9, 0.75, "concl")
    for k in range(4):
        m.box(0, p0 - 0.6 - k * 0.34, 0.1, 8.2, 0.4, 0.62 - k * 0.15, "concl")
    for i in range(6):
        a = -4.0 + i * 1.6
        m.box(a, p0, 0.85, 0.8, 0.8, 0.22, "concl").cyl(a, p0, 1.07, 0.33, 6.7, "renderw", 0.27, seg=18).cyl(a, p0, 7.7, 0.3, 0.25, "concl", 0.45, seg=18).box(a, p0, 7.95, 0.92, 0.92, 0.16, "concl", bottom=True)
    m.box(0, y0 - 1.15, 8.1, 9.8, 3.1, 0.8, "renderw", bottom=True).box(0, y0 - 1.15, 8.9, 10.2, 3.5, 0.16, "concl", bottom=True)
    za, zb, yf = 9.06, 10.9, y0 - 2.6
    m._face([(-4.9, yf, za), (4.9, yf, za), (0, yf, zb)], "renderw")
    for s in (-1, 1):
        q = [(0, yf - 0.25, zb + 0.12), (s * 5.3, yf - 0.25, za - 0.02), (s * 5.3, y0, za - 0.02), (0, y0, zb + 0.12)]
        m.quad(*(q if s < 0 else q[::-1]), "roofr")
    m.box(0, yf - 0.1, 8.95, 10.3, 0.24, 0.14, "concl")
    m.tube((0, yf + 0.02, 9.75), (0, yf - 0.06, 9.75), 0.56, "framed", seg=24).tube((0, yf - 0.05, 9.75), (0, yf - 0.08, 9.75), 0.5, "frame", seg=24)   # the clock
    m.tube((0, yf - 0.1, 9.75), (0.0, yf - 0.1, 10.13), 0.03, "black", seg=4).tube((0, yf - 0.1, 9.75), (0.24, yf - 0.1, 9.62), 0.035, "black", seg=4)
    for a in (-3.2, 0, 3.2):
        entrance(m, "x", y0, -1, a, 1.7 if a == 0 else 1.2, 2.5, 0.85, "woodd")
    for a in (-1.6, 1.6):
        m.lampbox(a, y0 - 0.2, 3.4, 0.25, 0.25, 0.4)
    for a in (-8, 8):
        m.box(a, y + 1, 13.2, 0.9, 1.2, 2.2, "brick").box(a, y + 1, 15.4, 1.1, 1.4, 0.16, "concl", bottom=True)
    flag(m, 10.6, -7.6, 10)
    for a, b in ((-13, -5.4), (5.4, 9.6)):
        grow(m, a, -9.2, b, -5.2)
    for a in (-11.6, -8.8, 7.2):
        tree(m, a, -7.4, 1.35)
    hedge(m, -12.6, -5.8, -5.6, 0.6, 0.6, 0.3)
    hedge(m, 5.8, 9.2, -5.6, 0.6, 0.6, 0.3)
    for a in (-4.0, 4.0):
        seat(m, a, -8.6)
    return m


# =========================================================== service buildings ==
@model
def boiler_house():
    """Coal comes over the belt into the bunkers, hot water leaves through the pipes at the side."""
    m = Model("boiler_house")
    m.slab(34, 26, "slabd")
    x, y, w, d, h = -5.0, 3.0, 20, 13, 10.4
    m.main = (x, y, w, d)
    m.box(x, y, 0.15, w, d, h, "brick", step=4).box(x, y, 0.15, w + 0.2, d + 0.2, 1.1, "plinth", step=5)
    slate(m, x, y, h + 0.15, w, d, 2.4, "roofl", "brick")
    lantern(m, x, y, h + 1.9, 13, 3.6, 1.8)
    for yy, o in ((y - d / 2, -1), (y + d / 2, 1)):
        pilasters(m, "x", yy, o, x - w / 2 + 0.4, x + w / 2 - 0.4, 5, 1.25, h - 1.9, "brickl")
        arches(m, "x", yy, o, x - w / 2 + 0.4, x + w / 2 - 0.4, 2.0, 6.6, 5, 2.3, skip=(0,) if o < 0 else ())
    arches(m, "y", x - w / 2, -1, y - d / 2 + 0.5, y + d / 2 - 0.5, 2.0, 6.6, 3, 2.3)
    gates(m, "x", y - d / 2, x - w / 2 + 2.3, 3.0, 3.6, "maching")
    # coal: store, belt, tower
    coal_heap(m, 11.2, -4.5, 8.8, 8.4, 2.3)
    for p in ((11.2, 0.0, 9.6, 0.35), (15.9, -4.4, 0.35, 9.2), (6.5, -4.4, 0.35, 9.2)):
        m.box(p[0], p[1], 0.1, p[2], p[3], 1.9, "conc")
    belt(m, (13.6, 1.6, 0.6), (4.2, 1.6, 9.6), 1.8, 2.0, legs=2)
    m.box(3.6, 1.6, h + 0.4, 3.0, 3.2, 3.4, "siding").box(3.6, 1.6, h + 3.8, 3.3, 3.5, 0.14, "galv", bottom=True).pane("y", 5.1, 1, 1.6, h + 1.8, 2.2, 1.2, 0.03, 3 * 16 + 1)
    # smoke: draught fans, flue and the stack
    for k in (-9.5, -4.5):
        fan(m, k, 10.5, 0.15, 180, 1.3, 0)
        m.pipe([(k - 0.6, 10.5, 2.2), (k - 0.6, 10.5, 4.6), (4.6, 11.0, 4.6)], 0.55, "rust", 12, flange=2.4)
    chimney(m, 6.4, 10.2, 1.35, 38, True)
    # water: softening tanks and the pipes out to the halls
    for k in (0, 2.6):
        tank_v(m, 11.4 + k, 6.2, 1.15, 4.0, "maching", ladder=False)
    for k, z in ((0, 1.0), (0.9, 1.0)):
        m.pipe([(-15.0, 4.4 + k, 3.4), (-16.2, 4.4 + k, 3.4), (-16.2, 4.4 + k, z), (-16.2, -11.8 - k, z), (-9.0, -11.8 - k, z)], 0.3, "galv", 12, flange=2.2)
    for yy in (2, -3, -8):
        m.box(-16.2, yy, 0.1, 0.9, 0.5, 0.6, "conc")
    kiosk(m, 0.8, -9.6, 0, "14")
    scrap_bins(m, 6.6, -11.2, 1, 3.2, 2.8)   # ash
    lane(m, [(-12.7, -12.0), (-12.7, -4.2)])
    fire_post(m, -5.0, -4.3)
    m.part("lv2")
    row(m, deflector, x - 8, y - 4.2, x + 4, y - 4.2, 3, h + 0.9, 0.45, 1.7)
    m.part("lv3")
    row(m, deflector, x - 8, y + 4.2, x + 4, y + 4.2, 3, h + 0.9, 0.45, 1.7)
    m.part("body")
    return m


@model
def repair_shop():
    m = Model("repair_shop")
    m.slab(30, 22)
    x, y, w, d, h = -3.0, 4.0, 22, 12, 6.8
    m.main = (x, y, w, d)
    m.box(x, y, 0.15, w, d, h, "brickw", step=4).box(x, y, 0.15, w + 0.2, d + 0.2, 1.0, "plinth", step=5)
    flat(m, x, y, h + 0.15, w, d)
    for k in range(3):
        lantern(m, x - 7 + k * 7, y, h + 0.3, 9, 3.2, 1.6, along="y")
    pilasters(m, "x", y - d / 2, -1, x - w / 2 + 0.3, x + w / 2 - 0.3, 4, 1.15, h - 1.2, "brick", w=0.6, d=0.2)
    for i in range(4):
        a = x - w / 2 + 0.3 + (w - 0.6) * (i + 0.5) / 4
        if i < 3:
            gates(m, "x", y - d / 2, a, 4.0, 4.4, "signal")
            text(m, str(i + 1), "x", y - d / 2 - 0.02, -1, a, 5.5, 0.8, "framed")
        else:
            wins(m, "x", y - d / 2, -1, a - 2, a + 2, 1.8, 3.2, 1, 3.6, "framed")
    wins(m, "x", y + d / 2, 1, x - w / 2 + 0.6, x + w / 2 - 0.6, 1.8, 3.2, 6, 2.6, "framed")
    wins(m, "y", x - w / 2, -1, y - d / 2 + 0.6, y + d / 2 - 0.6, 1.8, 3.2, 3, 2.6, "framed")
    block(m, 11.0, 5.0, 5.6, 9.6, 6.2, "brick", 2, "sne", 2.6, units=1, skip={"s": [0]})
    entrance(m, "x", 0.2, -1, 9.7, 1.1, 2.1)
    # crane track out of the hall over the yard
    for s in (-1, 1):
        m.box(x - 7 + s * 2.6, -4.6, 5.0, 0.3, 6.8, 0.5, "yellow", bottom=True)
        for yy in (-7.6, -3.4):
            m.box(x - 7 + s * 2.6, yy, 0.1, 0.36, 0.36, 4.9, "conc")
    m.box(x - 7, -5.6, 5.5, 5.8, 0.5, 0.5, "yellow", bottom=True).cbox(x - 7, -5.6, 4.9, 0.7, 0.6, 0.6, "machineb", 0.05).tube((x - 7, -5.6, 4.9), (x - 7, -5.6, 2.4), 0.03, "black", seg=4)
    m.cbox(x - 7, -5.6, 0.6, 2.2, 1.2, 1.1, "maching", 0.1).tube((x - 8.4, -5.6, 1.1), (x - 5.6, -5.6, 1.1), 0.3, "steel", seg=14)   # gearbox
    for a in (-0.7, 0.7):
        m.box(x - 7 + a, -5.6, 0.15, 0.3, 1.6, 0.46, "woodd")
    scrap_bins(m, 9.8, -8.6, 2, 3.0, 3.0)
    air_tanks(m, 3.0, -8.8, 1)
    for i in range(2):
        m.pallet(-2.0 + i * 1.6, -8.8, 0.15, ("steel", "rust")[i], 0.5)
    fire_post(m, 6.6, -2.4)
    m.part("lv2")
    row(m, deflector, x - 9, y + 4.6, x + 9, y + 4.6, 4, h + 0.3, 0.4, 1.4)
    m.part("lv3")
    row(m, deflector, x - 9, y - 4.6, x + 9, y - 4.6, 4, h + 0.3, 0.4, 1.4)
    m.part("body")
    return m


@model
def motor_pool():
    m = Model("motor_pool")
    m.slab(42, 30, "slabd")
    # open garages under one long roof
    x, y, w, d, h = -4.0, 9.0, 32, 9.6, 5.4
    m.main = (x, y, w, d)
    m.box(x, y + d / 2 - 0.2, 0.1, w, 0.4, h + 0.9, "brickw", step=4)
    for i in range(9):
        a = x - w / 2 + w * i / 8
        m.box(a, y - d / 2 + 0.3, 0.1, 0.5, 0.5, h, "conc").box(a, y, h, 0.4, d, 0.5, "conc", bottom=True)
        if i in (0, 4, 8):
            m.box(a, y, 0.1, 0.35, d - 0.8, h, "brickw")
        if i < 8:
            text(m, str(i + 1), "x", y - d / 2 - 0.35, -1, a + 2, h + 0.12, 0.5, "framed")
    lo, hi = h + 0.55, h + 1.0
    m.hull([(x + a * (w / 2 + 0.4), yy, z) for a in (-1, 1) for yy, z in ((y - d / 2 - 0.3, lo), (y - d / 2 - 0.3, lo + 0.25), (y + d / 2 + 0.3, hi), (y + d / 2 + 0.3, hi + 0.25))], "roofl", bev=0)
    m.box(x, y - d / 2 - 0.2, h - 0.02, w + 0.4, 0.22, 0.75, "concl", bottom=True, step=5)
    # house of the dispatcher and washing place
    block(m, 16.6, 8.0, 7.4, 9.0, 7.2, "brickw", 2, "sne", 2.6, units=1, band="brick", skip={"s": [0]})
    entrance(m, "x", 3.5, -1, 14.8, 1.1, 2.1)
    wx, wy = 14.6, -6.0
    m.box(wx, wy, 0.1, 6.0, 10.0, 0.12, "conc").box(wx, wy, 0.2, 0.6, 9.0, 0.04, "grille")
    for s in (-1, 1):
        m.box(wx + s * 2.8, wy, 0.1, 0.25, 8.0, 2.6, "brickw")
        m.pipe([(wx + s * 2.4, wy - 3, 0.4), (wx + s * 2.4, wy - 3, 4.4), (wx, wy - 3, 4.6)], 0.08, "maching", 6).pipe([(wx + s * 2.4, wy + 3, 0.4), (wx + s * 2.4, wy + 3, 4.4), (wx, wy + 3, 4.6)], 0.08, "maching", 6)
    # fuel
    for a in (-17.6, -13.6):
        m.box(a, -9.0, 0.1, 1.6, 3.0, 0.22, "concl").cbox(a, -9.0, 0.32, 0.5, 0.7, 1.6, "frame", 0.06).cbox(a, -9.0, 1.92, 0.44, 0.62, 0.4, "warn", 0.06)
    tank_v(m, -18.6, -3.0, 1.5, 3.6, "cream", ladder=False)
    tank_v(m, -15.0, -3.0, 1.5, 3.6, "cream", ladder=False)
    m.box(-15.6, -9.0, 4.4, 8.0, 4.4, 0.3, "concl", bottom=True)
    for a in (-18.8, -12.4):
        m.box(a, -9.0, 0.1, 0.35, 0.35, 4.3, "concl")
    for i in range(6):   # stalls in the yard
        a = -8 + i * 3.4
        m.mark(a, -12, a, -5.4, 0.17, "frame", 0.12)
    for i in range(4):
        for j in range(3):
            m.cyl(-3.0 + i * 1.2, -1.0, 0.15 + j * 0.34, 0.54, 0.32, "rubber", seg=16)
    for a in (-20, 20):
        mast(m, a, -13.8, 10)
    fire_post(m, 11.9, 3.2)
    m.part("lv2").box(x - 8, y, hi + 0.2, 14, 2.0, 0.1, "galv", bottom=True)
    row(m, deflector, x - 15, y + 2, x, y + 2, 4, hi, 0.35, 1.1)
    m.part("lv3")
    row(m, deflector, x, y + 2, x + 15, y + 2, 4, hi, 0.35, 1.1)
    m.part("body")
    return m


@model
def open_store():
    m = Model("open_store")
    m.slab(44, 26)
    for yy in (-7.4, 8.6):
        for k in (-0.4, 0.4):
            m.box(-1, yy + k, 0.12, 40, 0.1, 0.08, "steel", step=10)
    gantry(m, "crane_a", -4, -7.4, 8.6, 8.4, 5.0, tag="12 t", run=[-9, 14])
    for i in range(4):
        for k in range(1 + (i % 2)):
            m.container(-17.6 + i * 2.9, 3.2, 0.15 + k * 2.62, ("maching", "rust", "machineb", "warn")[(i + k) % 4], 90)
    ibeams(m, 0.8, 4.8, 9, 3, 6)
    plates(m, 0.8, 0.0, 6, 2.6, 8)
    for k in range(4):   # pipes in a pyramid
        for i in range(6 - k):
            m.tube((7.6, 2.4 + i * 0.66 + k * 0.33, 0.6 + k * 0.57), (16.0, 2.4 + i * 0.66 + k * 0.33, 0.6 + k * 0.57), 0.32, "rust", seg=12)
    for r in range(2):   # sawn timber
        for k in range(5):
            m.box(11.8, -3.6 + r * 2.6, 0.3 + k * 0.42, 7.0, 1.9, 0.34, "wood", bottom=True)
            for a in (-2.6, 0, 2.6):
                m.box(11.8 + a, -3.6 + r * 2.6, 0.22 + k * 0.42, 0.12, 1.9, 0.09, "woodd")
    for i in range(6):   # cable drums
        a, b = -17.2 + i * 1.9, -3.8
        for s in (-0.5, 0.5):
            m.tube((a + s - 0.05, b, 1.05), (a + s + 0.05, b, 1.05), 0.9, "wood", seg=18)
        m.tube((a - 0.45, b, 1.05), (a + 0.45, b, 1.05), 0.6, "black", seg=16)
    gatehouse(m, 18.6, -10.0)
    for a in (-20.6, 20.6):
        mast(m, a, 11.6, 11)
    fence(m, [(-21.6, 12.6), (21.6, 12.6)], 2.2)
    lane(m, [(-19, -10.2), (14, -10.2)])
    fire_post(m, 15.4, -10.8)
    for lv, a in (("lv2", -17.6), ("lv3", -11.8)):
        m.part(lv).container(a, 3.2, 0.15 + 2.62, "cream", 90).part("body")
    return m


@model
def substation():
    m = Model("substation")
    m.slab(22, 16, "slabd")
    m.box(-3.4, -0.4, 0.1, 13.6, 13.0, 0.1, "ballast")
    for i in range(2):
        a = -7.0 + i * 6.6
        o = m.push(a, -1.6, 0)
        m.box(0, 0, 0.1, 4.4, 3.4, 0.35, "concd").cbox(0, 0, 0.5, 2.8, 1.8, 2.3, "grey", 0.08)
        for s in (-1, 1):
            for k in range(11):
                m.box(-1.3 + k * 0.26, s * 1.2, 0.8, 0.07, 0.55, 1.7, "grey")
        m.tube((-1.3, 0.5, 3.4), (1.3, 0.5, 3.4), 0.34, "grey", seg=14)
        for k in range(3):
            bx = -0.8 + k * 0.8
            for j in range(6):
                m.cyl(bx, -0.4, 2.85 + j * 0.2, 0.17, 0.08, "brickl", 0.1, seg=9, layer="plain")
            m.tube((bx, -0.4, 4.0), (bx * 1.6, 3.4, 7.2), 0.025, "black", seg=4)
        m.pop(o)
    m.box(-3.7, -1.6, 0.1, 0.35, 5.2, 4.4, "conc")
    for yy in (1.8, 5.4):   # portals with strings of insulators
        for a in (-10.0, -3.7, 2.6):
            for s in (-0.9, 0.9):
                m.tube((a, yy + s, 0.1), (a, yy, 8.4), 0.17, "conc", seg=6)
        m.truss((-10.0, yy, 8.2), (2.6, yy, 8.2), 0.6, "galv")
        for i in range(6):
            a = -8.6 + i * 2.1
            for j in range(5):
                m.cyl(a, yy, 6.9 + j * 0.2, 0.13, 0.1, "brickl", 0.06, seg=8, layer="plain")
    for i in range(6):
        a = -8.6 + i * 2.1
        m.tube((a, 1.8, 6.9), (a, 5.4, 6.9), 0.022, "black", seg=4)
        m.box(a, 3.6, 0.1, 0.2, 0.2, 2.4, "conc")
        for j in range(5):
            m.cyl(a, 3.6, 2.5 + j * 0.2, 0.15, 0.08, "brickl", 0.09, seg=8, layer="plain")
        m.tube((a, 3.6, 3.5), (a, 3.6, 6.9), 0.022, "black", seg=4)
    block(m, 7.6, 1.6, 5.4, 9.4, 4.2, "brickw", 1, "e", 2.6, units=1)
    for a in (6.2, 9.0):
        m.wbox("x", -3.1, -1, a, 0, 0.3, 1.6, 0.08, 2.5, "maching").wbox("x", -3.1, -1, a, 0.1, 1.7, 0.4, 0.02, 0.36, "yellow")
    pts = [(-10.6, -7.4, 0.15), (3.8, -7.4, 0.15), (3.8, 7.4, 0.15), (-10.6, 7.4, 0.15), (-10.6, -7.4, 0.15)]
    m.rail(pts, 2.0, "galv").rail(pts, 1.3, "galv")
    for a in (-8, -3.4, 1.2):
        m.box(a, -7.46, 1.0, 0.5, 0.03, 0.44, "yellow", bottom=True)
    for a, b in ((-10.2, 7.0), (9.9, -6.8)):
        m.cyl(a, b, 0.1, 0.13, 15, "steell", 0.03, seg=6)
    for lv, b in (("lv2", -5.4), ("lv3", 5.4)):
        m.part(lv)
        for k in range(3):
            m.cabinet(-8 + k * 1.6 + (6 if b > 0 else 0), b if b < 0 else 6.6, 0.15, 1.3)
        m.part("body")
    return m


@model
def water_tower():
    m = Model("water_tower")
    m.slab(11, 11, "slabl")
    m.cyl(0, 0, 0.1, 3.5, 1.4, "plinth", seg=8)
    m.cyl(0, 0, 1.5, 3.0, 16.0, "brick", 2.6, seg=16)
    for z in (5.6, 9.8, 14.0):
        m.cyl(0, 0, z, 3.05 - z * 0.022, 0.3, "concl", seg=16)
    for k in range(4):   # slit windows follow the stairs inside
        for j in range(3):
            t = math.pi / 2 * k + 0.35 * j
            z, r = 3.0 + j * 4.2, 2.96 - j * 0.1
            p, u = Vector((math.cos(t), math.sin(t), 0)), Vector((-math.sin(t), math.cos(t), 0))
            q = [p * (r + 0.06) + u * a + Vector((0, 0, zz)) for a, zz in ((-0.35, z), (0.35, z), (0.35, z + 1.7), (-0.35, z + 1.7))]
            m._face([tuple(v) for v in q], "blue", "glass", glass=17)
    m.cyl(0, 0, 16.6, 2.6, 1.6, "concl", r2=4.0, seg=24).cyl(0, 0, 18.2, 4.0, 5.2, "renderw", seg=28)
    for k in range(14):
        t = 2 * math.pi * k / 14
        m.box(math.cos(t) * 4.02, math.sin(t) * 4.02, 18.3, 0.24, 0.24, 5.0, "brick")
    m.cyl(0, 0, 23.4, 4.5, 0.3, "concl", seg=28).cyl(0, 0, 23.7, 4.4, 2.0, "roofr", r2=0.7, seg=28).cyl(0, 0, 25.6, 0.7, 1.1, "framed", seg=12).cyl(0, 0, 26.7, 0.95, 0.5, "roofr", r2=0.05, seg=12)
    m.cyl(0, 0, 27.1, 0.04, 2.4, "steell", seg=4)
    entrance(m, "x", -3.1, -1, 0, 1.0, 2.0, 0.3)
    m.box(0, -3.7, 3.2, 2.0, 1.6, 0.2, "concl", bottom=True)
    m.pipe([(2.6, 1.0, 0.6), (4.6, 1.0, 0.6), (4.6, -3.4, 0.6)], 0.2, "maching", 10, flange=1.4)
    for a in (4.6, -4.4):   # hydrants
        m.cyl(a, -4.4, 0.15, 0.2, 0.8, "warn", seg=12).ball(a, -4.4, 0.95, 0.2, "warn", 12, 6, half=True).tube((a - 0.34, -4.4, 0.75), (a + 0.34, -4.4, 0.75), 0.1, "warn", seg=8)
    tree(m, -4.2, 3.6, 1.2)
    return m


@model
def parking():
    m = Model("parking")
    m.slab(34, 24, "slabd")
    cols = ("cream", "maching", "machineb", "rust", "frame", "signal", "warn", "grey")
    for yy, rz in ((7.6, 180), (-1.2, 0)):
        for i in range(10):
            a = -13.6 + i * 2.75
            m.mark(a - 1.37, yy - 2.6, a - 1.37, yy + 2.6, 0.17, "frame", 0.12)
            if m.rnd.random() < 0.72:
                car(m, a + m.rnd.uniform(-0.12, 0.12), yy + m.rnd.uniform(-0.2, 0.2), rz + m.rnd.uniform(-2, 2), m.rnd.choice(cols))
    m.mark(-13.6 + 9.5 * 2.75, 5.0, -13.6 + 9.5 * 2.75, 10.2, 0.17, "frame", 0.12)
    grow(m, -15.6, 10.7, 13.4, 11.7)
    hedge(m, -15.2, 13.0, 11.2, 0.6, 0.7, 0.3)
    # bus stop of concrete and glass mosaic
    bx, by = -8.0, -8.6
    m.box(bx, by + 1.0, 0.15, 7.0, 0.3, 2.5, "panelb").box(bx - 3.4, by, 0.15, 0.3, 2.2, 2.5, "concl").box(bx + 3.4, by, 0.15, 0.3, 2.2, 2.5, "concl")
    m.hull([(bx + a, by + b, z) for a, z in ((-4, 3.1), (4, 3.1), (0, 2.6), (-4, 3.3), (4, 3.3), (0, 2.8)) for b in (-1.8, 1.5)], "concl", bev=0)
    m.box(bx, by + 0.6, 0.55, 5.6, 0.45, 0.1, "wood", bottom=True)
    for a in (-2.2, 0, 2.2):
        m.box(bx + a, by + 0.6, 0.15, 0.2, 0.4, 0.42, "concl")
    m.cyl(bx + 5.2, by - 1.0, 0.15, 0.05, 2.8, "steell", seg=6).box(bx + 5.2, by - 1.0, 2.3, 0.6, 0.05, 0.6, "yellow", bottom=True)
    # bicycles under a roof
    cx, cy = 6.4, -8.0
    for a in (-4, 0, 4):
        m.box(cx + a, cy + 1.0, 0.15, 0.1, 0.1, 2.4, "steel")
    q = [(cx - 4.6, cy - 1.2, 2.2), (cx + 4.6, cy - 1.2, 2.2), (cx + 4.6, cy + 1.2, 2.7), (cx - 4.6, cy + 1.2, 2.7)]
    m.quad(*q, "roofl").quad(*[(a, b, z - 0.1) for a, b, z in q[::-1]], "steel")
    for i in range(11):
        a = cx - 4.0 + i * 0.8
        c = m.rnd.choice(("black", "maching", "machineb", "rust"))
        for s in (-0.52, 0.52):
            m.tube((a - 0.02, cy + s, 0.48), (a + 0.02, cy + s, 0.48), 0.33, "black", seg=12)
        m.tube((a, cy - 0.5, 0.5), (a, cy - 0.05, 0.95), 0.025, c, seg=4).tube((a, cy - 0.05, 0.95), (a, cy + 0.5, 0.5), 0.025, c, seg=4).tube((a, cy - 0.1, 0.9), (a, cy + 0.42, 0.98), 0.025, c, seg=4)
    gatehouse(m, 15.2, -9.4)
    tree(m, 15.6, 4.0, 1.4)
    tree(m, 15.6, 9.0, 1.4)
    for a in (-16, 13.4):
        mast(m, a, -5.4 if a < 0 else -11, 8)
    return m
