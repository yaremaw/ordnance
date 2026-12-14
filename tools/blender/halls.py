"""The production, logistics and power buildings: large plants that open up and show the work inside.

Sizes match Defs.BUILDINGS in the game. Fronts face -Y. See interior.py for the parts.
"""
import math

from buildings import tank_v, text, transformer
from interior import (bench, cabin, cnc, crane, duct, engine, frame, furnace, hopper, lathe, monitor, oven, press, rack,
                      robot, rollers, skylights, stand, stillage, turbine_set, walkway, walls)
from kit import Model

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


def bunting(m, x, y, r=1.6, n=40, c="rust steel rust dark"):
    """Heap of scrap."""
    q = m.rnd
    for _ in range(n):
        a, d = q.uniform(0, 6.28), q.uniform(0, r)
        o = m.push(x + math.cos(a) * d, y + math.sin(a) * d, 0.1 + (r - d) * 0.7 * q.random(), q.uniform(0, 180))
        m.box(0, 0, 0, q.uniform(0.3, 1.2), q.uniform(0.1, 0.5), q.uniform(0.08, 0.4), q.choice(c.split()), bottom=True)
        m.pop(o)
    return m


def coil(m, x, y, r=0.8, w=1.5, z=0.15):
    m.tube((x, y - w / 2, z + r), (x, y + w / 2, z + r), r, "steell", seg=22).tube((x, y - w / 2 - 0.02, z + r), (x, y + w / 2 + 0.02, z + r), r * 0.42, "black", seg=12)
    for k in (-0.4, 0.4):
        m.box(x, y + k * w * 0.6, z, r * 1.6, 0.1, 0.14, "woodd")
    return m


def ibeams(m, x, y, l, rows=3, n=5, rz=0):
    o = m.push(x, y, 0, rz)
    for r in range(rows):
        for i in range(n - r):
            xx, z = (i - n / 2) * 0.75 + r * 0.37, 0.25 + r * 0.42
            m.box(xx, 0, z, 0.56, l, 0.06, "rust", bottom=True).box(xx, 0, z + 0.3, 0.56, l, 0.06, "rust", bottom=True).box(xx, 0, z + 0.06, 0.07, l, 0.24, "rust")
    for k in (-0.35, 0.35):
        m.box(0, k * l, 0.15, n * 0.75, 0.16, 0.1, "woodd")
    return m.pop(o)


def plates(m, x, y, sx=5.0, sy=2.4, n=6, rz=0):
    o = m.push(x, y, 0, rz)
    for r in range(n):
        for k in (-0.4, 0, 0.4):
            m.box(k * sx, 0, 0.15 + r * 0.2, 0.12, sy, 0.1, "woodd")
        m.box((r % 3 - 1) * 0.08, (r % 2) * 0.06, 0.25 + r * 0.2, sx, sy, 0.09, "steel" if r % 2 else "rust")
    return m.pop(o)


def mast(m, x, y, h=9):
    m.cyl(x, y, 0.15, 0.11, h, "steel", 0.07, seg=8).box(x, y, h + 0.1, 1.3, 0.4, 0.14, "framed")
    return m.lampbox(x - 0.35, y, h + 0.04, 0.5, 0.3, 0.06).lampbox(x + 0.35, y, h + 0.04, 0.5, 0.3, 0.06)


def gantry(m, name, x, y0, y1, h, w=5.0, over=0.0, tag="20 t", c="yellow", run=None):
    """Portal crane on rails along x."""
    m.note("crane", x, (y0 + y1) / 2, 0, part=name, run=run or [-5, 5])
    m.part(name, (x, 0, 0.15))
    for y in (y0, y1):
        for dx in (-w / 2, w / 2):
            m.truss((x + dx, y, 0.8), (x + dx * 0.72, y, h), 0.55, c, int(h / 1.1)).cbox(x + dx, y, 0.2, 1.4, 0.55, 0.65, c, 0.05)
            for k in (-0.45, 0.45):
                m.tube((x + dx + k, y - 0.1, 0.36), (x + dx + k, y + 0.1, 0.36), 0.2, "steel", seg=12)
        m.box(x, y, 2.6, w * 0.95, 0.3, 0.35, c, bottom=True)
    a, b = y0 - over, y1 + over
    for dx in (-w * 0.36, w * 0.36):
        m.box(x + dx, (a + b) / 2, h, 0.55, b - a, 1.1, c, bottom=True)
        n = int((b - a) / 2)
        for k in range(n + 1):
            m.box(x + dx, a + (b - a) * k / n, h + 0.04, 0.62, 0.07, 1.02, c)
        m.rail([(x + dx + math.copysign(0.35, dx), a, h + 1.1), (x + dx + math.copysign(0.35, dx), b, h + 1.1)], 0.9, "steell")
    cy = (y0 + y1) / 2 + (y1 - y0) * 0.18
    m.cbox(x, cy, h + 1.1, w * 0.95, 2.0, 0.45, "grey", 0.05).tube((x - 1, cy, h + 1.95), (x + 1, cy, h + 1.95), 0.4, "steel", seg=14).cbox(x + w * 0.3, cy, h + 1.5, 0.9, 1.4, 0.9, "framed", 0.05)
    m.cbox(x - w * 0.36, cy - 2.4, h - 2.0, 1.5, 1.6, 1.8, "cream", 0.06).pane("x", cy - 3.2, -1, x - w * 0.36, h - 1.6, 1.2, 1.1).pane("y", x - w * 0.36 + 0.75, 1, cy - 2.4, h - 1.6, 1.3, 1.1)
    for p in (-0.9, 0.9):
        for q in (-0.3, 0.3):
            m.tube((x + p * 0.5, cy + q, h + 1.1), (x + p, cy + q, h * 0.62), 0.022, "black", seg=4)
    m.cbox(x, cy, h * 0.62 - 0.4, 2.5, 0.9, 0.4, c, 0.04)
    text(m, tag, "y", x + w * 0.36 + 0.28, 1, (a + b) / 2, h + 0.22, 0.75, "black")
    return m.part("body")


# ============================================================== production ==
@model
def raw_yard():
    m = Model("raw_yard")
    m.slab(40, 28, "slabd")
    for x, y, a in ((-12, -1.6, 0), (2, -0.8, 30), (9, 5.9, 180), (-8, -8.2, 170)):
        m.note("work", x, y, 0.15, a)
    for y in (-3.2, 11.2):
        for k in (-0.35, 0.35):
            m.box(0, y + k * 0.2, 0.15, 38, 0.08, 0.08, "steel")
        m.mark(-19, y - 0.9, 19, y - 0.9).mark(-19, y + 0.9, 19, y + 0.9)
    gantry(m, "crane_a", -6, -3.2, 11.2, 8.4, 5.2, tag="16 t", run=[-9, 20])
    for i in range(6):
        for j in range(3):
            if (i, j) not in ((5, 2), (4, 2)):
                coil(m, -17 + i * 2.0, 1.2 + j * 2.4, 0.8, 1.6)
    for i in range(4):
        coil(m, -16 + i * 2.0, 2.4, 0.8, 1.6, 1.5) if i < 3 else None
    ibeams(m, -1.0, 4.6, 8.5)
    ibeams(m, 4.6, 4.6, 8.5, 2, 5)
    plates(m, 12.2, 8.0, 7, 3.0, 7)
    plates(m, 12.2, 3.8, 7, 3.0, 4)
    plates(m, 12.2, 0.2, 7, 3.0, 5)
    for i in range(9):
        for j in range(3):
            m.drum(-18 + i * 0.75, -11.6 + j * 0.75, 0.15, "signal" if (i + j) % 3 else "orange")
            if j < 2 and i < 5:
                m.drum(-18 + i * 0.75, -11.6 + j * 0.75, 0.97, "signal")
    for i in range(4):
        m.pallet(-9.6 + i * 1.7, -11.2, 0.15, "ibc").pallet(-9.6 + i * 1.7, -9.6, 0.15, "ibc" if i % 2 else "sacks")
    for i, c in enumerate(("rollerb", "warn", "rollerg")):
        m.container(0.5 + i * 0.2, -11.6 + i * 2.7, 0.15, c, i, 6)
    m.container(1.0, -10.2, 2.78, "grey", 2, 6)
    m.box(13.6, -10, 0.15, 9, 5, 3.4, "siding").box(13.6, -10, 0.15, 9.1, 5.1, 0.6, "concd").rooftop(13.6, -10, 3.55, 9.1, 5.1, 2)
    m.windows("x", -12.5, 10, 14.5, 1.3, 1.2, 3, out=-1).door("x", -12.5, 16.4, 1.1, 2.1, "green", out=-1).windows("y", 9.1, -12, -8, 1.3, 1.2, 2, out=-1)
    text(m, "MATERIALS", "x", -12.5, -1, 13, 2.9, 0.42, "frame")
    for x, y in ((-19, -13), (19, -13), (-19, 13), (19, 13)):
        mast(m, x, y, 10)
    m.forklift(6.5, -7, 0.15, 160).forklift(-11, -6.4, 0.15, 60)
    return m


