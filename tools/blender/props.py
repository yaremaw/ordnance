"""Goods, product close-ups, vegetation and scenery."""
import math

from mathutils import Vector

from buildings import curtain, hall, text
from kit import Model

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


# ===================================================================== goods ==
@model
def item_steel():
    m = Model("item_steel")
    m.tube((-0.42, 0, 0.55), (0.42, 0, 0.55), 0.55, "steell", seg=24)
    for s in (-1, 1):
        for r in (0.5, 0.42, 0.34):
            m.tube((s * 0.42, 0, 0.55), (s * (0.42 + (0.55 - r) * 0.2), 0, 0.55), r, "steel" if r != 0.42 else "steell", seg=20)
        m.tube((s * 0.42, 0, 0.55), (s * 0.475, 0, 0.55), 0.22, "black", seg=14).tube((s * 0.2 - 0.03, 0, 0.55), (s * 0.2 + 0.03, 0, 0.55), 0.556, "framed", seg=24)
    return m


@model
def item_chemicals():
    m = Model("item_chemicals")
    for i, (x, y) in enumerate(((-0.28, -0.28), (0.28, -0.28), (0, 0.24))):
        m.drum(x, y, 0, "signal").cyl(x + 0.1, y, 0.8, 0.04, 0.03, "steell", seg=8).box(x, y - 0.245, 0.36, 0.16, 0.01, 0.16, "yellow")
    return m


@model
def item_electronics():
    m = Model("item_electronics")
    m.cbox(0, 0, 0, 1.1, 0.9, 0.3, "grey", 0.03).box(0, 0, 0.3, 0.98, 0.78, 0.03, "pcb")
    for x, y, s in ((-0.22, 0.1, 0.28), (0.2, -0.12, 0.2), (0.28, 0.2, 0.14)):
        m.box(x, y, 0.33, s, s, 0.05, "black").box(x, y, 0.32, s + 0.07, s * 0.8, 0.02, "steell")
    for i in range(6):
        m.cyl(-0.4 + i * 0.1, -0.28, 0.33, 0.035, 0.1, "steell" if i % 2 else "signal", seg=8).box(0.42, -0.3 + i * 0.1, 0.33, 0.1, 0.05, 0.04, "brass")
    return m


@model
def item_parts():
    m = Model("item_parts")
    m.box(0, 0, 0.04, 1.1, 0.9, 0.06, "wood").box(-0.4, 0, 0, 0.1, 0.9, 0.05, "woodd").box(0.4, 0, 0, 0.1, 0.9, 0.05, "woodd")
    for x, y, r, n in ((-0.24, 0.02, 0.32, 16), (0.28, 0.16, 0.22, 12), (0.24, -0.26, 0.15, 9)):
        m.cyl(x, y, 0.1, r, 0.18, "steell", seg=20).cyl(x, y, 0.28, r * 0.5, 0.1, "steel", seg=14).cyl(x, y, 0.38, r * 0.25, 0.005, "black", seg=10)
        for i in range(n):
            t = 2 * math.pi * i / n
            a, b = Vector((x + math.cos(t) * r, y + math.sin(t) * r, 0.19)), Vector((x + math.cos(t) * r * 1.16, y + math.sin(t) * r * 1.16, 0.19))
            m.tube(a, b, 0.05 * r / 0.22, "steell", 0.03 * r / 0.22, seg=4, smooth=False)
    return m


@model
def item_explosives():
    m = Model("item_explosives")
    m.box(0, 0, 0.05, 1.05, 0.8, 0.5, "wood").box(0, 0, 0.2, 1.06, 0.81, 0.16, "warn")
    for x in (-0.42, 0.42):
        m.box(x, 0, 0, 0.09, 0.88, 0.64, "woodd")
    m.box(0, 0, 0.55, 1.1, 0.84, 0.05, "wood")
    text(m, "EXPLOSIVE", "x", -0.405, -1, 0, 0.235, 0.11, "frame")
    return m


@model
def item_castings():
    m = Model("item_castings")
    m.tube((-0.55, 0.12, 0.36), (0.1, 0.12, 0.36), 0.36, "steel", seg=20).tube((0.1, 0.12, 0.36), (0.55, 0.12, 0.36), 0.36, "steel", 0.22, 20)
    for x, r in ((-0.56, 0.17), (0.56, 0.12)):
        m.tube((x - 0.005, 0.12, 0.36), (x + 0.005, 0.12, 0.36), r, "black", seg=14)
    m.cbox(0, -0.4, 0, 1.0, 0.3, 0.42, "rust", 0.05).box(-0.4, 0, 0, 0.1, 0.9, 0.05, "woodd").box(0.4, 0, 0, 0.1, 0.9, 0.05, "woodd")
    return m


@model
def item_mould():
    """Moulding box just after the pour."""
    m = Model("item_mould")
    m.box(0, 0, 0, 1.5, 1.3, 0.34, "rust").box(0, 0, 0.36, 1.5, 1.3, 0.3, "rust").box(0, 0, 0.32, 1.6, 1.4, 0.05, "steel")
    for s in (-1, 1):
        m.tube((s * 0.8, -0.5, 0.35), (s * 0.8, 0.5, 0.35), 0.04, "steel", seg=6)
    m.box(0, 0, 0.66, 1.3, 1.1, 0.02, "dirt")
    for x, y, r in ((-0.35, 0, 0.13), (0.4, 0.25, 0.08), (0.35, -0.3, 0.08)):
        m.cyl(x, y, 0.66, r, 0.05, "orange", seg=12, mat="hot")
    return m