@model
def machine_shop():
    m = Model("machine_shop")
    m.slab(40, 24)
    X, Y, W, D, H = 1.0, 2.0, 36, 17.6, 7.6
    walls(m, X, Y, W, D, H, "siding", [("s", 10, 5), ("s", -8, 4), ("w", 2, 4.6)])
    m.sawtooth(X, Y, H + 0.15, W, D, 2.6, 6, "roof", "siding")
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    for a, b in ((-16.4, -10.6), (-5.2, 6.8), (13.4, 18.6)):
        m.windows("x", y0, a, b, 2.4, 3.2, max(2, int((b - a) / 2.3)), out=-1)
    m.windows("x", y1, x0 + 0.6, x1 - 0.6, 2.4, 3.2, 14).windows("y", x1, y0 + 0.6, y1 - 0.6, 2.4, 3.2, 7).windows("y", x0, 5, y1 - 0.4, 2.4, 3.2, 2, out=-1)
    m.door("x", y0, 10, 5, 5, "blue", out=-1).door("x", y0, -8, 4, 4.6, "blue", out=-1).door("y", x0, 2, 4.6, 5, "blue", out=-1)
    text(m, "MACHINE SHOP", "x", y0, -1, 1, 6.2, 0.8, "signal")
    frame(m, X, Y, W, D, 7.0, 6)
    walkway(m, x0 + 0.5, -1.7, x1 - 0.5, -0.3)
    for i in range(7):
        cnc(m, -13.4 + i * 4.6, 8.6, 0)
    for i in range(6):
        lathe(m, -12.6 + i * 5.4, -4.6, 180 if i % 2 else 0, 4.2, 0.1 + 0.04 * (i % 3))
    rollers(m, -15.4, 3.4, 17.4, 3.4, 1.0)
    for i in range(5):
        bench(m, -11 + i * 5.6, 1.1, 180, 2.6)
        stillage(m, -8.2 + i * 5.6, 1.1)
    for i in range(6):
        stillage(m, -14.6 + i * 5.4, 6.0, m.rnd.uniform(-8, 8))
    m.cabinet(17.8, 9.6, 0.15, 1.1, -90).cabinet(17.8, 7.9, 0.15, 1.1, -90)
    cabin(m, 15.8, -4.6, 4, 3)
    crane(m, "crane_a", -4, Y, D, 7.0, load="beam", tag="5 t", run=[-10, 17])
    m.part("body")
    for y in (6.4, 4.8):
        duct(m, [(x0 - 0.4, y, 0.2), (x0 - 0.4, y, 8.6), (x0 + 1.0, y, 9.0)], 0.28)
    m.box(x0 - 0.9, 5.6, 0.15, 1.2, 3.4, 2.4, "grille", top="galv")
    m.dumpster(-15.5, -9.6, 0.15, "rollerg").dumpster(-12.6, -9.6, 0.15, "rollerb").pallet(3.4, -9.8, 0.15, "steel", 0.4).pallet(5.0, -9.8, 0.15, "steel", 0.6)
    ibeams(m, -2, -9.6, 5, 2, 4, 90)
    m.clutter(14.5, -10.6, 19, -9, 3, "pallet ibc crate")
    return m


@model
def chem_plant():
    m = Model("chem_plant")
    m.slab(44, 34, "slabl")
    # distillation columns
    for x, y, h, r in ((-15.5, 10, 21, 1.5), (-10.5, 11, 26, 1.25), (-6.6, 10, 17, 1.0)):
        m.cyl(x, y, 0.15, r * 1.25, 1.2, "concd", seg=24).cyl(x, y, 1.3, r, h - 1.3, "steell", seg=24).ball(x, y, h, r, "steell", 24, 10, 0.6, half=True, layer="metal")
        n = int(h / 3.2)
        for k in range(1, n + 1):
            m.cyl(x, y, 1.3 + (h - 1.3) * k / (n + 1), r * 1.03, 0.09, "galv", seg=24)
        for k in (0.3, 0.55, 0.8, 0.97):
            z = h * k
            m.cyl(x, y, z, r + 0.95, 0.07, "grilled", seg=20, layer="metal")
            m.rail([(x + math.cos(t) * (r + 0.88), y + math.sin(t) * (r + 0.88), z) for t in (2 * math.pi * i / 12 for i in range(13))], 1.0, "yellow", posts=True)
        m.ladder(x, y - r - 0.14, 0.3, h * 0.97)
        m.pipe([(x + r + 0.2, y + 0.4, 0.6), (x + r + 0.2, y + 0.4, h + 1.4), (x, y, h + 1.4), (x, y, h + 0.5)], 0.17, "galv", 10, flange=2.6)
    # open reactor structure, three floors
    sx0, sy0 = 1.5, 4.0
    for i in range(4):
        for j in range(3):
            m.box(sx0 + i * 5, sy0 + j * 5, 0.15, 0.36, 0.36, 12.4, "rust")
    for z in (4.4, 8.4, 12.4):
        for i in range(4):
            m.box(sx0 + i * 5, sy0 + 5, z, 0.28, 10.3, 0.36, "rust", bottom=True)
        for j in range(3):
            m.box(sx0 + 7.5, sy0 + j * 5, z, 15.3, 0.28, 0.36, "rust", bottom=True)
        if z < 12:
            m.box(sx0 + 7.5, sy0 + 8.4, z + 0.36, 15, 3.0, 0.06, "grilled", bottom=True).box(sx0 + 7.5, sy0 + 1.2, z + 0.36, 15, 2.0, 0.06, "grilled", bottom=True)
            m.rail([(sx0, sy0, z + 0.4), (sx0 + 15, sy0, z + 0.4), (sx0 + 15, sy0 + 10, z + 0.4), (sx0, sy0 + 10, z + 0.4), (sx0, sy0, z + 0.4)], 1.0, "yellow")
    for i in range(3):
        x, y = sx0 + 2.5 + i * 5, sy0 + 4.4
        for z, r, h in ((4.6, 1.25, 2.6), (8.6, 1.0, 2.2)):
            m.cyl(x, y, z, r, h, ("steell", "cream")[i % 2], seg=22).ball(x, y, z + h, r, "steell", 22, 8, 0.5, half=True, layer="metal").cyl(x, y, z - 0.7, 0.25, 0.75, "steell", r2=r, seg=22)
            m.cyl(x, y, z + h * 0.5, r * 1.02, 0.12, "galv", seg=22).cyl(x, y, z + h + r * 0.4, 0.22, 0.6, "grey", seg=10)
        m.cyl(x, y, 12.7, 0.5, 0.9, "grey", seg=14)
        m.pipe([(x + 0.9, y - 0.8, 1.2), (x + 0.9, y - 0.8, 7.6), (x + 0.4, y - 0.2, 8.8)], 0.11, "copper", 8, flange=2.0)
        m.tube((x - 1.2, sy0 + 2.6, 1.0), (x + 1.2, sy0 + 2.6, 1.0), 0.55, "steell", seg=16).box(x, sy0 + 2.6, 0.15, 1.4, 0.7, 0.4, "concd")
    for i in range(8):
        m.box(sx0 - 0.9, sy0 + 1 + i * 0.5, 0.15, 1.1, 0.5, 0.5 + i * 0.5, "grilled")
    # tank farm in a bund
    for i, (x, y, r, h) in enumerate(((-16.5, -5, 3.0, 7.0), (-9.6, -5, 3.0, 7.0), (-16.5, -12.2, 2.6, 5.4), (-9.6, -12.2, 2.6, 5.4))):
        tank_v(m, x, y, r, h, "cream" if i < 2 else "steell")
        m.cyl(x, y, h * 0.6, r * 1.006, 0.5, "orange", seg=26) if i < 2 else None
    for x0, y0, x1, y1 in ((-20.6, -15.6, -5.4, -15.6), (-20.6, -0.8, -5.4, -0.8), (-20.6, -15.6, -20.6, -0.8), (-5.4, -15.6, -5.4, -0.8)):
        m.box((x0 + x1) / 2, (y0 + y1) / 2, 0.15, abs(x1 - x0) + 0.3, abs(y1 - y0) + 0.3, 1.1, "conc")
    for i in range(3):
        y = -3.4 - i * 2.4
        m.tube((-1.8, y, 1.9), (4.6, y, 1.9), 0.95, "cream", seg=20)
        for s, xx in ((-1, -1.8), (1, 4.6)):
            m.tube((xx, y, 1.9), (xx + s * 0.4, y, 1.9), 0.95, "cream", 0.5, 20)
        for xx in (-0.4, 3.2):
            m.box(xx, y, 0.15, 0.4, 1.5, 1.0, "concd").tube((xx - 0.06, y, 1.9), (xx + 0.06, y, 1.9), 0.975, "galv", seg=20)
    # pipe bridge
    for x in (-19, -13.4, -7.8, -2.2, 3.4, 9.0):
        for y in (1.2, 2.8):
            m.box(x, y, 0.15, 0.24, 0.24, 6.4, "steel")
        for z in (5.1, 6.2):
            m.box(x, 2, z, 0.22, 1.9, 0.22, "steel", bottom=True)
    for k, (z, dy, r, c) in enumerate(((5.35, -0.6, 0.2, "galv"), (5.35, 0.0, 0.14, "copper"), (5.35, 0.5, 0.16, "steell"), (6.45, -0.5, 0.24, "galv"), (6.45, 0.2, 0.12, "yellow"), (6.45, 0.6, 0.12, "warn"))):
        m.pipe([(-20, 2 + dy, z), (12, 2 + dy, z)], r, c, 8, flange=5.5)
    for x in (-15.5, -10.5, -6.6):
        m.pipe([(x, 2.6, 6.45), (x, 6.6, 6.45), (x, 8.8, 4.6)], 0.16, "galv", 8, flange=2.5)
    # process hall with the nitration line
    walls(m, 14.4, -8.2, 14, 12.6, 5.6, "sand", [("s", 12, 3.6)])
    m.gable(14.4, -8.2, 5.75, 14, 12.6, 1.8, "roof", "sand").windows("x", -14.5, 14.6, 21, 2.0, 2.0, 3, out=-1).windows("y", 7.4, -14, -2.4, 2.0, 2.0, 4, out=-1).windows("y", 21.4, -14, -2.4, 2.0, 2.0, 4)
    m.door("x", -14.5, 12, 3.6, 3.8, "warn", out=-1)
    text(m, "DANGER  ACID", "x", -14.5, -1, 17.8, 4.6, 0.5, "warn")
    for x in (10, 14.4, 18.8):
        m.turbine(x, -8.2, 7.9, 0.5)
    frame(m, 14.4, -8.2, 14, 12.6, 5.2, 6, rail=False)
    for i in range(3):
        hopper(m, 10.4 + i * 3.8, -4.4)
        m.cyl(10.4 + i * 3.8, -11.4, 0.15, 0.95, 2.4, "steell", seg=20).ball(10.4 + i * 3.8, -11.4, 2.55, 0.95, "steell", 20, 8, 0.45, half=True, layer="metal")
        m.pipe([(10.4 + i * 3.8, -11.4, 3.0), (10.4 + i * 3.8, -8.4, 3.6), (10.4 + i * 3.8, -4.9, 3.4)], 0.09, "copper", 8)
    rollers(m, 8.4, -7.4, 20.6, -7.4, 0.9)
    m.part("body")
    m.clutter(0, -15.6, 5.6, -13, 4, "ibc drums sacks").cabinet(6.4, -3, 0.15, 1.2, 90)
    m.truss((19.6, 14.6, 0.1), (19.6, 14.6, 24), 0.9, "galv").cyl(19.6, 14.6, 24, 0.22, 1.4, "rust", seg=10)
    m.part("beacon", (-10.5, 11, 28)).ball(-10.5, 11, 28, 0.25, "warn", 10, 8, mat="hot").part("body")
    return m