# --------------------------------------------------- goods half finished, on the lines inside the halls --
def _tray(name, c="framed", l=1.2, w=0.9):
    m = Model(name)
    m.box(0, 0, 0, l, w, 0.06, c)
    for s in (-1, 1):
        m.box(0, s * (w / 2 - 0.02), 0.06, l, 0.04, 0.08, c).box(s * (l / 2 - 0.02), 0, 0.06, 0.04, w - 0.08, 0.08, c)
    return m


@model
def wip_billet():
    """Bars cut to length."""
    m = _tray("wip_billet")
    for r in range(2):
        for i in range(5 - r):
            y = -0.3 + i * 0.15 + r * 0.075
            m.tube((-0.5, y, 0.14 + r * 0.13), (0.5, y, 0.14 + r * 0.13), 0.072, "steel", seg=10)
    return m


@model
def wip_turned():
    """Shafts and gears, turned but not washed."""
    m = _tray("wip_turned")
    for i in range(3):
        y = -0.28 + i * 0.28
        m.tube((-0.5, y, 0.17), (0.0, y, 0.17), 0.06, "steell", seg=10).tube((-0.38, y, 0.17), (-0.2, y, 0.17), 0.1, "steell", seg=12)
        for k in range(2):
            m.cyl(0.18 + k * 0.26, y, 0.06, 0.11, 0.1, "steell", seg=12).cyl(0.18 + k * 0.26, y, 0.16, 0.05, 0.06, "steel", seg=8)
    return m


@model
def wip_rifle():
    """Barrels with receivers, the wood is still missing."""
    m = _tray("wip_rifle", "woodd", 1.3, 0.9)
    for i in range(5):
        y = -0.32 + i * 0.16
        m.tube((-0.1, y, 0.16), (0.58, y, 0.16), 0.022, "steel", seg=6).box(-0.28, y, 0.11, 0.42, 0.05, 0.1, "black").box(-0.2, y, 0.06, 0.05, 0.04, 0.06, "black")
    return m


@model
def wip_case():
    """Empty cartridge cases."""
    m = _tray("wip_case", "rollerb", 1.0, 0.8)
    for i in range(7):
        for j in range(5):
            m.cyl(-0.39 + i * 0.13, -0.28 + j * 0.14, 0.06, 0.04, 0.2, "brass", 0.032, seg=6)
    return m


@model
def wip_grenade():
    """Empty grenade bodies."""
    m = _tray("wip_grenade", "rollerb", 1.0, 0.8)
    for i in range(4):
        for j in range(3):
            m.ball(-0.33 + i * 0.22, -0.24 + j * 0.24, 0.17, 0.09, "steel", 8, 6, 1.2)
    return m


@model
def wip_shell():
    """Shell bodies, not filled and not painted."""
    m = _tray("wip_shell", "framed", 1.0, 1.0)
    for i in range(3):
        for j in range(3):
            x, y = -0.32 + i * 0.32, -0.32 + j * 0.32
            m.cyl(x, y, 0.06, 0.13, 0.55, "steel", seg=12).cyl(x, y, 0.61, 0.13, 0.28, "steel", 0.06, seg=12)
    return m


@model
def wip_block():
    """Bare cylinder block."""
    m = Model("wip_block")
    m.cbox(0, 0, 0, 1.1, 0.55, 0.5, "grey", 0.05)
    for s in (-1, 1):
        m.hull([(x, s * y, z) for x in (-0.5, 0.5) for y, z in ((0.05, 0.45), (0.32, 0.4), (0.2, 0.8), (0.46, 0.68))], "steell", bev=0.02)
        for i in range(4):
            m.cyl(-0.36 + i * 0.24, s * 0.33, 0.72, 0.08, 0.04, "black", seg=10)
    return m


@model
def wip_cast():
    """Raw casting out of the sand, still warm."""
    m = Model("wip_cast")
    m.tube((-0.55, 0.12, 0.36), (0.1, 0.12, 0.36), 0.38, "rust", seg=14).tube((0.1, 0.12, 0.36), (0.55, 0.12, 0.36), 0.38, "rust", 0.24, 14)
    m.cbox(0, -0.4, 0, 1.0, 0.32, 0.44, "rust", 0.04).cyl(0.1, 0.12, 0.7, 0.08, 0.22, "rust", seg=8).cyl(-0.3, 0.12, 0.7, 0.06, 0.16, "rust", seg=8)
    return m


@model
def wip_flask():
    """Empty sand mould, closed, before the pour."""
    m = Model("wip_flask")
    m.box(0, 0, 0, 1.5, 1.3, 0.34, "rust").box(0, 0, 0.36, 1.5, 1.3, 0.3, "rust").box(0, 0, 0.32, 1.6, 1.4, 0.05, "steel").box(0, 0, 0.66, 1.3, 1.1, 0.02, "dirt")
    for x, y, r in ((-0.35, 0, 0.13), (0.4, 0.25, 0.08), (0.35, -0.3, 0.08)):
        m.cyl(x, y, 0.675, r, 0.01, "black", seg=12)
    return m


@model
def wip_pulp():
    """Drums with wet explosive."""
    m = _tray("wip_pulp", "rollerb", 1.1, 0.9)
    for x in (-0.27, 0.27):
        m.cyl(x, 0, 0.06, 0.24, 0.5, "steell", seg=16).cyl(x, 0, 0.55, 0.21, 0.02, "cream", seg=16)
    return m


@model
def hull_block():
    """Section of a ship's hull, hangs on the dock crane."""
    m = Model("hull_block", ao_ground=False)
    m.hull([(a, b, z) for a, b, z in ((-3.0, -1.2, 0.0), (3.0, -1.2, 0.0), (-3.0, 1.2, 0.0), (3.0, 1.2, 0.0), (-3.0, -2.6, 2.4), (3.0, -2.6, 2.4), (-3.0, 2.6, 2.4), (3.0, 2.6, 2.4))], "hullred")
    for s_ in (-1, 1):
        m.box(0, s_ * 2.55, 2.4, 6.0, 0.12, 0.9, "navy")
        for k in range(5):
            m.box(-2.8 + k * 1.4, s_ * 2.4, 2.4, 0.08, 0.2, 0.9, "rust")
    return m.box(0, 0, 2.4, 5.9, 5.0, 0.04, "deck")


@model
def hull_open():
    """Dark opening in the deck of a vehicle until its turret is on."""
    m = Model("hull_open", ao_ground=False)
    m.cyl(0, 0, 0, 1.0, 0.03, "steel", seg=24).cyl(0, 0, 0.03, 0.88, 0.006, "black", seg=24)
    return m


@model
def item_engine():
    m = Model("item_engine")
    m.box(-0.45, 0, 0, 0.1, 0.9, 0.12, "woodd").box(0.45, 0, 0, 0.1, 0.9, 0.12, "woodd")
    m.cbox(0, 0, 0.12, 1.1, 0.55, 0.45, "grey", 0.06).cbox(0, 0, 0.06, 0.9, 0.4, 0.1, "framed", 0.03)
    for s in (-1, 1):
        m.hull([(x, s * y, z) for x in (-0.5, 0.5) for y, z in ((0.05, 0.5), (0.32, 0.45), (0.2, 0.9), (0.46, 0.76))], "grey", bev=0.03)
        m.hull([(x, s * y, z) for x in (-0.48, 0.48) for y, z in ((0.2, 0.9), (0.46, 0.76), (0.27, 0.99), (0.5, 0.86))], "orange", bev=0.02)
        for i in range(4):
            m.pipe([(-0.38 + i * 0.25, s * 0.4, 0.66), (-0.38 + i * 0.25, s * 0.52, 0.6), (-0.38 + i * 0.25, s * 0.5, 0.36)], 0.035, "copper", 6)
        m.tube((-0.5, s * 0.5, 0.34), (0.5, s * 0.5, 0.34), 0.06, "rust", seg=8)
    for y, z, r in ((0, 0.3, 0.2), (0, 0.72, 0.12), (0.24, 0.5, 0.08)):
        m.tube((0.55, y, z), (0.64, y, z), r, "steell", seg=16)
    m.cyl(0, 0, 0.6, 0.12, 0.3, "steell", seg=12)
    return m


@model
def item_rifle():
    m = Model("item_rifle")
    m.cbox(0, 0, 0, 1.3, 0.58, 0.3, "olive", 0.03).cbox(0, 0, 0.3, 1.33, 0.61, 0.08, "olive", 0.03)
    for x in (-0.45, 0.45):
        m.box(x, -0.3, 0.22, 0.1, 0.05, 0.14, "framed").box(x, 0, 0.37, 0.08, 0.62, 0.02, "framed")
    for s in (-1, 1):
        m.pipe([(s * 0.66, -0.12, 0.18), (s * 0.72, -0.1, 0.14), (s * 0.72, 0.1, 0.14), (s * 0.66, 0.12, 0.18)], 0.015, "black", 5)
    return m


@model
def item_ammo():
    m = Model("item_ammo")
    for i in range(2):
        x = -0.28 + i * 0.56
        m.cbox(x, 0, 0, 0.48, 0.72, 0.46, "olive", 0.02).cbox(x, 0, 0.46, 0.5, 0.75, 0.06, "olive", 0.015).box(x, -0.37, 0.3, 0.12, 0.04, 0.2, "framed").box(x, -0.366, 0.1, 0.3, 0.01, 0.1, "cream")
        m.pipe([(x, -0.15, 0.52), (x, -0.13, 0.57), (x, 0.13, 0.57), (x, 0.15, 0.52)], 0.015, "steel", 5)
    return m