@model
def small_arms():
    m = Model("small_arms")
    m.slab(40, 24)
    X, Y, W, D, H = 2.4, 1.8, 31, 17, 6.8
    walls(m, X, Y, W, D, H, "brick", [("s", 13.4, 4.2), ("w", 3, 3.4)], plinth="concd")
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    m.gable(X, Y, H + 0.15, W, D, 3.4, "roof", "brick")
    monitor(m, X, Y, H + 3.0, 22, 2.4, 1.1)
    n = 8
    for i in range(n + 1):
        x = x0 + 0.4 + i * (W - 0.8) / n
        if abs(x - 13.4) > 2.5:
            m.box(x, y0 - 0.1, 1.4, 0.5, 0.24, H - 1.4, "brickl").box(x, y0 - 0.12, H - 0.1, 0.64, 0.34, 0.2, "concl")
    for i in range(6):
        x = x0 + 0.4 + (i + 0.5) * (W - 0.8) / n
        m.windows("x", y0, x - 1.4, x + 1.4, 2.0, 3.2, 1, gap=0.5, out=-1).box(x, y0 - 0.1, 5.3, 2.6, 0.2, 0.3, "concl", bottom=True)
    m.door("x", y0, 13.4, 4.2, 4.4, "green", out=-1).windows("y", x1, y0 + 0.8, y1 - 0.8, 2.0, 3.2, 6, gap=0.7).windows("x", y1, x0 + 0.8, x1 - 0.8, 2.0, 3.2, 12, gap=0.7)
    text(m, "SMALL ARMS WORKS", "y", x1, 1, Y, 6.0, 0.7, "frame")
    frame(m, X, Y, W, D, 6.3, 5.6, rail=False)
    walkway(m, x0 + 0.5, -2.0, x1 - 0.5, -0.8)
    # two assembly lines with benches on both sides
    for y in (1.2, -4.0):
        rollers(m, x0 + 3.5, y, x1 - 2.2, y, 0.7)
        for i in range(7):
            bench(m, x0 + 5.6 + i * 3.4, y + 1.15, 0, 2.4)
    for i in range(3):
        press(m, "abc"[i], x0 + 2.6 + i * 4.0, 8.0, 0, 0.8)
    for i in range(3):
        lathe(m, 2.2 + i * 4.6, 8.4, 0, 3.8, 0.05)
    cnc(m, 15.4, 7.6, 0)
    for i in range(5):
        m.box(-9.6 + i * 2.1, 4.9, 0.15, 1.7, 0.6, 0.9, "rollerb").box(-9.6 + i * 2.1, 4.9, 1.05, 1.5, 0.4, 0.3, "wood")
    for i in range(4):  # rifle racks
        x = 4.6 + i * 2.6
        m.box(x, 4.8, 0.15, 2.0, 0.5, 0.2, "woodd").box(x, 4.8, 1.0, 2.0, 0.1, 0.08, "woodd")
        for k in range(9):
            m.box(x - 0.85 + k * 0.21, 4.8, 0.3, 0.06, 0.2, 1.1, "black" if k % 4 else "wood")
    cabin(m, 15.6, -4.4, 3.2, 3.0)
    m.part("body")
    m.box(-16.2, 1.0, 0.15, 5.4, 13, 4.2, "concl").box(-16.2, 1.0, 0.15, 5.5, 13.1, 0.6, "concd").rooftop(-16.2, 1.0, 4.35, 5.5, 13.1, 3)
    m.windows("x", -5.5, -18.4, -14, 1.4, 1.5, 2, out=-1).windows("y", -18.9, -5, 7, 1.4, 1.5, 6, out=-1)
    m.stack(15.8, 11.2, 0.1, 0.8, 13, "brickl", False)
    for i in range(5):
        m.pallet(-6 + i * 1.9, -9.7, 0.15, "olive", 0.45 + 0.2 * (i % 3))
    m.forklift(5.6, -9.6, 0.15, 80).cabinet(-12.6, -7.6, 0.15, 1.0).dumpster(-17, -9.4, 0.15, "rollerg").clutter(8, -10.8, 10.4, -9.4, 1, "crate")
    return m