@model
def item_grenade():
    m = Model("item_grenade")
    m.box(0, 0, 0, 1.0, 0.8, 0.22, "wood").box(0, 0, 0.22, 0.92, 0.72, 0.02, "woodd")
    for i in range(3):
        for j in range(2):
            x, y = -0.3 + i * 0.3, -0.18 + j * 0.36
            m.ball(x, y, 0.36, 0.13, "uniform", 12, 8, 1.2).cyl(x, y, 0.5, 0.045, 0.1, "steel", seg=8).hull([(x, y - 0.03, 0.6), (x, y + 0.03, 0.6), (x + 0.13, y - 0.02, 0.56), (x + 0.13, y + 0.02, 0.56), (x + 0.17, y - 0.02, 0.36), (x + 0.17, y + 0.02, 0.36), (x + 0.15, y, 0.36)], "steell")
    return m


@model
def item_shell():
    m = Model("item_shell")
    m.box(0, 0, 0.05, 1.0, 1.0, 0.05, "wood").box(-0.4, 0, 0, 0.1, 1, 0.05, "woodd").box(0.4, 0, 0, 0.1, 1, 0.05, "woodd")
    for i in range(3):
        for j in range(3):
            x, y = -0.32 + i * 0.32, -0.32 + j * 0.32
            m.cyl(x, y, 0.1, 0.13, 0.5, "olive", seg=12).cyl(x, y, 0.6, 0.13, 0.2, "olive", 0.1, seg=12).cyl(x, y, 0.8, 0.1, 0.17, "olive", 0.035, seg=12)
            m.cyl(x, y, 0.97, 0.035, 0.06, "steell", 0.03, seg=8).cyl(x, y, 0.18, 0.136, 0.05, "copper", seg=12).cyl(x, y, 0.5, 0.133, 0.03, "yellow", seg=12)
    return m


# ========================================================= product close-ups ==
@model
def rifle():
    """Generic service rifle, display model."""
    m = Model("rifle", ao_ground=False)
    # receiver, fore-end, stock
    m.cbox(0.02, 0, 0.035, 0.46, 0.075, 0.085, "black", 0.012).cbox(-0.02, 0, -0.035, 0.36, 0.062, 0.08, "dark", 0.012)
    m.hull([(0.25, y, z) for y in (-0.036, 0.036) for z in (0.0, 0.115)] + [(0.68, y, z) for y in (-0.028, 0.028) for z in (0.022, 0.112)], "framed", bev=0.012)
    for i in range(6):
        for s in (-1, 1):
            m.box(0.3 + i * 0.062, s * 0.036, 0.055, 0.04, 0.008, 0.026, "black")
    m.tube((-0.2, 0, 0.075), (-0.4, 0, 0.075), 0.02, "steel", seg=12)
    m.hull([(x, y, z) for y in (-0.024, 0.024) for x, z in ((-0.36, 0.1), (-0.36, 0.045), (-0.46, 0.0), (-0.62, 0.11), (-0.64, 0.1), (-0.64, -0.07), (-0.6, -0.075))], "framed", bev=0.012)
    m.cbox(-0.645, 0, -0.07, 0.022, 0.05, 0.175, "rubber", 0.008)
    # barrel, gas block, muzzle brake
    m.tube((0.66, 0, 0.07), (1.0, 0, 0.07), 0.0125, "steel", seg=12).tube((0.7, 0, 0.07), (0.75, 0, 0.07), 0.02, "dark", seg=12).cbox(0.725, 0, 0.07, 0.04, 0.022, 0.045, "dark", 0.005)
    m.tube((0.98, 0, 0.07), (1.07, 0, 0.07), 0.018, "black", seg=12)
    for i in range(3):
        m.box(1.0 + i * 0.022, 0, 0.08, 0.009, 0.04, 0.01, "grilled")
    # rail with teeth, sight
    m.box(0.22, 0, 0.12, 0.86, 0.02, 0.008, "black")
    for i in range(28):
        m.box(-0.19 + i * 0.0305, 0, 0.128, 0.016, 0.024, 0.006, "black")
    m.cbox(0.03, 0, 0.134, 0.1, 0.032, 0.022, "black", 0.004).tube((-0.06, 0, 0.185), (0.12, 0, 0.185), 0.027, "black", seg=16)
    for a, b in ((-0.075, -0.05), (0.1, 0.135)):
        m.tube((a, 0, 0.185), (b, 0, 0.185), 0.032, "black", seg=16)
    m.cyl(0.03, 0, 0.21, 0.014, 0.018, "dark", seg=10).tube((0.03, -0.026, 0.185), (0.03, -0.045, 0.185), 0.013, "dark", seg=10).tube((0.135, 0, 0.185), (0.137, 0, 0.185), 0.026, "signal", seg=16)
    # magazine, grip, trigger, controls
    for i in range(5):
        a, b = i / 5, (i + 1) / 5
        f = lambda t: (0.12 + 0.055 * t * t, -0.03 - 0.2 * t)
        (xa, za), (xb, zb) = f(a), f(b)
        m.hull([(xa - 0.036, y, za) for y in (-0.016, 0.016)] + [(xa + 0.036, y, za) for y in (-0.016, 0.016)] + [(xb - 0.036, y, zb) for y in (-0.016, 0.016)] + [(xb + 0.036, y, zb) for y in (-0.016, 0.016)], "dark")
    m.hull([(x, y, z) for y in (-0.018, 0.018) for x, z in ((-0.15, -0.03), (-0.09, -0.03), (-0.17, -0.15), (-0.215, -0.14))], "framed", bev=0.01)
    m.pipe([(-0.09, 0, -0.035), (-0.08, 0, -0.075), (0.0, 0, -0.075), (0.02, 0, -0.035)], 0.005, "black", 6).pipe([(-0.04, 0, -0.03), (-0.035, 0, -0.06)], 0.005, "steel", 6)
    m.box(0.08, -0.0385, 0.07, 0.09, 0.004, 0.028, "steel").tube((-0.06, -0.03, 0.0), (-0.06, -0.04, 0.0), 0.01, "steel", seg=8).tube((0.2, -0.038, 0.03), (0.2, -0.042, 0.03), 0.008, "steel", seg=8)
    return m


@model
def ammo():
    m = Model("ammo")
    m.cbox(0, 0.17, 0, 0.62, 0.28, 0.34, "olive", 0.012).cbox(0, 0.17, 0.345, 0.64, 0.3, 0.04, "olive", 0.012).pipe([(-0.1, 0.17, 0.385), (-0.08, 0.17, 0.42), (0.08, 0.17, 0.42), (0.1, 0.17, 0.385)], 0.008, "steel", 6)
    m.box(0.22, 0.02, 0.27, 0.06, 0.02, 0.11, "framed").box(-0.22, 0.02, 0.27, 0.06, 0.02, 0.11, "framed")
    text(m, "5.56  840 RDS", "x", 0.03, -1, 0, 0.14, 0.052, "yellow")
    for i in range(9):
        x, y = -0.28 + i * 0.07, -0.13 - (i % 2) * 0.08
        m.cyl(x, y, 0, 0.026, 0.006, "brass", seg=14).cyl(x, y, 0.006, 0.022, 0.008, "brass", seg=14).cyl(x, y, 0.014, 0.026, 0.13, "brass", 0.025, seg=14).cyl(x, y, 0.144, 0.025, 0.022, "brass", 0.016, seg=14)
        m.cyl(x, y, 0.166, 0.016, 0.02, "copper", seg=12).cyl(x, y, 0.186, 0.016, 0.03, "copper", 0.011, seg=12).cyl(x, y, 0.216, 0.011, 0.025, "copper", 0.002, seg=12)
    return m


@model
def grenade():
    m = Model("grenade")
    for x, y in ((-0.11, 0), (0.13, 0.05)):
        m.ball(x, y, 0.115, 0.088, "uniform", 22, 14, 1.22, layer="army").cyl(x, y, 0.2, 0.03, 0.02, "steel", seg=14).cyl(x, y, 0.22, 0.024, 0.045, "steell", seg=12).cyl(x, y, 0.112, 0.0895, 0.006, "olive", seg=22)
        m.hull([(x - 0.03, y - 0.016, 0.266), (x - 0.03, y + 0.016, 0.266), (x + 0.045, y - 0.016, 0.272), (x + 0.045, y + 0.016, 0.272), (x + 0.045, y - 0.016, 0.264), (x + 0.045, y + 0.016, 0.264)], "steell")
        for (xa, za), (xb, zb) in zip(((0.045, 0.268), (0.08, 0.235), (0.1, 0.17)), ((0.08, 0.235), (0.1, 0.17), (0.098, 0.08))):
            m.hull([(x + xa, y + s, za + d) for s in (-0.016, 0.016) for d in (0, 0.007)] + [(x + xb + d, y + s, zb) for s in (-0.016, 0.016) for d in (0, 0.006)], "steell")
        ring = [(x - 0.055 + 0.026 * math.cos(t), y - 0.032 - 0.004 * math.sin(t), 0.24 + 0.026 * math.sin(t)) for t in (2 * math.pi * i / 14 for i in range(15))]
        m.pipe(ring, 0.0035, "brass", 6).tube((x - 0.03, y - 0.03, 0.245), (x - 0.01, y + 0.02, 0.25), 0.003, "brass", seg=6)
        m.box(x, y - 0.083, 0.15, 0.06, 0.004, 0.012, "yellow")
    return m


@model
def shell():
    m = Model("shell")
    prof = ((0.03, 0.105), (0.05, 0.12), (0.5, 0.12), (0.58, 0.112), (0.68, 0.092), (0.78, 0.066), (0.86, 0.044))
    for x in (-0.3, 0, 0.3):
        m.cyl(x, 0, 0, 0.1, 0.03, "steel", 0.105, seg=26)
        for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
            m.cyl(x, 0, z0, r0, z1 - z0, "olive", r1, seg=26)
        m.cyl(x, 0, 0.86, 0.042, 0.03, "steell", seg=18).cyl(x, 0, 0.89, 0.038, 0.07, "brass", 0.018, seg=18).cyl(x, 0, 0.96, 0.018, 0.012, "steell", 0.012, seg=12)
        for z in (0.09, 0.115):
            m.cyl(x, 0, z, 0.1245, 0.016, "copper", seg=26)
        m.cyl(x, 0, 0.5, 0.1205, 0.022, "yellow", seg=26)
        text(m, "155 HE", "x", -0.1212, -1, x, 0.36, 0.034, "yellow")
        text(m, "M", "x", -0.1212, -1, x, 0.27, 0.034, "yellow")
    return m