@model
def munitions():
    m = Model("munitions")
    m.slab(44, 28)
    for i, y in enumerate((7.6, -5.2)):
        X, W, D, H = -2.4, 30, 8.6, 5.2
        walls(m, X, y, W, D, H, "concl", [("s", 9.6, 3.6)])
        m.gable(X, y, H + 0.15, W, D, 1.8, "roofr", "concl").windows("x", y - D / 2, -16.4, 6.6, 2.2, 1.5, 9, gap=0.9, out=-1).windows("x", y + D / 2, -16.4, 12, 2.2, 1.5, 11, gap=0.9)
        m.door("x", y - D / 2, 9.6, 3.6, 3.6, "warn", out=-1)
        for x in (-12, -5.6, 0.8, 7.2):
            m.turbine(x, y, 7.6, 0.45)
        text(m, "AB"[i], "y", X - W / 2, -1, y, 3.6, 1.8, "warn")
        frame(m, X, y, W, D, 4.8, 6, rail=False)
        rollers(m, -15.6, y - 0.4, 10.8, y - 0.4, 0.8)
        for k in range(5):
            x = -14 + k * 4.4
            if (k + i) % 2:
                hopper(m, x, y + 2.2)
            else:
                press(m, "abcdefghij"[i * 5 + k], x, y + 2.2, 0, 0.62, "rollerg")
            m.box(x + 2.2, y + 2.6, 0.15, 0.25, 2.4, 2.0, "conc")   # blast shields between the stations
            bench(m, x + 0.6, y - 2.0, 180, 2.2)
        rack(m, 10.8, y + 2.4, 4.0, 2, 1.5, 1.1, 0, "olive wood olive")
        m.part("body")
    for y, x0, x1 in ((1.2, -17.6, 12.8), (-12.0, -17.6, 5)):   # earth banks
        q = 0.9 if y > 0 else 0.7
        m.hull([(x0, y - q * 1.5, 0.1), (x1, y - q * 1.5, 0.1), (x1, y + q * 1.5, 0.1), (x0, y + q * 1.5, 0.1),
                (x0 + 0.8, y - 0.35, 2.2), (x1 - 0.8, y - 0.35, 2.2), (x1 - 0.8, y + 0.35, 2.2), (x0 + 0.8, y + 0.35, 2.2)], "grass")
        for _ in range(26):
            x = m.rnd.uniform(x0 + 1, x1 - 1)
            m.hull([(x + m.rnd.uniform(-0.4, 0.4), y + m.rnd.uniform(-0.6, 0.6), 1.8 + m.rnd.uniform(-0.1, 0.5)) for _ in range(8)], "leaf2")
    m.box(17.4, 3.4, 0.15, 7, 18, 4.4, "green").box(17.4, 3.4, 0.15, 7.1, 18.1, 0.7, "concd").rooftop(17.4, 3.4, 4.55, 7.1, 18.1, 4)
    m.windows("y", 20.9, -4.6, 11.4, 1.6, 1.5, 7).door("x", -5.6, 17.4, 3.4, 3.2, "dark", out=-1)
    for i in range(16):
        x, y = 8.2 + (i % 8) * 0.6, -11.4 + (i // 8) * 0.8
        m.cyl(x, y, 0.15, 0.2, 1.0, "olive", seg=10).cyl(x, y, 1.15, 0.2, 0.5, "olive", 0.05, seg=10).cyl(x, y, 1.65, 0.05, 0.1, "brass", 0.02, seg=6)
    for i in range(6):
        m.pallet(14 + (i % 3) * 1.7, -12 + (i // 3) * 1.6, 0.15, "olive", 0.4 + 0.35 * (i % 2))
    for x, y in ((-21, 13), (21, 13), (-21, -13)):
        m.cyl(x, y, 0.15, 0.1, 14, "steell", 0.03, seg=6)
    return m


@model
def foundry():
    m = Model("foundry")
    m.slab(52, 34, "slabd")
    X, Y, W, D, H = -3.0, 3.0, 42, 22, 11.0
    walls(m, X, Y, W, D, H, "red", [("s", -18, 6), ("s", 10, 6), ("e", 3, 6)])
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    m.gable(X, Y, H + 0.15, W, D, 3.6, "roof", "red")
    monitor(m, X, Y, H + 3.2, 32, 3.2, 1.8, "grilled")
    m.windows("x", y0, -14, 6.6, 2.4, 3.4, 8, out=-1).windows("x", y0, x0 + 0.8, x1 - 0.8, 7.4, 1.8, 16, out=-1).windows("x", y1, x0 + 0.8, x1 - 0.8, 2.6, 5.0, 14).windows("y", x0, y0 + 0.8, y1 - 0.8, 2.6, 5.0, 7, out=-1)
    m.door("x", y0, -18, 6, 6.2, "dark", out=-1).door("x", y0, 10, 6, 6.2, "dark", out=-1).door("y", x1, 3, 6, 6.2, "dark")
    text(m, "FOUNDRY", "x", y0, -1, -4, 9.6, 1.2, "frame")
    frame(m, X, Y, W, D, 10.4, 6.6)
    furnace(m, -18, 8.4, 1.25)
    furnace(m, -9.6, 8.4, 1.25)
    # moulding line: flasks on a roller track, glowing where they were just poured
    rollers(m, -20, -0.6, 15.5, -0.6, 1.7, 0.6)
    rollers(m, -20, -4.6, 15.5, -4.6, 1.7, 0.6)
    for k in range(5):
        m.box(0.2 + k * 2.6, 7.6, 0.15, 2.0, 2.0, 0.9, "rust").box(0.2 + k * 2.6, 7.6, 1.05, 2.04, 2.04, 0.12, "steel")
    oven(m, 14.2, 8.6, 0, 4, 5.4, 3.4, "rust")
    press(m, "a", -21.4, 2.8, 90, 1.0, "rollerg")
    for k in range(3):   # sand plant
        m.cyl(2.4 + k * 3.0, 11.6, 2.4, 0.25, 1.6, "steell", r2=1.2, seg=18).cyl(2.4 + k * 3.0, 11.6, 4.0, 1.2, 3.0, "steell", seg=18)
        for a in (-1, 1):
            m.box(2.4 + k * 3.0 + a * 0.95, 11.6, 0.15, 0.14, 0.14, 3.9, "steel")
    for i in range(4):
        bench(m, -1.2 + i * 3.4, 2.8, 0, 2.6)
        stillage(m, 0.6 + i * 3.4, 4.6, 0, "rust")
    for i in range(3):
        m.hull([(13 + i * 1.6 + a, -1.6 + b, z) for a in (-0.5, 0.5) for b in (-0.5, 0.5) for z in (0.15, 0.8)], "rust")
    crane(m, "crane_a", -12, Y, D, 10.4, load="ladle", tag="25 t", run=[-8, 12])
    crane(m, "crane_b", 7, Y, D, 10.4, tag="10 t", run=[-2, 8])
    m.part("body")
    for x in (-18, -9.6):
        m.stack(x, 15.6, 0.1, 1.5, 27)
        m.tube((x, 14.2, 10), (x, 13.4, 10), 0.8, "rust", seg=18)
    for i, r in enumerate((2.0, 2.0, 1.7)):
        x, y = 21.6, 12 - i * 5.2
        for a in range(4):
            t = math.pi / 4 + a * math.pi / 2
            m.tube((x + math.cos(t) * r, y + math.sin(t) * r, 0.15), (x + math.cos(t) * r * 0.9, y + math.sin(t) * r * 0.9, 6.0), 0.11, "steel", seg=6)
        m.cyl(x, y, 1.8, 0.25, 2.8, "steell", r2=r, seg=20).cyl(x, y, 4.6, r, 3.8, "steell", seg=20).cyl(x, y, 8.4, r, 1.0, "steell", r2=0.5, seg=20).box(x, y, 0.15, 1.3, 1.3, 1.6, "rust")
        for z in (5.6, 7.2):
            m.cyl(x, y, z, r * 1.015, 0.1, "galv", seg=20)
        m.pipe([(x, y, 9.2), (x, y, 10.2), (x1 + 0.2, y, 10.2)], 0.5, "steel", 14, flange=2.4)
    bunting(m, 19.5, -11.4, 3.0, 90)
    for s in (-1, 1):
        m.box(19.5 + s * 3.6, -11.4, 0.15, 0.4, 7, 2.0, "conc")
    m.box(19.5, -7.9, 0.15, 7.6, 0.4, 2.0, "conc")
    for i in range(4):
        m.pallet(-8 + i * 2, -13, 0.15, "rust", 0.5 + 0.2 * (i % 2))
    m.forklift(2.4, -12.6, 0.15, 190).forklift(13.4, -12.8, 0.15, 30)
    tank_v(m, -23.4, -12.6, 1.5, 4.2, "cream")
    return m


@model
def artillery_plant():
    m = Model("artillery_plant")
    m.slab(56, 30)
    X, Y, W, D, H = -2.0, 2.6, 48, 20, 9.4
    walls(m, X, Y, W, D, H, "green", [("s", -12, 6), ("s", 14, 7), ("e", 2, 6.5)])
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    for s in (-1, 1):
        m.gable(X, Y + s * D / 4, H + 0.15, W, D / 2, 2.2, "roofl", "green", over=0.1)
        monitor(m, X, Y + s * D / 4, H + 2.0, 38, 1.8, 0.9)
    m.box(X, Y, H + 0.2, W, 0.8, 0.3, "galv")
    m.windows("x", y0, -8, 9.6, 2.4, 3.0, 7, out=-1).windows("x", y0, x0 + 0.8, x1 - 0.8, 6.8, 1.4, 18, out=-1).windows("x", y1, x0 + 0.8, x1 - 0.8, 2.6, 4.4, 16).windows("y", x0, y0 + 0.8, y1 - 0.8, 2.6, 4.4, 7, out=-1)
    m.door("x", y0, -12, 6, 5.8, "dark", out=-1).door("x", y0, 14, 7, 5.8, "dark", out=-1).door("y", x1, 2, 6.5, 6, "dark")
    text(m, "ARTILLERY PLANT", "x", y0, -1, 1, 8.5, 0.8, "frame")
    frame(m, X, Y, W, D, 8.8, 6.6)
    walkway(m, x0 + 0.5, 1.6, x1 - 0.5, 3.2)
    for i in range(3):   # long boring and turning mills
        lathe(m, -18 + i * 11.6, 10.6, 0, 9.6, 0.2)
        lathe(m, -18 + i * 11.6, 7.2, 180, 9.6, 0.17)
    oven(m, 18.4, 8.8, 0, 4, 5, 3.6, "grey")
    for i in range(3):   # assembly stands, the guns grow from left to right
        x = -16 + i * 12.5
        m.box(x, -3.2, 0.15, 9, 5.4, 0.05, "slabl")
        for a in (-1, 1):
            m.mark(x - 4.5, -3.2 + a * 2.7, x + 4.5, -3.2 + a * 2.7, 0.21).mark(x + a * 4.5, -5.9, x + a * 4.5, -0.5, 0.21)
        m.note("station", x, -3.2, 0.2, -90).note("work", x - 1.4, -4.9, 0.15).note("work", x + 1.6, -1.5, 0.15, 180).note("work", x - 2.6, -1.6, 0.15, 200).note("spark", x - 0.4, -4.0, 0.8, c="weld")
        m.box(x - 3.6, -0.4, 0.15, 1.4, 0.6, 1.0, "warn").cabinet(x + 3.8, -0.2, 0.15, 0.8)
    for i in range(5):   # forged barrels
        m.tube((-24.2 + i * 0.6, -6, 0.85), (-24.2 + i * 0.6, -0.6, 0.85), 0.2, "steel", 0.13, 14)
    for y in (-5, -1.6):
        m.box(-23, y, 0.15, 3.4, 0.2, 0.5, "woodd")
    robot(m, "a", -10.2, -5.8, 160, 1.1)
    robot(m, "b", -9.8, -0.6, 20, 1.1)
    bench(m, 4.6, -0.6, 0, 3)
    stand(m, 15.5, -0.4, 90, False)
    crane(m, "crane_a", -8, Y, D, 8.8, load="barrel", tag="16 t", run=[-12, 12])
    crane(m, "crane_b", 12, Y, D, 8.8, tag="16 t", run=[-3, 7])
    m.part("body")
    for i in range(8):
        x = -24.5 + i * 0.8
        m.tube((x, -13.8, 0.75), (x, -8.8, 0.75), 0.2, "steel", 0.13, 14).tube((x, -13.82, 0.75), (x, -13.8, 0.75), 0.1, "black", seg=12)
    for y in (-13, -10):
        m.box(-21.6, y, 0.15, 7, 0.25, 0.42, "woodd")
    m.box(25.2, 6.4, 0.15, 4.6, 12, 5, "concl").box(25.2, 6.4, 0.15, 4.7, 12.1, 0.6, "concd").rooftop(25.2, 6.4, 5.15, 4.7, 12.1, 2).windows("y", 27.5, 1, 12, 1.4, 2.0, 5)
    m.forklift(0, -11.6, 0.15, 200).clutter(20, -13, 26, -9, 5, "crate drums pallet").container(3.6, -12.4, 0.15, "rollerg", 90)
    return m


@model
def engine_works():
    m = Model("engine_works")
    m.slab(44, 28)
    X, Y, W, D, H = 0.0, 3.0, 40, 18, 7.6
    walls(m, X, Y, W, D, H, "blue", [("s", 12, 5), ("s", -12, 4.4)])
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    m.rooftop(X, Y, H + 0.15, W + 0.1, D + 0.1, 5)
    for i in range(5):
        x = -15.6 + i * 7.8
        m.box(x, 1.4, H + 0.3, 2.8, 11, 0.7, "ledge")
        for k in range(6):
            for s in (-1, 1):
                a0, a1 = -3.8 + k * 1.75, -3.8 + k * 1.75 + 1.6
                a, b = (x + s * 1.3, H + 1.02), (x, H + 1.75)
                q = [(a[0], a0, a[1]), (a[0], a1, a[1]), (b[0], a1, b[1]), (b[0], a0, b[1])]
                m.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "blue", "glass", panes=17)
    m.windows("x", y0, -9, 9, 2.2, 3.6, 8, out=-1).windows("y", x1, y0 + 0.8, y1 - 0.8, 2.2, 3.6, 7).windows("y", x0, y0 + 0.8, y1 - 0.8, 2.2, 3.6, 7, out=-1).windows("x", y1, x0 + 0.8, x1 - 0.8, 2.2, 3.6, 16)
    m.door("x", y0, 12, 5, 5, "white", out=-1).door("x", y0, -12, 4.4, 4.6, "white", out=-1)
    text(m, "ENGINE WORKS", "x", y0, -1, 0, 6.5, 0.8, "frame")
    frame(m, X, Y, W, D, 7.1, 6.4)
    walkway(m, x0 + 0.5, -2.6, x1 - 0.5, -1.4)
    for i in range(5):
        cnc(m, -16.6 + i * 4.8, 9.8)
    # three test cells along the back wall on the right, glass towards the hall
    for i in range(3):
        x = 8.6 + i * 4.3
        for a in (-2.05, 2.05):
            m.box(x + a, 9.2, 0.15, 0.24, 5.0, 3.0, "conc")
        m.box(x, 6.75, 0.15, 3.9, 0.2, 1.1, "conc").pane("x", 6.65, -1, x, 1.35, 3.8, 1.8, 0.0, 4 * 16 + 1)
        m.box(x, 9.4, 0.15, 1.2, 2.2, 0.5, "concd")
        engine(m, x, 9.2, 0.65, 0, 1.15)
        m.pipe([(x + 0.8, 9.6, 1.2), (x + 1.4, 10.6, 1.4), (x + 1.4, 11.2, 4.0)], 0.12, "rust", 8)
        m.box(x - 1.2, 5.9, 0.15, 1.3, 0.6, 1.0, "grey").box(x - 1.2, 6.0, 1.15, 1.1, 0.06, 0.6, "black")
    rollers(m, -18, 3.2, 18.4, 3.2, 1.3, 0.55)
    for i in range(6):
        bench(m, -15 + i * 5.6, 5.1, 0, 2.6)
        if i < 5:
            stillage(m, -12.4 + i * 5.6, 5.0)
    for i in range(2):
        robot(m, "ab"[i], -10 + i * 8, 1.2, 180, 1.0)
    for i in range(4):
        stand(m, 3 + i * 3.4, -4.2, 90, i % 2 == 0)
    rack(m, -9.6, -4.4, 10.8, 2, 1.7, 1.1, 0, "grey rust rollerb")
    crane(m, "crane_a", -3, Y, D, 7.1, load="beam", tag="5 t", run=[-13, 18])
    m.part("body")
    for i in range(3):
        x = 8.6 + i * 4.3
        m.cyl(x, 10.8, H + 0.2, 0.9, 0.5, "concd", seg=18).cyl(x, 10.8, H + 0.7, 0.6, 5.0, "steell", seg=18).cyl(x, 10.8, H + 5.7, 0.85, 0.9, "galv", seg=18) if False else None
    m.part("shell")
    for i in range(3):
        x = 8.6 + i * 4.3
        m.cyl(x, 10.4, H + 0.2, 0.9, 0.5, "concd", seg=18).cyl(x, 10.4, H + 0.7, 0.6, 5.0, "steell", seg=18).cyl(x, 10.4, H + 5.7, 0.85, 0.9, "galv", seg=18).cyl(x, 10.4, H + 6.6, 0.6, 0.06, "black", seg=14)
    m.part("body")
    for i in range(6):
        x = -4 + i * 2.1
        m.pallet(x, -10, 0.15, "", 0)
        engine(m, x, -10, 0.3, 0, 0.8)
    tank_v(m, -19, -9.4, 1.2, 3.4, "cream")
    tank_v(m, -15.8, -9.4, 1.2, 3.4, "cream")
    m.clutter(16, -12, 20.6, -8.6, 4, "crate pallet drums").forklift(10.6, -11.4, 0.15, 20).cabinet(-8, -8.2, 0.15, 1.2)
    return m


def vaults(m, x0, x1, y0, y1, z, n, wall="siding"):
    w = (x1 - x0) / n
    for i in range(n):
        x = x0 + (i + 0.5) * w
        pts = [(x - math.cos(t) * w / 2, z + math.sin(t) * 2.3) for t in (math.pi * k / 12 for k in range(13))]
        for (xa, za), (xb, zb) in zip(pts, pts[1:]):
            m.quad((xa, y1, za), (xa, y0, za), (xb, y0, zb), (xb, y1, zb), "roofl", step=4)
        m._face([(a, y0, zz) for a, zz in reversed(pts)], wall)
        m._face([(a, y1, zz) for a, zz in pts], wall)
        for yy in (y0 - 0.03, y1 + 0.03):
            m.pipe([(a, yy, zz) for a, zz in pts], 0.12, "ledge", 6)
        l = y1 - y0
        m.box(x, (y0 + y1) / 2, z + 2.1, 2.4, l - 4, 0.24, "framed")
        k = int((l - 4) / 2.4)
        for s in (-1, 1):
            for j in range(k):
                a, b = y0 + 2 + j * (l - 4) / k + 0.08, y0 + 2 + (j + 1) * (l - 4) / k - 0.08
                q = [(x + s * 1.15, a, z + 2.34), (x + s * 1.15, b, z + 2.34), (x, b, z + 2.85), (x, a, z + 2.85)]
                m.quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "blue", "glass", panes=17)
        m.turbine(x, y0 + 1.2, z + 2.8, 0.5).turbine(x, y1 - 1.2, z + 2.8, 0.5)
    return m


@model
def vehicle_assembly():
    m = Model("vehicle_assembly")
    m.slab(84, 42)
    X, Y, W, D, H = -2.0, 3.0, 74, 32, 11.6
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    doors = (-29, -17, 17, 29)
    walls(m, X, Y, W, D, H, "siding", [("s", d, 6.4) for d in doors] + [("e", -4.6, 8)])
    m.box(X, Y, H - 1.5, W + 0.14, D + 0.14, 0.9, "signal")
    vaults(m, x0, x1, y0, y1, H + 0.15, 8)
    for i, d in enumerate(doors):
        m.door("x", y0, d, 6.4, 6.8, "dark", out=-1)
        text(m, str(i + 1), "x", y0 - 0.06, -1, d, 4.4, 2.0, "frame")
    m.door("y", x1, -4.6, 8, 7.4, "dark")
    m.windows("x", y0, -12.6, 12.6, 2.6, 4.2, 10, out=-1).windows("x", y1, x0 + 1, x1 - 1, 2.6, 4.6, 26).windows("y", x0, y0 + 1, y1 - 1, 2.6, 4.6, 11, out=-1).windows("y", x1, 1, y1 - 1, 2.6, 4.6, 6)
    text(m, "VEHICLE ASSEMBLY", "x", y0 - 0.06, -1, 0, H - 1.42, 0.9, "frame")
    # bay one (south): four stations of the main line. bay two (north): hulls, plate and sub-assemblies
    frame(m, X, Y - D / 4, W, D / 2, 11.0, 7.2)
    frame(m, X, Y + D / 4, W, D / 2, 11.0, 7.2)
    walkway(m, x0 + 0.6, Y - 1.3, x1 - 0.6, Y - 0.1, 1.2)
    ly = -4.6
    for s in (-1, 1):   # the line
        m.box(X, ly + s * 1.5, 0.15, W - 3, 0.14, 0.05, "steel").mark(x0 + 2, ly + s * 3.2, x1 - 1, ly + s * 3.2, 0.2)
    for i in range(4):
        x = -27 + i * 16.5
        for k in (-4.6, 4.6):
            for s in (-1, 1):
                m.box(x + k, ly + s * 3.0, 0.15, 0.5, 0.5, 0.06, "yellow")
        # working platforms on both sides
        for s in (-1, 1):
            yy = ly + s * 4.4
            m.box(x, yy, 1.25, 7.4, 1.3, 0.1, "grilled", bottom=True).rail([(x - 3.7, yy + s * 0.6, 1.35), (x + 3.7, yy + s * 0.6, 1.35)], 1.0, "yellow")
            for a in (-3.5, 0, 3.5):
                for b in (-0.55, 0.55):
                    m.box(x + a, yy + b, 0.15, 0.1, 0.1, 1.1, "steel")
            for k in range(4):
                m.box(x - 3.9 - k * 0.28, yy, 0.15, 0.28, 1.0, 1.1 - k * 0.27, "grilled")
        m.box(x + 5.8, ly + 5.0, 0.15, 1.6, 0.8, 1.1, "warn").box(x - 6.0, ly + 5.2, 0.15, 1.2, 0.6, 1.9, "grey").box(x - 6.0, ly + 4.88, 1.2, 0.8, 0.03, 0.5, "blue")
        for k, (dx, s) in enumerate(((-2.4, -1), (1.8, 1), (2.6, -1), (-1.2, 1))):
            m.note("work", x + dx, ly + s * 4.2, 1.35, 0 if s < 0 else 180)
        m.note("spark", x - 1.8, ly - 1.7, 1.0, c="weld").note("spark", x + 2.2, ly + 1.7, 1.3, c="weld").note("station", x, ly, 0.2, -90)
        rack(m, x + 1, -11.6, 5.4, 2, 1.7, 1.1, 0, "rollerb grey olive rust") if i in (1, 2) else None
    for i in range(4):
        s = -1 if i % 2 else 1
        robot(m, "abcd"[i], -30.6 + (i // 2) * 7.2, ly + s * 2.6, 180 if s > 0 else 0, 1.35)
    # north bay: plate cutter, hull jigs, turret stands, engines, paint booth
    m.box(-32, 11, 0.15, 8, 5, 0.9, "steel", top="grille").box(-32, 11, 2.0, 0.7, 5.6, 0.5, "yellow", bottom=True)
    for s in (-1, 1):
        m.box(-32, 11 + s * 2.75, 0.15, 0.7, 0.2, 2.0, "yellow")
    plates(m, -24.6, 11, 5, 3, 7)
    for i in range(3):   # hulls in turning jigs
        x = -16 + i * 8.6
        for a in (-1, 1):
            m.tube((x + a * 3.4 - 0.15, 11, 2.0), (x + a * 3.4 + 0.15, 11, 2.0), 1.9, "yellow", seg=26).tube((x + a * 3.4 - 0.2, 11, 2.0), (x + a * 3.4 + 0.2, 11, 2.0), 1.5, "steel", seg=26).box(x + a * 3.4, 11, 0.15, 0.9, 3.4, 0.5, "framed")
        m.hull([(x + p, 11 + q, 2.0 + r) for p, q, r in ((-3.1, -1.3, 0.5), (3.3, -1.3, 0.2), (-3.1, 1.3, 0.5), (3.3, 1.3, 0.2), (-2.9, -0.9, -0.6), (2.4, -0.9, -0.6), (-2.9, 0.9, -0.6), (2.4, 0.9, -0.6))], "rust")
        robot(m, "efg"[i], x, 7.4, 180, 1.2)
        m.note("work", x - 2.2, 8.4, 0.15).note("work", x + 2.4, 13.8, 0.15, 180).note("spark", x + 1.2, 9.6, 2.2, c="weld")
    for i in range(3):
        x = 10.6 + i * 3.4
        m.cyl(x, 13.6, 0.15, 0.9, 0.9, "framed", seg=18)
        m.hull([(x + p, 13.6 + q, r) for p, q, r in ((-1.2, -1.0, 1.1), (1.4, -0.7, 1.1), (-1.2, 1.0, 1.1), (1.4, 0.7, 1.1), (-0.9, -0.7, 1.8), (0.8, -0.5, 1.75), (-0.9, 0.7, 1.8), (0.8, 0.5, 1.75))], "rust" if i else "olive")
        stand(m, x, 8.6, 90)
    m.box(27.6, 11.4, 0.15, 11, 8.6, 5.4, "white").box(27.6, 11.4, 5.55, 11.2, 8.8, 0.2, "galv").box(27.6, 7.04, 0.15, 6, 0.1, 4.6, "rollerd")
    for x in (24, 31):
        duct(m, [(x, 12, 5.7), (x, 12, 8.4), (x, 18.4, 8.4)], 0.5)
    text(m, "PAINT", "x", 7.1, -1, 30.6, 4.9, 0.6, "signal")
    crane(m, "crane_a", -14, Y - D / 4, D / 2, 11.0, load="beam", tag="32 t", run=[-20, 9])
    crane(m, "crane_b", 12, Y - D / 4, D / 2, 11.0, load="beam", tag="32 t", run=[-6, 18])
    crane(m, "crane_c", -20, Y + D / 4, D / 2, 11.0, load="beam", tag="32 t", run=[-12, 36])
    m.part("body")
    m.box(38.6, 11, 0.15, 5.6, 15, 6.4, "concl").box(38.6, 11, 0.15, 5.7, 15.1, 0.6, "concd").rooftop(38.6, 11, 6.55, 5.7, 15.1, 3)
    for z in (1.5, 4.2):
        m.windows("y", 41.4, 4, 18, z, 1.5, 6).windows("x", 3.5, 36.2, 41, z, 1.5, 2, out=-1)
    for x, c in ((-37, "rollerb"), (-33.6, "warn"), (-37, "rollerg")):
        m.container(x, -17.6, 0.15 + (2.62 if c == "rollerg" else 0), c, 90)
    for d in doors:
        for s in (-3.2, 3.2):
            m.mark(d + s, -20.6, d + s, y0 - 0.4, w=0.16)
    for i in range(8):
        m.wheel(5 + (i % 4) * 0.9, -17 - (i // 4) * 1.2, 0.7, 0.55, 0.35) if i < 4 else None
    m.clutter(-9, -19, 4, -15.4, 7, "crate drums ibc pallet").forklift(9.6, -15.6, 0.15, 120).forklift(-24, -16.4, 0.15, 10)
    for x in (-41, -22, 23, 41):
        mast(m, x, -20.2, 11)
    return m


@model
def shipyard():
    """The shore line lies at x = -12: halls on land, two piers and the slip out in the water (+X)."""
    m = Model("shipyard", ao_ground=False)
    m.box(-27, 0, -1.2, 30, 59.6, 1.35, "slab", step=4)
    for y in (-21, 21):
        s = math.copysign(1, y)
        m.box(15, y, -7, 54, 14, 7.15, "conc", top="slab", step=4).box(15, y - s * 6.85, 0.15, 54, 0.3, 0.25, "yellow")
        for i in range(13):
            x = -10 + i * 4.2
            m.tube((x, y - s * 7.0, -1.0), (x, y - s * 7.4, -1.0), 0.75, "rubber", seg=14).tube((x, y - s * 7.0, -1.0), (x, y - s * 7.42, -1.0), 0.35, "conc", seg=10)
        for i in range(8):
            m.cyl(-8 + i * 6.6, y - s * 5.9, 0.15, 0.2, 0.55, "framed", seg=10).cyl(-8 + i * 6.6, y - s * 5.9, 0.65, 0.34, 0.16, "framed", seg=10)
        m.rail([(-11, y + s * 6.8, 0.15), (41.8, y + s * 6.8, 0.15), (41.8, y - s * 6.4, 0.15)])
        for k in (-0.35, 0.35):
            m.box(14, y - s * 3.4 + k, 0.15, 52, 0.1, 0.08, "steel")
        m.mark(-11, y - s * 1.8, 41, y - s * 1.8)
    m.box(15, 0, -7, 54, 28, 4.4, "concd", step=5)
    for i in range(8):   # shipwrights around the slip
        s = 1 if i % 2 else -1
        m.note("work", -4 + i * 5.2, s * 14.8, 0.15, 180 if s > 0 else 0).note("spark", -2 + i * 5, s * 3.6, 0.6 + i % 3, c="weld")
        m.note("work", -2 + i * 5, s * 5.2, -2.6, 180 if s > 0 else 0)
    for i in range(17):
        m.box(-9 + i * 3.1, 0, -2.6, 0.8, 8, 0.6, "concd").box(-9 + i * 3.1, 0, -2.0, 0.7, 4, 0.5, "woodd")
    # fabrication hall with cut plate and hull sections
    X, Y, W, D, H = -27.5, 12.4, 27, 31, 13.0
    walls(m, X, Y, W, D, H, "blue", [("e", 9, 12), ("s", -30, 7)])
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    vaults(m, x0, x1, y0, y1, H + 0.15, 3, "blue")
    m.door("y", x1, 9, 12, 9.6, "dark").door("x", y0, -30, 7, 6.6, "dark", out=-1).windows("y", x0, y0 + 1, y1 - 1, 3.0, 5.0, 11, out=-1).windows("x", y0, -25.6, -15, 3.0, 4.0, 4, out=-1).windows("x", y1, x0 + 1, x1 - 1, 3.0, 5.0, 9).windows("y", x1, 18, y1 - 1, 3.0, 5.0, 3)
    text(m, "SHIPYARD", "y", x1, 1, 12, 11.0, 1.5, "frame")
    frame(m, X, Y, W, D, 12.2, 6.5)
    plates(m, -36, 2, 7, 3, 9)
    plates(m, -36, 6, 7, 3, 6)
    m.box(-27, 3.4, 0.15, 8, 4.6, 0.9, "steel", top="grille").box(-27, 3.4, 2.1, 0.8, 5.2, 0.5, "yellow", bottom=True).box(-27, 0.8, 0.15, 0.8, 0.2, 2.0, "yellow").box(-27, 6.0, 0.15, 0.8, 0.2, 2.0, "yellow")
    for i, (x, y) in enumerate(((-33, 14), (-33, 22), (-21.5, 14), (-21.5, 22))):   # frames of hull sections on blocks
        for k in range(5):
            a = x - 3 + k * 1.5
            for s in (-1, 1):
                m.pipe([(a, y, 0.8), (a, y + s * 1.8, 1.1), (a, y + s * 2.7, 2.2), (a, y + s * 2.9, 4.0)], 0.1, "rust", 5)
            m.note("spark", a, y + (2.8 if k % 2 else -2.8), 1.8, c="weld") if k in (1, 3) else None
            m.note("work", a, y + (3.6 if k % 2 else -3.6), 0.15, 180 if k % 2 else 0) if k in (1, 3) else None
            m.box(a, y, 3.9, 0.12, 5.8, 0.18, "rust", bottom=True).box(a, y, 0.15, 0.5, 2.2, 0.55, "woodd") if k % 2 == 0 else None
        if i % 2 == 0:
            for s in (-1, 1):
                q = [(x - 3.2, y + s * 2.75, 2.2), (x + 3.2, y + s * 2.75, 2.2), (x + 3.2, y + s * 2.95, 4.0), (x - 3.2, y + s * 2.95, 4.0)]
                m.quad(*(q if s < 0 else [q[1], q[0], q[3], q[2]]), "hullred").quad(*(q if s > 0 else [q[1], q[0], q[3], q[2]]), "rust")
    robot(m, "a", -27.4, 14, 90, 1.5)
    robot(m, "b", -27.4, 22, -90, 1.5)
    for i in range(3):
        bench(m, -38 + i * 3.4, 26.6, 0, 2.8)
    crane(m, "crane_b", -32, Y, D, 12.2, load="beam", tag="40 t", run=[-5, 14])
    m.part("body")
    m.box(-31, -17, 0.15, 18, 13, 7.6, "brick").box(-31, -17, 0.15, 18.1, 13.1, 0.8, "concd").gable(-31, -17, 7.75, 18, 13, 2.6, "roofr", "brick")
    for z in (1.6, 4.8):
        m.windows("y", -22, -22.6, -11.4, z, 1.9, 5).windows("x", -23.5, -39, -23, z, 1.9, 7, out=-1)
    m.door("y", -22, -17, 1.4, 2.3, "green")
    for i in range(6):
        m.pallet(0 + i * 2.6, -25.6, 0.15, "steel", 0.3 + 0.2 * (i % 3), 4 * i)
    for x in (20, 29):   # hull blocks waiting on the pier
        m.hull([(x + a, -24.4 + b, z) for a, b, z in ((-3.4, -0.9, 0.6), (3.4, -0.9, 0.6), (-3.4, 0.9, 0.6), (3.4, 0.9, 0.6), (-3.6, -2.2, 3.4), (3.6, -2.2, 3.4), (-3.6, 2.2, 3.4), (3.6, 2.2, 3.4))], "hullred" if x < 25 else "navy")
        m.box(x, -24.4, 0.15, 5, 0.5, 0.45, "woodd")
    for i, (x, c) in enumerate(((-5, "signal"), (2, "warn"), (9, "rollerg"), (-5, "rollerb"))):
        m.container(x, 25.6, 0.15 + (2.62 if i == 3 else 0), c, (0, 2, 1, 1)[i])
    m.clutter(14, 23.6, 38, 26.6, 9, "crate pallet drums ibc")
    m.clutter(-20, -8, -14, -2.4, 4, "crate drums ibc cabinet")
    for x in (0, 20, 40):
        for y in (-27, 27):
            mast(m, x, y, 12)
    m.part("crane", (12, 0, 0.15)).note("crane", 12, 0, 0, part="crane", run=[-14, 22])
    h = 27
    for y in (-17.6, 17.6):
        for x in (6.5, 17.5):
            m.truss((x, y, 1.2), (x + (2.2 if x < 12 else -2.2), y, h), 1.1, "yellow", 18).cbox(x, y, 0.3, 3.0, 0.9, 0.95, "yellow", 0.08)
            for k in (-1.0, -0.35, 0.35, 1.0):
                m.tube((x + k, y - 0.15, 0.5), (x + k, y + 0.15, 0.5), 0.28, "steel", seg=12)
        m.box(12, y, 7.6, 9.8, 0.6, 0.8, "yellow", bottom=True).ladder(6.2, y + 0.9, 1.6, h - 0.5, 0, 1)
    for x in (9.4, 14.6):
        m.box(x, 0, h, 1.2, 42, 2.4, "yellow", bottom=True, step=5).rail([(x + math.copysign(0.65, x - 12), -20.6, h + 2.4), (x + math.copysign(0.65, x - 12), 20.6, h + 2.4)], 1.0, "steell")
        for k in range(17):
            m.box(x, -20 + k * 2.5, h + 0.1, 1.3, 0.12, 2.2, "yellow")
    text(m, "150 t", "y", 15.25, 1, 0, h + 0.5, 1.6, "black")
    m.cbox(12, 6, h + 2.4, 7, 4.2, 2.4, "grey", 0.1).box(12, 6, h + 4.8, 5.8, 3.2, 0.15, "grille").cbox(12, -15, h - 3.0, 2.4, 2.8, 2.6, "cream", 0.1)
    m.pane("y", 13.23, 1, -15, h - 2.4, 2.2, 1.6).pane("y", 10.77, -1, -15, h - 2.4, 2.2, 1.6).pane("x", -13.57, 1, 12, h - 2.4, 1.9, 1.7)
    for k in (-0.8, 0.8):
        m.tube((12 + k, 6, h + 2.4), (12 + k * 0.6, 6, 17), 0.05, "black", seg=4)
    m.cbox(12, 6, 15.6, 2.4, 0.9, 1.4, "yellow", 0.1).tube((12, 6, 15.6), (12, 6, 14.4), 0.15, "steel", seg=8)
    m.part("body")
    return m


# =============================================================== logistics ==
@model
def warehouse():
    m = Model("warehouse")
    m.slab(48, 30)
    X, Y, W, D, H = 0.0, 3.4, 44, 20.4, 8.4
    docks = [-17.6 + i * 5.9 for i in range(7)]
    walls(m, X, Y, W, D, H, "white", [("s", d, 3.2) for d in docks])
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    m.box(X, Y, H - 1.4, W + 0.1, D + 0.1, 0.6, "signal").gable(X, Y, H + 0.15, W, D, 2.2, "roofl", "white")
    skylights(m, X, Y, H + 0.15, W, D, 2.2, 7)
    for x in (-18, -9, 0, 9, 18):
        m.turbine(x, Y, H + 2.6, 0.5)
    m.windows("y", x1, y0 + 1, y1 - 1, 5.0, 1.3, 8).windows("y", x0, y0 + 1, y1 - 1, 5.0, 1.3, 8, out=-1)
    for i, d in enumerate(docks):
        m.door("x", y0, d, 3.2, 3.6, "grey", out=-1)
        m.part("body").box(d, y0 - 0.35, 0.15, 3.0, 0.7, 0.5, "concd")
        for k in (-1.2, 1.2):
            m.box(d + k, y0 - 0.78, 0.3, 0.26, 0.18, 0.45, "rubber")
        for k in (-1.9, 1.9):
            m.mark(d + k, -14.4, d + k, y0 - 1.0)
        m.part("shell").box(d, y0 - 1.1, 4.7, 4.0, 2.1, 0.12, "framed", bottom=True)
        text(m, str(i + 1), "x", y0 - 0.02, -1, d - 2.3, 3.6, 0.8, "signal")
    text(m, "CENTRAL WAREHOUSE", "x", y0 - 0.06, -1, 0, H - 1.34, 0.5, "frame")
    frame(m, X, Y, W, D, 8.0, 7.2, rail=False)
    for j, y in enumerate((12.4, 9.0, 7.7, 4.3, 3.0)):
        m.note("work", -14 + j * 7, y - 0.95, 0.15) if j in (1, 3, 4) else None
        rack(m, 1.0, y, 35.1, 4, 1.65, 1.15, 0, "wood olive sandbag grey rollerb woodd", 0.82)
    walkway(m, x0 + 0.6, -2.4, x1 - 0.6, -1.0, 1.4)
    for i in range(9):
        m.pallet(-19 + i * 4.6, -4.4, 0.15, ("wood", "olive", "sacks", "drums")[i % 4], 0.8, m.rnd.uniform(-6, 6)) if i % 3 else m.forklift(-19 + i * 4.6, -4.2, 0.15, 40 * i)
    cabin(m, -19.6, 1.6, 3.4, 4.6)
    m.part("body")
    m.clutter(-22, -13.8, -19.6, -9.6, 2, "pallet crate").clutter(20.6, -13, 22.6, -9, 2, "ibc pallet").forklift(21, -8.6, 0.15, 25)
    for x in (-23, 23):
        mast(m, x, -14.2, 9)
    return m


@model
def truck_depot():
    """Open bays at the front: the game parks the trucks there."""
    m = Model("truck_depot")
    m.slab(42, 32, "slabd")
    X, Y, W, D, H = 0.0, 9.0, 38, 12.4, 7.0
    bays = [-15 + i * 6.0 for i in range(6)]
    walls(m, X, Y, W, D, H, "siding", [("s", b, 4.4) for b in bays])
    y0 = Y - D / 2
    m.rooftop(X, Y, H + 0.15, W + 0.1, D + 0.1, 4).box(X, y0 - 0.06, 5.7, W + 0.1, 0.16, 1.0, "yellow")
    text(m, "TRANSPORT", "x", y0 - 0.16, -1, 0, 5.86, 0.65, "black")
    for i, b in enumerate(bays):
        m.door("x", y0, b, 4.4, 4.6, "dark", out=-1)
        text(m, str(i + 1), "x", y0 - 0.06, -1, b, 2.6, 1.3, "frame")
    m.windows("y", 19, 3.4, 14.6, 2.2, 2.2, 4).windows("y", -19, 3.4, 14.6, 2.2, 2.2, 4, out=-1).windows("x", 15.2, -18, 18, 2.2, 2.2, 14)
    frame(m, X, Y, W, D, 6.6, 6)
    for i, b in enumerate(bays):
        if i % 2 == 0:   # inspection pit
            m.box(b, 8.6, 0.16, 1.1, 6.4, 0.02, "black").mark(b - 0.7, 5.4, b - 0.7, 11.8, 0.19).mark(b + 0.7, 5.4, b + 0.7, 11.8, 0.19)
        else:            # lift
            for a in (-1.9, 1.9):
                m.box(b + a, 8.6, 0.15, 0.4, 0.5, 3.4, "warn")
        bench(m, b, 14.2, 0, 2.6)
        m.cabinet(b + 2.4, 14.2, 0.15, 0.8)
    crane(m, "crane_a", -6, Y, D, 6.6, tag="5 t", run=[-8, 20])
    m.part("body")
    m.box(-14.6, -10, 4.6, 8, 5.6, 0.6, "warn", bottom=True).box(-14.6, -10, 5.2, 8.1, 5.7, 0.07, "galv", bottom=True).box(-14.6, -10, 0.15, 5.6, 1.5, 0.18, "concl")
    for x in (-17.2, -14.6, -12):
        m.lampbox(x, -10, 4.55, 0.9, 0.9, 0.05)
    for x in (-17, -12.2):
        m.box(x, -10, 0.15, 0.3, 0.3, 4.4, "frame")
    for x in (-15.8, -13.4):
        m.cbox(x, -10, 0.33, 0.9, 0.6, 1.7, "frame", 0.04).box(x, -10.31, 1.35, 0.6, 0.03, 0.4, "black").box(x, -10.31, 0.45, 0.9, 0.02, 0.35, "warn")
    for i in range(8):
        m.mark(-6.6 + i * 3.6, -15, -6.6 + i * 3.6, -5, c="frame", w=0.14)
    tank_v(m, -19, -14, 0.9, 2.6, "cream", ladder=False)
    for i in range(5):
        for k in range(m.rnd.randint(2, 4)):
            m.cyl(-17.6 + i * 1.2, 1.0, 0.15 + k * 0.34, 0.54, 0.32, "rubber", seg=16).cyl(-17.6 + i * 1.2, 1.0, 0.16 + k * 0.34, 0.3, 0.325, "black", seg=12)
    for x, y in ((-20, -15), (20, -15)):
        mast(m, x, y, 10)
    return m


@model
def rail_station():
    """The track runs past the back edge (+Y, 3 m outside). Two gantries reach over it."""
    m = Model("rail_station")
    m.slab(92, 24)
    m.box(0, 10.0, 0.15, 91, 3.6, 1.0, "conc", top="slabl", step=5).box(0, 11.6, 1.15, 91, 0.35, 0.03, "concl", step=6).box(0, 11.2, 1.15, 91, 0.16, 0.015, "yellow", step=6)
    # goods shed, open to the platform
    X, Y, W, D, H = -26, -0.8, 34, 15, 7.0
    gates = [-38 + i * 8 for i in range(4)]
    walls(m, X, Y, W, D, H, "brick", [("n", g, 4.4) for g in gates] + [("s", g, 4.4) for g in gates])
    y0, y1 = Y - D / 2, Y + D / 2
    m.gable(X, Y, H + 0.15, W, D, 3.0, "roofr", "brick")
    skylights(m, X, Y, H + 0.15, W, D, 3.0, 5)
    for g in gates:
        m.door("x", y0, g, 4.4, 4.4, "green", out=-1).door("x", y1, g, 4.4, 4.4, "green")
    for a in (-34, -26, -18):
        m.windows("x", y0, a - 1.5, a + 1.5, 2.2, 2.4, 1, out=-1).windows("x", y1, a - 1.5, a + 1.5, 2.4, 2.4, 1)
    m.box(X, y0 - 0.06, 5.5, W + 0.1, 0.14, 0.9, "signal")
    text(m, "PLANT STATION", "x", y0 - 0.15, -1, X, 5.62, 0.62, "frame")
    frame(m, X, Y, W, D, 6.6, 6.6, rail=False)
    for i in range(4):
        rack(m, -38.6 + i * 8.2, -3.6, 5.4, 3, 1.6, 1.1, 0, "olive wood grey")
        m.note("work", -36.4 + i * 8, 1.6, 0.15)
        m.pallet(-37 + i * 8, 2.8, 0.15, "olive", 0.8).pallet(-35.2 + i * 8, 3.2, 0.15, "wood", 1.0, 8)
    m.forklift(-30, 0, 0.15, 60).forklift(-20, 1.4, 0.15, 190)
    m.part("body")
    for i, (x, y, z, c) in enumerate(((-2, -8, 0, "rollerb"), (-2, -5.2, 0, "warn"), (4.6, -8, 0, "rollerg"), (4.6, -5.2, 0, "grey"), (-2, -8, 1, "grey"), (4.6, -8, 1, "rollerb"), (11.2, -8, 0, "signal"), (26, -8, 0, "warn"), (32.6, -8, 0, "rollerg"), (32.6, -5.2, 0, "rollerb"), (32.6, -8, 1, "warn"), (39.4, -8, 0, "grey"))):
        m.container(x, y, 0.15 + z * 2.62, c, m.rnd.uniform(-1.5, 1.5))
    for y in (-2.0, 16.8):
        m.box(20, min(y, 11.4), 0.15, 50, 0.1, 0.08, "steel", step=6) if y < 0 else None
    for k in range(6):   # tarpaulined vehicles and crates wait on the platform
        m.pallet(-4 + k * 2.2, 9.6, 1.15, ("olive", "wood")[k % 2], 0.7 + 0.2 * (k % 3))
    m.box(42.6, 4.4, 0.15, 5, 5, 6.6, "brick").box(42.6, 4.4, 0.15, 5.1, 5.1, 0.6, "concd").rooftop(42.6, 4.4, 6.75, 5.2, 5.2, 1)
    m.windows("x", 6.9, 40.5, 44.7, 4.2, 1.8, 3).windows("y", 40.1, 2.2, 6.6, 4.2, 1.8, 3, out=-1).windows("x", 1.9, 40.5, 44.7, 4.2, 1.8, 3, out=-1).door("x", 1.9, 42.6, 1.2, 2.2, "green", out=-1)
    for x in (-44, -22, 0, 22, 44):
        mast(m, x, -11.2, 11)
        m.cyl(x, 9.0, 1.15, 0.09, 4.6, "steel", seg=8).box(x, 9.5, 5.7, 0.4, 1.6, 0.14, "framed").lampbox(x, 9.9, 5.64, 0.3, 0.7, 0.06)
    m.clutter(14.5, -10, 21, -5, 6, "crate drums ibc pallet").forklift(17, -2.6, 0.15, 40)
    gantry(m, "crane_a", 8, -2, 17.6, 11, 6.5, 1.0, "40 t", run=[-8, 7])
    gantry(m, "crane_b", 30, -2, 17.6, 11, 6.5, 1.0, "40 t", run=[-7, 6])
    return m


# =================================================================== power ==
@model
def power_plant():
    m = Model("power_plant")
    m.slab(52, 36, "slabd")
    # turbine hall
    X, Y, W, D, H = -7.0, -1.4, 34, 13, 9.4
    walls(m, X, Y, W, D, H, "siding", [("s", 6, 5), ("w", -1.4, 4)])
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    m.gable(X, Y, H + 0.15, W, D, 1.8, "roofl", "siding")
    skylights(m, X, Y, H + 0.15, W, D, 1.8, 6)
    m.windows("x", y0, x0 + 1, 2.8, 2.4, 4.6, 10, out=-1).windows("y", x1, y0 + 1, y1 - 1, 2.4, 4.6, 5).door("x", y0, 6, 5, 5, "dark", out=-1).door("y", x0, -1.4, 4, 4.4, "dark", out=-1)
    m.box(X, Y, H - 1.5, W + 0.1, D + 0.1, 0.8, "rollerb")
    text(m, "POWER STATION", "x", y0 - 0.06, -1, X, H - 1.4, 0.62, "frame")
    frame(m, X, Y, W, D, 8.8, 6.6)
    turbine_set(m, -15, -1.2, "a", 1.0)
    turbine_set(m, 0.4, -1.2, "b", 1.0)
    walkway(m, x0 + 0.5, -6.6, x1 - 0.5, -5.4)
    for i in range(6):
        m.cabinet(-22 + i * 1.5, 4.2, 0.15, 1.2)
    cabin(m, 7.4, 2.8, 3.6, 3.6)
    for x, y, a in ((-20.4, 3.2, 0), (-16, 3.2, 0), (-8, -4.2, 0), (4.2, -4.2, 10)):
        m.note("work", x, y, 0.15, a)
    crane(m, "crane_a", -20, Y, D, 8.8, tag="32 t", run=[0, 24])
    m.part("body")
    # boiler house and stack
    m.box(-9, 11, 0.15, 22, 11, 20, "siding", step=5).box(-9, 11, 0.15, 22.1, 11.1, 1.6, "concd").box(-9, 11, 16.6, 22.14, 11.14, 1.0, "rollerb").rooftop(-9, 11, 20.15, 22.1, 11.1, 3)
    m.windows("x", 16.5, -19, 1, 3, 9.0, 8).windows("y", 2, 6.4, 15.6, 3, 9.0, 4).windows("y", -20, 6.4, 15.6, 3, 9.0, 4, out=-1)
    m.ladder(2.12, 14.6, 0.4, 20.6, 1, 0)
    for k in range(3):
        duct(m, [(-16 + k * 6, 5.4, 10.4), (-16 + k * 6, 5.4, 13.4)], 0.6)
    m.stack(8.4, 12, 0.1, 2.3, 38)
    m.tube((2, 12, 9), (6.6, 12, 9), 1.5, "galv", seg=22).tube((4, 12, 9), (4.2, 12, 9), 1.62, "steel", seg=22)
    for i in range(2):   # cooling cells
        x, y = 19.6, 11.6 - i * 8.4
        m.box(x, y, 0.15, 9.6, 7.4, 1.2, "concd").box(x, y, 1.35, 9.2, 7.0, 1.4, "grilled").box(x, y, 2.75, 9.6, 7.4, 4.4, "concl", top="felt")
        for k in (-2.4, 2.4):
            m.cyl(x + k, y, 7.15, 2.1, 1.5, "concl", 1.9, seg=24).cyl(x + k, y, 8.64, 1.8, 0.03, "black", seg=24)
            for j in range(4):
                t = math.pi * j / 4
                m.tube((x + k - math.cos(t) * 1.75, y - math.sin(t) * 1.75, 8.7), (x + k + math.cos(t) * 1.75, y + math.sin(t) * 1.75, 8.7), 0.07, "steell", seg=4)
        m.pipe([(x - 4.9, y - 2, 1.0), (x - 8, y - 2, 1.0), (x - 8, 0, 1.0), (10.2, 0, 1.0)], 0.4, "galv", 12, flange=2.2)
    for i in range(2):
        tank_v(m, 15.4 + i * 6.6, -10.4, 2.8, 6.2, "cream")
    for p in ((18.7, -14.2, 13.4, 0.2), (18.7, -6.6, 13.4, 0.2), (12.1, -10.4, 0.2, 7.6), (25.3, -10.4, 0.2, 7.6)):
        m.box(p[0], p[1], 0.15, p[2], p[3], 0.9, "conc")
    for i in range(4):   # transformers and switchyard
        x = -22 + i * 5.4
        transformer(m, x, -13.4)
        m.box(x + 2.7, -13.4, 0.15, 0.25, 4.4, 3.6, "conc") if i < 3 else None
    for x in (-25, -13.9, -2.8):
        m.truss((x, -13.4, 0.15), (x, -13.4, 10), 0.6, "galv").cyl(x, -13.4, 10, 0.04, 2.6, "steell", seg=4)
    m.truss((-25, -13.4, 9.6), (-2.8, -13.4, 9.6), 0.5, "galv")
    for i in range(4):
        for k in range(3):
            x = -22.45 + i * 5.4 + k * 0.45
            for j in range(4):
                m.cyl(x, -13.4, 8.5 + j * 0.22, 0.11, 0.1, "brickl", 0.05, seg=8, layer="plain")
            m.tube((x, -13.4, 8.5), (x, -13.6, 2.7), 0.02, "black", seg=4)
    pts = [(-25.6, -17.4, 0.15), (0.6, -17.4, 0.15), (0.6, -9.6, 0.15)]
    m.rail(pts, 1.9, "galv").rail(pts, 1.2, "galv")
    m.cabinet(2.6, -12, 0.15, 1.2, 90).cabinet(2.6, -10.4, 0.15, 1.2, 90)
    return m