# =============================================================== land ==
@model
def works_fence():
    """Three metres of the concrete fence around the works: ribbed panel between posts. The wall runs along x."""
    m = Model("works_fence", ao=False)
    m.box(0, 0, -0.6, 2.86, 0.1, 2.75, "conc", step=9)
    for z in (0.35, 1.05, 1.75):
        m.box(0, 0, z, 2.86, 0.17, 0.12, "concl", step=9)
    return m.box(1.5, 0, -0.6, 0.2, 0.24, 2.95, "concd", step=9)


@model
def works_gate():
    """Entrance of the works: timber portal with a board over the road, guard hut and a barrier that stands open. The road runs along X."""
    m = Model("works_gate")
    for s in (-1, 1):
        m.box(0, s * 5.3, 0, 0.7, 0.7, 0.45, "concd")
        for x in (-0.17, 0.17):
            m.box(x, s * 5.3, 0.3, 0.2, 0.3, 6.3, "woodd")
        m.tube((0, s * 5.3, 4.9), (0, s * 3.9, 6.15), 0.09, "woodd", seg=6, smooth=False)
        for k in range(3):  # a stretch of fence on both sides
            y = s * (5.8 + k * 3.0)
            m.box(0.0, y + s * 3.0, 0, 0.16, 0.16, 2.1, "woodd")
            for z in (0.5, 1.15, 1.75):
                m.box(0.05, y + s * 1.5, z, 0.06, 2.95, 0.17, "wood")
    m.box(0, 0, 6.1, 0.3, 11.8, 0.34, "woodd", bottom=True)
    m.box(0, 0, 6.5, 0.14, 7.6, 1.15, "woodd", bottom=True).box(0, 0, 7.65, 0.5, 8.0, 0.1, "roof", bottom=True)
    for out in (-1, 1):
        text(m, "ORDNANCE WORKS", "y", out * 0.08, out, 0, 6.85, 0.46, "cream")
    # hut beside the road, its window looks at those who come
    x0, y0 = 3.2, 7.4
    m.box(x0, y0, 0, 3.0, 2.9, 0.2, "concd").box(x0, y0, 0.2, 2.6, 2.4, 2.35, "wood").gable(x0, y0, 2.55, 2.6, 2.4, 0.85, "roof", "wood", over=0.4)
    m.windows("y", x0 - 1.3, y0 - 0.8, y0 + 0.8, 1.15, 0.95, 1, out=-1).windows("x", y0 - 1.2, x0 - 1.0, x0 + 0.1, 1.15, 0.95, 1, out=-1)
    m.door("x", y0 - 1.2, x0 + 0.75, 0.85, 1.95, "dark", out=-1, z=0.2)
    m.cyl(x0 + 0.8, y0 + 0.5, 3.0, 0.1, 1.15, "steel", seg=8)
    # barrier, open
    m.box(1.0, 4.6, 0, 0.4, 0.4, 1.1, "warn").box(1.0, 5.05, 0.55, 0.3, 0.6, 0.4, "concd")
    for k in range(8):
        a, b = k * 0.85, k * 0.85 + 0.85
        m.tube((1.0, 4.6 - a * 0.2, 1.0 + a * 0.98), (1.0, 4.6 - b * 0.2, 1.0 + b * 0.98), 0.055, "warn" if k % 2 else "cream", seg=8)
    # logs beside the road, and a lamp at the hut
    for k, (y, z) in enumerate(((-7.0, 0.2), (-7.42, 0.2), (-7.2, 0.56))):
        m.tube((1.4, y, z), (5.0, y - 0.05, z), 0.2, "woodd", seg=8)
    return m.lamp("y", x0 - 1.3, -1, y0, 2.35)


@model
def rock():
    m = Model("rock")
    r = m.rnd
    for k, (x, y, s) in enumerate(((0, 0, 1), (0.9, 0.5, 0.45), (-0.8, -0.55, 0.35))):
        m.hull([(x + r.uniform(-1, 1) * 0.95 * s, y + r.uniform(-1, 1) * 0.75 * s, r.uniform(-0.2, 0.85) * s) for _ in range(22)], "rock", bev=0.05 * s)
    return m


# =================================================================== scenery ==
def _insulator(m, x, z):
    for j in range(3):
        m.cyl(x, 0, z + j * 0.09, 0.08, 0.06, "brickd", 0.045, seg=8, layer="plain")


@model
def power_pole():
    m = Model("power_pole")
    m.cyl(0, 0, 0, 0.17, 8.2, "woodd", 0.11, seg=10)
    for z in (7.35, 6.55):
        m.box(0, 0.12, z, 2.5 if z > 7 else 1.6, 0.12, 0.16, "woodd", bottom=True)
        for s in (-1, 1):
            m.tube((s * 0.7, 0.12, z + 0.05), (0, 0.08, z - 0.5), 0.025, "steel", seg=4)
    for x in (-1.05, 0, 1.05):
        _insulator(m, x, 7.5 if x else 8.2)
    m.cyl(0.42, 0, 5.1, 0.24, 0.75, "grey", seg=14).cyl(0.42, 0, 5.85, 0.25, 0.05, "galv", seg=14).box(0.2, 0, 5.4, 0.2, 0.1, 0.1, "steel", bottom=True)
    for x in (0.34, 0.5):
        m.cyl(x, 0, 5.9, 0.03, 0.2, "brickd", seg=6)
    m.box(0, -0.17, 2.0, 0.24, 0.02, 0.3, "yellow")
    return m


@model
def lamp_post():
    m = Model("lamp_post")
    m.cyl(0, 0, 0, 0.13, 0.9, "steel", 0.11, seg=10).cyl(0, 0, 0.9, 0.075, 4.7, "steel", 0.05, seg=10).pipe([(0, 0, 5.5), (0, 0.25, 5.8), (0, 1.0, 5.9)], 0.04, "steel", 8)
    m.hull([(x, y, z) for x in (-0.15, 0.15) for y, z in ((0.85, 5.84), (1.6, 5.86), (0.9, 5.96), (1.5, 5.95))], "framed", bev=0.02)
    return m.lampbox(0, 1.22, 5.8, 0.24, 0.62, 0.05)


@model
def fence():
    """One 4 m panel along X: posts, rails, pickets and barbed wire."""
    m = Model("fence", ao=False)
    for x in (-2, 0):
        m.box(x, 0, 0, 0.08, 0.08, 2.1, "galv").tube((x, 0, 2.1), (x, -0.25, 2.4), 0.025, "galv", seg=4).cyl(x, 0, 0, 0.15, 0.06, "conc", seg=8)
    for z in (0.35, 1.15, 1.95):
        m.tube((-2, 0, z), (2, 0, z), 0.022, "galv", seg=4, caps=False)
    for i in range(27):
        m.box(-1.93 + i * 0.148, 0, 0.12, 0.018, 0.018, 1.95, "galv")
    for k in (0.3, 0.65, 1.0):
        m.tube((-2, -0.25 * k, 2.1 + 0.3 * k), (2, -0.25 * k, 2.1 + 0.3 * k), 0.007, "steel", seg=3, caps=False)
    return m


@model
def pylon():
    """Steel lattice mast, arms across the line (x)."""
    m = Model("pylon", ao=False)
    h, b, t = 13.6, 1.05, 0.3
    w = lambda z: b + (t - b) * z / h
    for x in (-1, 1):
        for y in (-1, 1):
            m.tube((x * b, y * b, 0), (x * t, y * t, h), 0.055, "galv", seg=4, smooth=False).box(x * b, y * b, 0, 0.5, 0.5, 0.25, "conc")
    z, n = 0.4, 0
    while z < h - 0.6:
        z1 = min(h - 0.2, z + w(z) * 1.9)
        a, c = w(z), w(z1)
        for s in (-1, 1):
            f = 1 if n % 2 else -1
            m.tube((-a * f, s * a, z), (c * f, s * c, z1), 0.028, "galv", seg=3, smooth=False, caps=False)
            m.tube((s * a, -a * f, z), (s * c, c * f, z1), 0.028, "galv", seg=3, smooth=False, caps=False)
            m.tube((-c, s * c, z1), (c, s * c, z1), 0.022, "galv", seg=3, smooth=False, caps=False)
            m.tube((s * c, -c, z1), (s * c, c, z1), 0.022, "galv", seg=3, smooth=False, caps=False)
        z, n = z1, n + 1
    for s in (-1, 1):
        for y in (-0.3, 0.3):
            m.tube((s * 0.3, y, 12.3), (s * 2.1, 0, 12.3), 0.035, "galv", seg=4, smooth=False).tube((s * 0.3, y, 13.2), (s * 2.1, 0, 12.35), 0.03, "galv", seg=4, smooth=False)
        _insulator(m, s * 2.0, 11.65)
        m.cyl(s * 2.0, 0, 11.95, 0.03, 0.4, "steel", seg=6)
    _insulator(m, 0, 11.65)
    m.cyl(0, 0, 11.95, 0.03, 0.3, "steel", seg=6).box(0, 0, 12.2, 0.7, 0.1, 0.08, "galv", bottom=True)
    return m.box(0, -b * 0.9, 1.9, 0.5, 0.03, 0.35, "yellow", bottom=True)


def _house(name, w, d, h, floors, wall, roof, flat=False):
    def f():
        m = Model(name)
        m.box(0, 0, 0, w, d, h, wall).box(0, 0, 0, w + 0.12, d + 0.12, 0.45, "concd")
        fh = h / floors
        for k in range(floors):
            n = max(2, int(w / 2.6))
            for y, o in ((-d / 2, -1), (d / 2, 1)):
                if flat:
                    m.windows("x", y, -w / 2 + 0.5, w / 2 - 0.5, 0.9 + k * fh, min(1.5, fh * 0.5), n, gap=1.1, out=o, frame=False)
                else:
                    m.windows("x", y, -w / 2 + 0.5, w / 2 - 0.5, 0.9 + k * fh, min(1.4, fh * 0.5), n, gap=1.3, out=o, c="frame", frame=o < 0)
            for x, o in ((-w / 2, -1), (w / 2, 1)):
                m.windows("y", x, -d / 2 + 0.6, d / 2 - 0.6, 0.9 + k * fh, min(1.4, fh * 0.5), max(1, int(d / 3.5)), gap=1.5, out=o, frame=False)
            if flat and k:
                m.box(0, 0, k * fh + 0.2, w + 0.08, d + 0.08, 0.16, "concl")
                for x in (-w / 4, w / 4):
                    m.box(x, -d / 2 - 0.55, k * fh + 0.35, 2.4, 1.1, 0.12, "concl", bottom=True).box(x, -d / 2 - 1.07, k * fh + 0.47, 2.4, 0.06, 0.9, "framed")
        if flat:
            m.rooftop(0, 0, h, w + 0.1, d + 0.1, 1).box(w / 5, 0, h, 3.4, 3.4, 2.4, wall).box(w / 5, 0, h + 2.4, 3.7, 3.7, 0.15, "concl", bottom=True)
        else:
            m.gable(0, 0, h, w, d, d * 0.35, roof, wall, over=0.5).box(w / 4, d / 6, h + d * 0.12, 0.8, 0.8, d * 0.32, "brickd").box(w / 4, d / 6, h + d * 0.44, 0.95, 0.95, 0.12, "concl", bottom=True)
            m.door("x", -d / 2, -w / 2 + w / max(2, int(w / 2.6)), 1.0, 2.1, "warn", out=-1, z=0)
            hedge_y = -d / 2 - 2.2
            m.box(0, hedge_y, 0, w, 0.08, 0.9, "wood").box(w / 2 + 2.4, 0.5, 0, 3.4, 5.4, 2.5, "concl").gable(w / 2 + 2.4, 0.5, 2.5, 3.4, 5.4, 0.8, roof, "concl")
        return m
    REG[name] = f


_house("town_house_a", 9, 7, 5, 2, "cream", "tile")
_house("town_house_b", 11, 7, 3.2, 1, "brickl", "tiled")
_house("town_block_a", 22, 11, 16, 5, "concl", "roof", True)
_house("town_block_b", 15, 13, 26, 8, "brickl", "roof", True)


@model
def farm_barn():
    m = Model("farm_barn")
    hall(m, 0, 0, 14, 8, 4.4, "red", 0.6)
    m.gable(0, 0, 4.55, 14, 8, 3, "roofl", "red").door("x", -4, 0, 3.4, 3.4, "grey", out=-1, z=0).windows("x", -4, -6.5, -2.6, 1.6, 1.0, 2, out=-1, gap=1.0).windows("x", -4, 2.6, 6.5, 1.6, 1.0, 2, out=-1, gap=1.0)
    m.cyl(9.6, 1, 0, 1.6, 8, "galv", seg=24).ball(9.6, 1, 8, 1.6, "galv", 24, 10, 0.7, half=True, layer="metal").ladder(9.6, -0.7, 0.3, 8.6)
    for k in range(9):
        m.cyl(9.6, 1, 0.5 + k * 0.9, 1.62, 0.06, "steell", seg=24)
    for i in range(5):  # round bales
        m.tube((-9.4 + (i % 2) * 1.6, -2 + i * 1.3, 0.65), (-8.2 + (i % 2) * 1.6, -2 + i * 1.3, 0.65), 0.65, "sandbag", seg=16)
    return m


@model
def wind_turbine():
    m = Model("wind_turbine")
    m.cyl(0, 0, 0, 2.2, 0.5, "conc", seg=20).cyl(0, 0, 0.5, 1.2, 37.5, "frame", 0.65, seg=20).cbox(0, 0.6, 37.6, 1.7, 4.6, 1.8, "frame", 0.35).door("x", -1.15, 0, 0.8, 1.9, "grey", out=-1, z=0.5)
    m.box(0, 2.2, 39.4, 0.6, 0.6, 0.3, "framed")
    m.part("rotor", (0, -2, 38.4)).ball(0, -2, 38.4, 0.85, "frame", 16, 12, layer="plain").tube((0, -2, 38.4), (0, -1.5, 38.4), 0.8, "frame", seg=16)
    sec = ((0.6, 0.32, 0.3, 0.6), (2.0, 0.45, 0.28, 0.5), (4, 0.95, 0.16, 0.32), (9, 0.65, 0.1, 0.16), (14, 0.4, 0.06, 0.06), (17.5, 0.12, 0.03, 0.0))
    for k in range(3):
        a = 2 * math.pi * k / 3
        dr, du = Vector((math.sin(a), 0, math.cos(a))), Vector((math.cos(a), 0, -math.sin(a)))
        for s0, s1 in zip(sec, sec[1:]):
            pts = []
            for t, w, th, tw in (s0, s1):
                c, f = du * math.cos(tw) + Vector((0, 1, 0)) * math.sin(tw), Vector((0, 1, 0)) * math.cos(tw) - du * math.sin(tw)
                o = Vector((0, -2, 38.4)) + dr * t
                pts += [tuple(o + c * w), tuple(o + f * th + c * w * 0.35), tuple(o - f * th + c * w * 0.35), tuple(o - c * w)]
            m.hull(pts, "frame")
    return m


__all__ = ["REG", "curtain"]
