"""Modules of the big plants: the shops that stand round a main hall, each a house of its own that the player places
and turns freely near it (user, 2026-12-17). After the reference renders: light grey panel halls of different heights,
flat roofs behind parapets, rows of small windows, outside steel stairs, tanks, towers and red and white stacks. Each
module has its own shape so that a plant reads as a group of buildings, not one box."""

import math

from buildings import text
from interior import CUT, frame, furnace, lathe, rack
from kit import Model
from plant_kit import fan, silo, wet_cooler
from stroy import arches, brickstack, chimney, cyclone, lantern, ribbon, shells, trestle
from works_small import (barrels, base, bars, crates, door, downpipe, drill, eaves, flue, gates, grinder, house, hut,
                         insulators, mass, mono, one, parapet, piers, pitch, side, smoke, stair, tyres, vent, wbench, win)


# ================================================================== pieces ==
def hall(m, x, y, w, d, h, c="siding", gaps=(), band="blue", plinth="concd", units=1, roof=True, corners="white"):
    """Walls of light panels with a coloured band under a flat roof behind a parapet."""
    hut(m, x, y, w, d, h, c, gaps, plinth, 0.6, 0.25, corners=corners)
    m.reveal = "concl"
    z = 0.15 + h
    if band:
        m.part("shell")
        for s in "snwe":
            axis, fixed, o, a0, a1 = side(x, y, w, d, s)
            m.wbox(axis, fixed, o, (a0 + a1) / 2, 0, z - 1.0, a1 - a0 + 0.04, 0.04, 0.55, band)
    if roof:
        m.part("shell").rooftop(x, y, z, w + 0.1, d + 0.1, units)
    return m.part("shell")


def fire_stair(m, axis, fixed, out, a, z1, run=3.4, w=1.0, c="steel"):
    """Steel stair in flights that turn back on landings, up the outside of a wall to its roof."""
    px, py = (a, fixed) if axis == "x" else (fixed, a)
    rz = {("x", -1): 0, ("x", 1): 180, ("y", 1): 90, ("y", -1): -90}[(axis, out)]
    m.part("body")
    o = m.push(px, py, 0, rz)
    y = -(w / 2 + 0.15)
    n = max(2, round((z1 - 0.15) / 1.9))
    rise = (z1 - 0.15) / n
    for i in range(n):
        z0 = 0.15 + i * rise
        if i % 2 == 0:
            stair(m, 0.0, y, z0, z0 + rise, run, 0, w, c)
            e = run + 0.6
        else:
            stair(m, run, y, z0, z0 + rise, run, 180, w, c)
            e = -0.6
        m.box(e, y, z0 + rise - 0.08, 1.2, w + 0.1, 0.08, "diamond", bottom=True)
        for s in (-1, 1):
            m.tube((e + 0.55 * (1 if e > 0 else -1), y + s * w / 2, 0.15), (e + 0.55 * (1 if e > 0 else -1), y + s * w / 2, z0 + rise + 1.0), 0.04, c, seg=4)
    return m.pop(o)


def band(m, x, y, w, d, z, h, c, sides="snwe"):
    """Stripe round the walls."""
    for s in sides:
        axis, fixed, o, a0, a1 = side(x, y, w, d, s)
        m.wbox(axis, fixed, o, (a0 + a1) / 2, 0, z, a1 - a0 + 0.04, 0.04, h, c)
    return m


def tank(m, x, y, r, h, c="frame", z=0.15, ladder=True):
    """Upright tank with a flat cone on top and a ladder."""
    m.cyl(x, y, z, r + 0.08, 0.3, "concl", seg=20).cyl(x, y, z + 0.3, r, h, c, seg=20)
    m.cyl(x, y, z + 0.3 + h, r, 0.5, c, r2=r * 0.25, seg=20)
    if ladder:
        m.ladder(x + r + 0.12, y, z + 0.3, z + h + 0.3, 1, 0)
    return m.rail([(x + math.cos(t) * r * 0.95, y + math.sin(t) * r * 0.95, z + h + 0.3) for t in (i * 2 * math.pi / 10 for i in range(11))], 0.9, "steell")


def works(m, *spots):
    """Places where the workers of a module stand."""
    m.part("inside")
    for x, y, rz in spots:
        m.note("work", x, y, 0, rz)
    return m.part("body")


# ======================================================= vehicle assembly ==
@one
def armour_shop():
    """Tall panel hall where the plates are cut and bent, a glazed lantern on the roof, a two-floor office at its end."""
    m = Model("armour_shop")
    base(m, 31, 17, "slabd", (0, 0, 29, 15, "conc"))
    house(m, 0, 0, 29, 15)
    xh, wh, h = -3.0, 23.0, 9.5
    y0, y1 = -7.5, 7.5
    hall(m, xh, 0, wh, 15, h, "siding", [("s", -6.0, 5.2)], "blue", units=0)
    lantern(m, xh, 0, 0.15 + h + 0.12, 16.0, 4.0, 1.6)
    gates(m, "x", y0, -6.0, 5.2, 5.6, "gate", lamp=False)
    m.lamp("x", y0, -1, -6.0, 6.2)
    for yy, o in ((y0, -1), (y1, 1)):
        ribbon(m, "x", yy, o, xh - wh / 2 + 0.8, -9.2 if o < 0 else xh + wh / 2 - 0.8, 6.3, 1.4, 4.0)
        ribbon(m, "x", yy, o, -2.8, xh + wh / 2 - 0.8, 6.3, 1.4, 4.0) if o < 0 else None
        win(m, "x", yy, o, -2.5, xh + wh / 2 - 0.8, 1.4, 1.3, 4, 1.4)
    win(m, "y", xh - wh / 2, -1, -5.5, 5.5, 6.3, 1.4, 4, 1.5)
    text(m, "ЦЕХ БРОНЕЛИСТА", "x", y0 - 0.06, -1, 1.6, 4.2, 0.36, "frame")
    # the office block: lower, white, two floors, its own stair
    xo, wo, do, ho = 11.5, 6.0, 11.0, 6.8
    yo = y0 + do / 2
    hall(m, xo, yo, wo, do, ho, "white", [("s", xo - 1.2, 1.0)], "blue", units=1)
    door(m, "x", y0, -1, xo - 1.2, 1.0, 2.1, "gate", lamp=True)
    for k in (1.2, 4.6):
        win(m, "x", y0, -1, xo - 0.2, xo + 2.8, k, 1.2, 2, 1.0)
        win(m, "y", xo + wo / 2, 1, yo - 4.6, yo + 4.6, k, 1.2, 4, 1.0)
    fire_stair(m, "x", yo + do / 2, 1, xo + 2.0, 0.15 + ho, 3.0)
    downpipe(m, "x", y0, -1, xh + wh / 2 - 0.3, 0.15 + h)
    downpipe(m, "y", xh - wh / 2, -1, y1 - 0.4, 0.15 + h)
    m.part("inside")
    frame(m, xh, 0, wh - 1.0, 13.0, 7.6)
    for i in range(3):   # plates in stacks and a bending press
        m.box(-12.0 + i * 2.6, 4.6, 0.15, 2.2, 3.2, 0.3 + 0.15 * i, "steel")
    m.box(2.0, 3.6, 0.15, 5.0, 1.6, 2.8, "machineb").box(2.0, 3.6, 2.95, 5.4, 1.2, 0.6, "machineb")
    for i in range(2):
        wbench(m, -2.0 + i * 5.0, -3.4, 0, 3.2, "parts", 1)
    return works(m, (-1.0, 2.2, 0), (4.0, 2.2, 0), (-10.0, 2.6, 180), (11.0, -1.5, 90))


@one
def wheel_shop():
    """Low red brick shop under three north lights, pilasters between the windows."""
    m = Model("wheel_shop")
    base(m, 21, 15, "slabd", (0, 0, 19, 13, "conc"))
    w, d, h = 19.0, 13.0, 4.3
    y0 = -d / 2
    gaps = [("s", -5.0, 3.4)]
    hut(m, 0, 0, w, d, h, "brick", gaps, "concd", 0.5, 0.3)
    m.reveal = "brick"
    piers(m, 0, 0, w, d, h, "brick", 3.2, "swe", gaps)
    eaves(m, 0, 0, w, d, 0.15 + h - 0.42, "brick", "sn", teeth=False)
    m.part("shell")
    teeth = 3
    for i in range(teeth):   # saw teeth, glazed to the north
        yy = y0 + d * (i + 0.5) / teeth
        mono(m, 0, yy, 0.15 + h, w, d / teeth, 1.7, "roofl", "brick", 0.0 if 0 < i < teeth - 1 else 0.25, hi="n")
        m.pane("x", yy + d / teeth / 2, 1, 0, 0.15 + h + 0.15, w - 1.0, 1.3, 0.02, 12 * 16 + 2)
    gates(m, "x", y0, -5.0, 3.4, 3.2, "gate", lamp=False)
    m.lamp("x", y0, -1, -5.0, 3.8)
    door(m, "x", y0, -1, 5.6, 1.0, 2.1, "woodd", lamp=True)
    win(m, "x", y0, -1, -1.8, 8.6, 1.4, 1.6, 3, 1.4, skip=(2,))
    win(m, "x", d / 2, 1, -8.6, 8.6, 1.4, 1.6, 5, 1.4)
    for s in (-1, 1):
        win(m, "y", s * w / 2, s, -4.8, 4.8, 1.4, 1.6, 3, 1.4)
    text(m, "КАТКИ", "x", y0 - 0.06, -1, 1.6, 3.4, 0.32, "frame")
    m.part("inside")
    for i in range(3):   # tyre presses
        m.box(-6.0 + i * 4.0, 2.8, 0.15, 1.6, 1.4, 2.2, "machinew").cyl(-6.0 + i * 4.0, 2.0, 0.9, 0.42, 0.24, "rubber", seg=14)
    tyres(m, 6.5, 3.0, 5, 0.42)
    tyres(m, 6.5, 1.6, 4, 0.42)
    wbench(m, 2.0, -3.6, 0, 3.0, "parts", 1)
    return works(m, (-6.0, 1.2, 180), (-2.0, 1.2, 180), (2.0, -2.8, 0))


@one
def track_shop():
    """A brick forge with two tall stacks and a ridge ventilator, a lower panel hall for linking the tracks."""
    m = Model("track_shop")
    base(m, 25, 15, "slabd", (0, 0, 23, 13, "conc"))
    house(m, 0, 0, 23, 13)
    y0 = -6.5
    xf, wf, hf = -4.5, 14.0, 6.4
    hut(m, xf, 0, wf, 13, hf, "brickl", [("s", xf + 2.0, 3.6)], "concd", 0.5, 0.3)
    m.reveal = "brick"
    piers(m, xf, 0, wf, 13, hf, "brickl", 3.4, "snw", [("s", xf + 2.0, 3.6)])
    eaves(m, xf, 0, wf, 13, 0.15 + hf - 0.42, "brickl", "sn")
    pitch(m, xf, 0, 0.15 + hf, wf, 13, 1.6, "roof", "brickl", 0.3)
    lantern(m, xf, 0, 0.15 + hf + 1.2, 10.0, 2.2, 1.0, c="framed", roof="roof")
    gates(m, "x", y0, xf + 2.0, 3.6, 3.8, "gate", lamp=False)
    arches(m, "x", y0, -1, xf - wf / 2 + 0.6, xf - 1.0, 1.6, 2.6, 2, 1.3, "brickl", "brickd", "concl")
    arches(m, "x", 6.5, 1, xf - wf / 2 + 0.6, xf + wf / 2 - 0.6, 1.6, 2.6, 4, 1.3, "brickl", "brickd", "concl")
    arches(m, "y", xf - wf / 2, -1, -4.4, 4.4, 1.6, 2.6, 3, 1.3, "brickl", "brickd", "concl")
    for k in (-1.0, 3.4):
        brickstack(m, xf - 4.0, k, 0.55, 15.0, "brick", 2.0)
    # the linking hall
    xl, wl, hl = 7.0, 9.0, 4.4
    hall(m, xl, 0, wl, 13, hl, "siding", [("s", xl, 3.2)], "green", units=1)
    gates(m, "x", y0, xl, 3.2, 3.2, "gate", lamp=False)
    m.lamp("x", y0, -1, xl - 2.2, 3.6)
    for o, yy in ((1, 6.5),):
        ribbon(m, "x", yy, o, xl - wl / 2 + 0.6, xl + wl / 2 - 0.6, 1.8, 1.2, 3.0)
    ribbon(m, "y", xl + wl / 2, 1, -5.6, 5.6, 1.8, 1.2, 3.0)
    text(m, "ТРАКИ", "x", y0 - 0.06, -1, xl, 3.75, 0.3, "frame")
    m.part("inside")
    furnace(m, xf - 3.4, 1.0, 0.8)
    m.box(xf + 1.0, 2.6, 0.15, 1.2, 1.2, 0.85, "black").box(xf + 1.0, 2.6, 1.0, 0.6, 0.9, 0.18, "steel")
    m.box(xf + 3.4, 3.0, 0.15, 1.6, 1.6, 3.2, "machineb")
    for i in range(3):
        m.box(xl, -2.5 + i * 2.2, 0.15, 6.0, 0.5, 0.18, "track")
    return works(m, (xf + 1.0, 1.6, 0), (xf - 2.0, 0.0, 90), (xl, 2.4, 180))


@one
def turret_shop():
    """The tallest shop: a white panel box with a stair tower that stands above the roof and two bands of windows."""
    m = Model("turret_shop")
    base(m, 23, 19, "slabd", (0, 0, 21, 17, "conc"))
    house(m, 0, 0, 21, 17)
    y0, y1 = -8.5, 8.5
    xm, wm, h = -1.8, 17.4, 11.0
    hall(m, xm, 0, wm, 17, h, "white", [("s", xm - 1.5, 5.6)], "blue", units=3)
    gates(m, "x", y0, xm - 1.5, 5.6, 6.4, "gate", lamp=False)
    m.lamp("x", y0, -1, xm - 1.5, 7.0)
    m.wbox("x", y0, -1, xm - 1.5, 0, 6.65, 6.6, 1.2, 0.2, "concl")
    for yy, o in ((y0, -1), (y1, 1)):
        ribbon(m, "x", yy, o, xm - wm / 2 + 0.6, xm + wm / 2 - 0.6, 8.0, 1.5, 3.4)
    ribbon(m, "x", y1, 1, xm - wm / 2 + 0.6, xm + wm / 2 - 0.6, 2.0, 1.3, 3.4)
    win(m, "x", y0, -1, xm + 2.2, xm + wm / 2 - 0.6, 2.0, 1.3, 2, 1.4)
    win(m, "y", xm - wm / 2, -1, -6.8, 6.8, 2.0, 1.3, 4, 1.4)
    ribbon(m, "y", xm - wm / 2, -1, -7.4, 7.4, 8.0, 1.5, 3.7)
    fire_stair(m, "y", xm - wm / 2, -1, 2.6, 0.15 + h, 3.4)
    text(m, "БАШЕННЫЙ ЦЕХ", "x", y0 - 0.06, -1, xm + 4.2, 9.75, 0.34, "frame")
    # stair tower at the east end, glazed from top to bottom
    xt, wt, ht = 8.7, 3.6, 13.8
    for yy, dd in ((-5.5, 6.0),):
        mass(m, xt, yy, wt, dd, 0.15, 0.15 + ht, "panell")
        m.box(xt, yy, 0.15, wt + 0.14, dd + 0.14, 0.6, "concd")
        m.part("shell").box(xt, yy, 0.15 + ht, wt + 0.3, dd + 0.3, 0.3, "concl", bottom=True)
        m.pane("y", xt + wt / 2, 1, yy, 1.0, 1.2, ht - 1.6, 0.03, 1 * 16 + 9)
        m.pane("x", yy - dd / 2, -1, xt, 1.0, 1.2, ht - 1.6, 0.03, 1 * 16 + 9)
        door(m, "x", yy - dd / 2, -1, xt + 1.0, 0.9, 2.1, "gate")
    for yy in (2.0, 6.0):
        win(m, "y", xt + wt / 2 - 1.8 + wm * 0, 1, yy - 1.0, yy + 1.0, 4.0, 1.2, 1, 1.2)
    m.part("inside")
    frame(m, xm, 0, wm - 1.0, 15.0, 8.8)
    for i in range(2):   # turret rings on turning stands
        cx = xm - 4.0 + i * 7.0
        m.cyl(cx, 2.5, 0.15, 1.6, 0.6, "machineb", seg=18).cyl(cx, 2.5, 0.75, 1.4, 1.1, "olive", r2=1.1, seg=18)
    wbench(m, xm + 2.0, -5.0, 0, 3.2, "parts", 1)
    return works(m, (xm - 4.0, 0.4, 0), (xm + 3.0, 0.4, 0), (xm + 2.0, -4.2, 0))


@one
def power_pack_shop():
    """Low panel hall with a concrete test cell at its end: two exhaust stacks with silencers and a cooler on the roof."""
    m = Model("power_pack_shop")
    base(m, 19, 15, "slabd", (0, 0, 17, 13, "conc"))
    house(m, 0, 0, 17, 13)
    y0 = -6.5
    xh, wh, h = -2.5, 12.0, 5.4
    hall(m, xh, 0, wh, 13, h, "siding", [("s", xh - 1.0, 3.6)], "warn", units=1)
    gates(m, "x", y0, xh - 1.0, 3.6, 3.6, "gate", lamp=False)
    m.lamp("x", y0, -1, xh + 1.6, 4.0)
    ribbon(m, "x", 6.5, 1, xh - wh / 2 + 0.6, xh + wh / 2 - 0.6, 2.0, 1.3, 3.6)
    ribbon(m, "y", xh - wh / 2, -1, -5.6, 5.6, 2.0, 1.3, 3.7)
    win(m, "x", y0, -1, xh + 1.4, xh + wh / 2 - 0.4, 2.0, 1.3, 2, 1.2)
    fan(m, xh - 2.0, 2.0, 0.15 + h + 0.12, 0, 0.8, 1.2)
    # test cell: thick concrete, louvres, the stacks
    xc, wc, hc = 6.0, 5.0, 4.2
    m.part("body").box(xc, 0, 0.15, wc, 13, CUT - 0.15, "concl", step=4)
    m.part("shell").box(xc, 0, CUT, wc, 13, hc + 0.15 - CUT, "concl", step=4).box(xc, 0, 0.15 + hc, wc + 0.3, 13.3, 0.3, "concd", bottom=True)
    for yy in (-3.6, 0.0, 3.6):
        m.wbox("y", xc + wc / 2, 1, yy, 0, 1.4, 1.8, 0.06, 1.6, "framed").wbox("y", xc + wc / 2, 1, yy, 0.06, 1.45, 1.7, 0.03, 1.5, "grille")
    door(m, "x", y0, -1, xc, 1.2, 2.2, "gate")
    for yy in (-3.0, 2.2):
        m.cyl(xc + 0.6, yy, 0.45 + hc, 0.5, 2.0, "galv", seg=14).cyl(xc + 0.6, yy, 2.45 + hc, 0.24, 3.6, "galv", seg=10)
        m.cyl(xc + 0.6, yy, 6.05 + hc, 0.34, 0.2, "galv", r2=0.26, seg=10).note("smoke", xc + 0.6, yy, 6.4 + hc, r=0.4)
    wet_cooler(m, xc - 1.0, -0.4, 90, 1, 0.45 + hc)
    text(m, "СИЛОВЫЕ УСТАНОВКИ", "x", y0 - 0.06, -1, xh, 4.6, 0.28, "frame")
    m.part("inside")
    for i in range(2):
        m.box(xh - 3.0 + i * 4.2, 2.6, 0.15, 1.2, 2.6, 0.5, "steel")
        m.box(xh - 3.0 + i * 4.2, 2.6, 0.65, 1.1, 1.8, 1.0, "olive").box(xh - 3.0 + i * 4.2, 3.9, 0.65, 1.2, 0.6, 1.3, "black")
    return works(m, (xh - 1.2, 2.6, -90), (xh + 3.0, 2.6, -90), (xc, -3.0, 90))


# ======================================================== artillery plant ==
@one
def barrel_shop():
    """Long narrow hall where the barrels are bored, a tall tower at its end for hardening them standing up."""
    m = Model("barrel_shop")
    base(m, 38, 14, "slabd", (0, 0, 36, 12, "conc"))
    house(m, 0, 0, 35, 11)
    y0 = -5.5
    xh, wh, h = 3.0, 29.0, 6.0
    hut(m, xh, 0, wh, 11, h, "siding", [("s", xh + 11.0, 3.2)], "concd", 0.6, 0.25, corners="white")
    m.reveal = "concl"
    band(m, xh, 0, wh, 11, 0.15 + h - 1.0, 0.5, "red", "sn")
    pitch(m, xh, 0, 0.15 + h, wh, 11, 1.3, "roof", "siding", 0.35)
    gates(m, "x", y0, xh + 11.0, 3.2, 3.4, "gate", lamp=False)
    for yy, o in ((y0, -1), (5.5, 1)):
        ribbon(m, "x", yy, o, xh - wh / 2 + 0.6, xh + 9.0 if o < 0 else xh + wh / 2 - 0.6, 2.6, 1.4, 3.6)
    for k in range(3):
        vent(m, xh - 8.0 + k * 8.0, 0, 0.15 + h + 1.1, 0.3, 0.9)
    # hardening tower
    xt, wt, dt, ht = -14.0, 6.0, 7.0, 17.0
    mass(m, xt, 0, wt, dt, 0.15, 0.15 + ht, "panell")
    m.part("body").box(xt, 0, 0.15, wt + 0.14, dt + 0.14, 0.6, "concd")
    m.part("shell").box(xt, 0, 0.15 + ht, wt + 0.3, dt + 0.3, 0.35, "concl", bottom=True)
    for s in (-1, 1):   # louvres at the top, narrow windows up the shaft
        m.wbox("x", s * dt / 2, s, xt, 0, ht - 3.0, wt - 1.2, 0.06, 2.2, "grille")
        m.pane("x", s * dt / 2, s, xt - 1.4, 2.2, 0.9, ht - 6.0, 0.03, 1 * 16 + 9)
    m.box(xt, 0, 0.5 + ht, 2.0, 2.0, 1.4, "panell").box(xt, 0, 1.9 + ht, 2.4, 2.4, 0.15, "concl", bottom=True)
    fire_stair(m, "y", xt - wt / 2, -1, -2.4, 0.15 + ht, 2.6, 0.9)
    door(m, "x", -dt / 2, -1, xt + 1.4, 1.0, 2.2, "gate", lamp=True)
    text(m, "СТВОЛЬНЫЙ ЦЕХ", "x", y0 - 0.06, -1, xh - 4.0, 5.15, 0.32, "frame")
    m.part("inside")
    for i in range(3):   # boring lathes in a row
        lathe(m, xh - 9.0 + i * 6.5, 1.6, 0, 5.6, 0.12)
    bars(m, xh + 6.0, -2.6, 6.0, 5, 1.0, c="steel steell")
    return works(m, (xh - 9.0, 0.6, 0), (xh - 2.5, 0.6, 0), (xh + 4.0, 0.6, 0), (xt, -1.6, 180))


@one
def carriage_shop():
    """Brick shop of the fifties: pilasters, tall round-headed windows, a gable with a cornice, a gate in the middle."""
    m = Model("carriage_shop")
    base(m, 24, 18, "slabd", (0, 0, 22, 16, "conc"))
    w, d, h = 21.0, 15.0, 6.2
    y0 = -d / 2
    gaps = [("s", 0.0, 4.2)]
    hut(m, 0, 0, w, d, h, "brick", gaps, "concd", 0.7, 0.3)
    m.reveal = "brick"
    piers(m, 0, 0, w, d, h, "brick", 3.5, "snwe", gaps, wide=0.6)
    eaves(m, 0, 0, w, d, 0.15 + h - 0.42, "brick", "we")
    pitch(m, 0, 0, 0.15 + h, w, d, 3.0, "roofl", "brick", 0.4, along="y")
    m.part("shell").box(0, y0 - 0.05, 0.15 + h - 0.3, w + 0.4, 0.5, 0.3, "concl")
    gates(m, "x", y0, 0.0, 4.2, 4.0, "gate", lamp=False)
    m.wbox("x", y0, -1, 0, 0, 4.25, 5.0, 0.4, 0.3, "concl")
    arches(m, "x", y0, -1, -w / 2 + 0.6, -2.6, 1.4, 3.4, 2, 1.4, "brick", "brickd", "concl")
    arches(m, "x", y0, -1, 2.6, w / 2 - 0.6, 1.4, 3.4, 2, 1.4, "brick", "brickd", "concl")
    arches(m, "x", d / 2, 1, -w / 2 + 0.6, w / 2 - 0.6, 1.4, 3.4, 5, 1.4, "brick", "brickd", "concl")
    for s in (-1, 1):
        arches(m, "y", s * w / 2, s, -6.6, 6.6, 1.4, 3.4, 4, 1.4, "brick", "brickd", "concl")
    m.part("shell").pane("x", y0, -1, 0, 0.15 + h + 0.4, 1.6, 1.6, 0.03, 2 * 16 + 2)
    text(m, "ЛАФЕТНЫЙ ЦЕХ", "x", y0 - 0.06, -1, 0, 5.0, 0.3, "frame")
    for s in (-1, 1):
        downpipe(m, "y", s * w / 2, s, -6.9, 0.15 + h)
        downpipe(m, "y", s * w / 2, s, 6.9, 0.15 + h)
    m.part("inside")
    for i in range(2):   # gun trails on trestles
        m.box(-4.0 + i * 8.0, 2.0, 0.15, 0.4, 3.0, 0.8, "steel").box(-4.0 + i * 8.0, 2.0, 0.95, 1.0, 4.4, 0.3, "olive")
    wbench(m, -5.0, -4.6, 0, 3.6, "parts", 1)
    wbench(m, 5.0, -4.6, 0, 3.6, "parts", 1)
    return works(m, (-4.0, 0.0, 0), (4.0, 0.0, 0), (5.0, -3.8, 0))


@one
def proof_butt():
    """Earth bank against which every barrel fires its proof rounds, a concrete pad and a bunker for the crew."""
    m = Model("proof_butt")
    base(m, 24, 14, "trod", (0, 0, 22, 12, "earth"))
    house(m, 0, 0, 21, 11)
    m.part("body")
    m.hull([(x, y, z) for x, y, z in ((-10.5, 2.0, 0.15), (10.5, 2.0, 0.15), (-10.5, 5.5, 0.15), (10.5, 5.5, 0.15),
                                      (-8.5, 3.6, 4.6), (8.5, 3.6, 4.6), (-8.5, 4.8, 4.6), (8.5, 4.8, 4.6))], "earth", bev=0)
    m.box(0, 1.9, 0.15, 17.0, 0.4, 3.6, "woodd")   # sleepers that catch the rounds
    m.box(2.0, -2.0, 0.15, 7.0, 4.0, 0.25, "concl")
    for s in (-1, 1):
        m.box(2.0 + s * 2.8, -2.0, 0.4, 0.4, 2.6, 0.5, "steel")
    # the bunker: thick walls, slits, earth on the roof
    xb, wb, db, hb = -6.5, 5.0, 4.0, 2.6
    hut(m, xb, -3.0, wb, db, hb, "concl", [("s", xb - 1.2, 1.0)], "concd", 0.3, 0.4)
    m.reveal = "concl"
    m.part("shell").box(xb, -3.0, 0.15 + hb, wb + 0.4, db + 0.4, 0.4, "concd", bottom=True)
    m.hull([(xb + i * (wb / 2 - k), -3.0 + j * (db / 2 - k), 0.55 + hb + z) for i in (-1, 1) for j in (-1, 1) for k, z in ((0.1, 0), (0.8, 0.6))], "earth", bev=0)
    door(m, "x", -5.0, -1, xb - 1.2, 0.9, 2.0, "gate")
    for a in (xb + 0.4, xb + 1.8):
        m.wbox("x", -5.0, -1, a, 0, 1.6, 0.9, 0.04, 0.22, "black")
    m.wbox("y", xb + wb / 2, 1, -3.0, 0, 1.6, 2.4, 0.04, 0.22, "black")
    m.part("body")
    m.tube((7.5, -3.8, 0.15), (7.5, -3.8, 7.0), 0.05, "steell", seg=6)
    m.box(7.5, -3.6, 6.2, 0.04, 0.9, 0.6, "warn")
    m.lamp("x", -5.0, -1, xb + 1.0, 2.4)
    return works(m, (xb, -3.0, 90), (3.4, -3.2, 0))


# ============================================================= small arms ==
@one
def barrel_mill():
    """Long white brick shop, flat roof with roof lights, a red band at the windows, a tall thin flue."""
    m = Model("barrel_mill")
    base(m, 24, 14, "slabd", (0, 0, 22, 12, "conc"))
    w, d, h = 21.0, 11.0, 4.6
    y0 = -d / 2
    hut(m, 0, 0, w, d, h, "brickw", [("s", -7.8, 1.2)], "brick", 0.7, 0.3)
    m.reveal = "brickw"
    m.part("shell")
    band(m, 0, 0, w, d, 1.2, 0.12, "brick")
    band(m, 0, 0, w, d, 3.0, 0.12, "brick")
    parapet(m, 0, 0, 0.15 + h, w, d, "brickw", 0.6)
    for i in range(4):   # roof lights
        m.box(-6.0 + i * 4.0, 0, 0.15 + h, 2.2, 3.2, 0.5, "concl").box(-6.0 + i * 4.0, 0, 0.65 + h, 2.0, 3.0, 0.06, "framed")
        m.quad((-7.0 + i * 4.0, -1.5, 0.72 + h), (-5.0 + i * 4.0, -1.5, 0.72 + h), (-5.0 + i * 4.0, 1.5, 0.95 + h), (-7.0 + i * 4.0, 1.5, 0.95 + h), "blue", "glass", panes=2 * 16 + 3)
    door(m, "x", y0, -1, -7.8, 1.2, 2.2, "gate", lamp=True)
    for yy, o in ((y0, -1), (d / 2, 1)):
        win(m, "x", yy, o, -6.4 if o < 0 else -9.6, 9.6, 1.35, 1.5, 7 if o < 0 else 8, 1.2)
    for s in (-1, 1):
        win(m, "y", s * w / 2, s, -3.6, 3.6, 1.35, 1.5, 3, 1.2)
    smoke(m, 8.6, 3.4, 4.0, 10.0, 0.22, "galv", note=0.4)
    text(m, "СТВОЛЫ", "x", y0 - 0.06, -1, 1.6, 3.35, 0.24, "frame")
    m.part("inside")
    for i in range(4):
        lathe(m, -6.0 + i * 4.2, 2.4, 0, 3.2, 0.05)
    return works(m, (-6.0, 1.4, 0), (-1.8, 1.4, 0), (2.4, 1.4, 0))


@one
def stock_shop():
    """Joiners' shop of rendered brick under a steep roof, a brick drying kiln with an iron flue at its end."""
    m = Model("stock_shop")
    base(m, 20, 14, "slabd", (0, 0, 18, 12, "floorw"))
    house(m, 0, 0, 17, 11)
    y0 = -5.5
    xs, ws, h = -2.0, 13.0, 3.6
    hut(m, xs, 0, ws, 11, h, "rendery", [("s", xs - 2.0, 2.6)], "brick", 0.6, 0.3)
    pitch(m, xs, 0, 0.15 + h, ws, 11, 3.2, "asb", "rendery", 0.45)
    gates(m, "x", y0, xs - 2.0, 2.6, 2.8, "woodd", lamp=False)
    win(m, "x", y0, -1, xs + 0.2, xs + ws / 2 - 0.4, 1.2, 1.2, 3, 0.9)
    win(m, "x", 5.5, 1, xs - ws / 2 + 0.4, xs + ws / 2 - 0.4, 1.2, 1.2, 5, 0.9)
    win(m, "y", xs - ws / 2, -1, -3.0, 3.0, 1.2, 1.2, 3, 0.9)
    win(m, "y", xs - ws / 2, -1, -0.6, 0.6, 4.4, 0.8, 1, 0.7)
    # kiln
    xk, wk, hk = 6.5, 4.0, 4.4
    hut(m, xk, 0, wk, 11, hk, "brick", [("s", xk, 1.6)], "concd", 0.4, 0.4)
    m.reveal = "brick"
    m.part("shell").box(xk, 0, 0.15 + hk, wk + 0.3, 11.3, 0.3, "concl", bottom=True)
    gates(m, "x", y0, xk, 1.6, 2.2, "gate", lamp=False)
    smoke(m, xk + 0.6, 2.4, 4.8, 10.5, 0.18, "rust", note=0.5)
    vent(m, xk - 0.8, -2.0, 4.9, 0.3, 0.7)
    m.lamp("x", y0, -1, xs + 2.2, 2.6)
    m.part("inside")
    for i in range(3):   # birch planks in stacks
        m.box(xs - 4.0 + i * 3.0, 2.6, 0.15, 2.4, 1.2, 0.9 + 0.2 * i, "wood")
    wbench(m, xs + 2.0, -3.4, 0, 3.0, "plans", 1)
    m.box(xk, 1.0, 0.15, 3.0, 6.0, 1.8, "woodd")
    return works(m, (xs + 2.0, -2.6, 0), (xs - 3.0, 1.0, 180))


@one
def proof_house():
    """Low concrete house where each rifle fires into a long tunnel that ends in an earth mound."""
    m = Model("proof_house")
    base(m, 18, 12, "slabd")
    house(m, 0, 0, 15, 9)
    y0 = -4.5
    xh, wh, h = -4.5, 6.0, 3.2
    hut(m, xh, -1.0, wh, 7.0, h, "panell", [("s", xh + 1.4, 1.0)], "concd", 0.5, 0.3)
    m.reveal = "concl"
    m.part("shell").rooftop(xh, -1.0, 0.15 + h, wh + 0.1, 7.1, 1)
    door(m, "x", -4.5, -1, xh + 1.4, 1.0, 2.1, "gate", lamp=True)
    win(m, "x", -4.5, -1, xh - 2.6, xh + 0.2, 1.3, 1.1, 2, 0.9)
    win(m, "y", xh - wh / 2, -1, -3.0, 1.0, 1.3, 1.1, 2, 0.9)
    m.part("body")
    m.tube((xh + wh / 2, -0.4, 1.4), (5.5, -0.4, 1.4), 1.2, "concl", seg=14)   # the tunnel
    for k in range(3):
        m.tube((-1.0 + k * 2.6, -0.4, 1.4), (-0.7 + k * 2.6, -0.4, 1.4), 1.28, "concd", seg=14)
    m.hull([(x, y, z) for x, y, z in ((5.0, -4.2, 0.15), (7.5, -4.2, 0.15), (5.0, 3.6, 0.15), (7.5, 3.6, 0.15), (5.6, -2.6, 3.4), (7.0, -2.6, 3.4), (5.6, 1.8, 3.4), (7.0, 1.8, 3.4))], "earth", bev=0)
    m.tube((xh, 1.6, 3.4), (xh, 1.6, 6.0), 0.04, "steell", seg=5)
    m.box(xh, 1.8, 5.2, 0.04, 0.8, 0.5, "warn")
    return works(m, (xh, -1.0, 90))


# ============================================================== munitions ==
@one
def case_shop():
    """Two bays side by side, each with its own gable to the front, light panels and long strips of windows."""
    m = Model("case_shop")
    base(m, 24, 16, "slabd", (0, 0, 22, 14, "conc"))
    w, d, h = 21.0, 13.0, 5.0
    y0 = -d / 2
    gaps = [("s", -5.25, 3.0)]
    hut(m, 0, 0, w, d, h, "siding", gaps, "concd", 0.6, 0.25, corners="white")
    m.reveal = "concl"
    band(m, 0, 0, w, d, 0.15 + h - 0.9, 0.45, "red", "we")
    for s in (-1, 1):
        pitch(m, s * w / 4, 0, 0.15 + h, w / 2, d, 2.2, "roof", "siding", 0.3, along="y")
    m.part("shell").box(0, 0, 0.15 + h - 0.1, 0.5, d + 0.6, 0.35, "galv")   # gutter between the bays
    gates(m, "x", y0, -5.25, 3.0, 3.2, "gate", lamp=False)
    m.lamp("x", y0, -1, -5.25, 3.7)
    door(m, "x", y0, -1, 3.0, 1.0, 2.1, "gate")
    ribbon(m, "x", y0, -1, 4.2, w / 2 - 0.6, 1.8, 1.4, 3.0)
    ribbon(m, "x", d / 2, 1, -w / 2 + 0.6, w / 2 - 0.6, 1.8, 1.4, 3.3)
    for s in (-1, 1):
        ribbon(m, "y", s * w / 2, s, -5.8, 5.8, 1.8, 1.4, 3.0)
        m.part("shell").pane("x", y0, -1, s * w / 4, 0.15 + h + 0.3, 2.0, 1.0, 0.03, 3 * 16 + 1)
    text(m, "ГИЛЬЗЫ", "x", y0 - 0.06, -1, 6.6, 4.1, 0.28, "frame")
    for s in (-1, 1):
        vent(m, s * w / 4, 2.0, 0.15 + h + 1.4, 0.26, 0.8)
    m.part("inside")
    for i in range(3):   # deep drawing presses
        m.box(-6.0 + i * 5.0, 2.8, 0.15, 1.8, 1.4, 3.4, "machinew").box(-6.0 + i * 5.0, 2.8, 3.55, 2.0, 1.6, 0.4, "machinew")
    return works(m, (-6.0, 1.6, 180), (-1.0, 1.6, 180), (4.0, 1.6, 180))


@one
def powder_magazine():
    """Earth-covered store with a concrete front, a steel door, lightning masts at the corners."""
    m = Model("powder_magazine")
    base(m, 16, 12, "trod", (0, 0, 14, 10, "earth"))
    house(m, 0, 0, 13, 9)
    y0 = -4.5
    m.part("body")
    m.hull([(x, y, z) for x, y, z in ((-6.5, -2.8, 0.15), (6.5, -2.8, 0.15), (-6.5, 4.5, 0.15), (6.5, 4.5, 0.15),
                                      (-4.0, -1.6, 3.8), (4.0, -1.6, 3.8), (-4.0, 2.6, 3.8), (4.0, 2.6, 3.8))], "earth", bev=0)
    m.box(0, -3.2, 0.15, 7.0, 0.8, 3.6, "concl").box(0, -3.25, 3.75, 7.4, 0.9, 0.25, "concd", bottom=True)
    for s in (-1, 1):   # wing walls
        m.hull([(s * 3.5, -3.6, 0.15), (s * 3.5, -2.8, 0.15), (s * 6.0, -3.6, 0.15), (s * 6.0, -2.8, 0.15), (s * 3.5, -3.6, 3.6), (s * 3.5, -2.8, 3.6), (s * 6.0, -3.6, 0.9), (s * 6.0, -2.8, 0.9)], "concl", bev=0)
    gates(m, "x", -3.6, 0.0, 2.4, 2.6, "gate", lamp=False)
    m.lamp("x", -3.6, -1, 0.0, 3.0)
    m.wbox("x", -3.6, -1, 2.3, 0, 1.6, 0.6, 0.03, 0.42, "warn")
    for x, y in ((-6.0, -4.0), (6.0, 4.0)):
        m.tube((x, y, 0.15), (x, y, 8.0), 0.06, "steell", seg=6)
    vent(m, 0, 1.0, 3.8, 0.22, 0.7)
    return works(m, (1.6, -4.0, 0))


@one
def packing_shop():
    """Brick shop with a loading dock and a long canopy along the front, flat roof."""
    m = Model("packing_shop")
    base(m, 20, 14, "slabd", (0, 0, 18, 12, "conc"))
    house(m, 0, 0, 17, 11)
    y0 = -5.5
    yb, db, h = 0.8, 9.4, 4.4
    hut(m, 0, yb, 17, db, h, "brickl", [("s", -4.0, 2.4), ("s", 1.0, 2.4)], "concd", 0.6, 0.3)
    m.reveal = "brick"
    piers(m, 0, yb, 17, db, h, "brickl", 3.4, "nwe")
    parapet(m, 0, yb, 0.15 + h, 17, db, "brickl", 0.5)
    fy = yb - db / 2
    m.part("body").box(0, fy - 0.8, 0.15, 17, 1.6, 1.05, "concl")   # the dock
    for a in (-4.0, 1.0):
        gates(m, "x", fy, a, 2.4, 2.6, "gate", z=1.2, lamp=False)
    m.part("shell")
    m.box(0, fy - 0.85, 3.9, 17.4, 1.9, 0.18, "concl", bottom=True)
    for a in (-8.0, -1.5, 5.0, 8.0):
        m.part("body").tube((a, fy - 1.6, 1.2), (a, fy - 1.6, 3.9), 0.07, "steel", seg=6)
    stair(m, 6.5, fy - 1.0, 0.15, 1.2, 1.6, 0, 0.9)
    win(m, "x", fy, -1, 3.0, 8.0, 1.6, 1.2, 2, 1.2)
    win(m, "x", yb + db / 2, 1, -7.6, 7.6, 1.6, 1.2, 5, 1.2)
    for s in (-1, 1):
        win(m, "y", s * 8.5, s, yb - 3.0, yb + 3.0, 1.6, 1.2, 2, 1.2)
    text(m, "УПАКОВКА", "x", fy - 0.06, -1, 5.2, 3.0, 0.26, "frame")
    m.part("inside")
    crates(m, -5.0, yb + 2.0, n=3, high=2, c="olive", l=1.2, w=0.6, h=0.4)
    wbench(m, 2.0, yb + 1.0, 0, 3.2, "parts", 1)
    return works(m, (2.0, yb + 0.2, 0), (-5.0, yb + 0.8, 0))


# ================================================================ foundry ==
@one
def pattern_shop():
    """Two-floor joiners' house of yellow render on a brick foot, a hipped dormer and a tall brick chimney."""
    m = Model("pattern_shop")
    base(m, 20, 14, "slabd", (0, 0, 18, 12, "floorw"))
    w, d, h = 17.0, 10.0, 6.2
    y0 = -d / 2
    hut(m, 0, 0.5, w, d, h, "rendery", [("s", -5.0, 1.2)], "brick", 0.8, 0.3)
    m.reveal = "concl"
    m.part("shell")
    band(m, 0, 0.5, w, d, 3.2, 0.2, "renderw")
    pitch(m, 0, 0.5, 0.15 + h, w, d, 2.6, "roofl", "rendery", 0.45)
    fy = 0.5 - d / 2
    door(m, "x", fy, -1, -5.0, 1.2, 2.3, "woodd", lamp=True)
    m.wbox("x", fy, -1, -5.0, 0, 2.55, 2.0, 0.8, 0.12, "roofl")
    for k in (1.2, 4.0):
        win(m, "x", fy, -1, -3.6 if k < 3 else -8.0, 8.0, k, 1.4, 4 if k < 3 else 6, 1.0)
        win(m, "x", 0.5 + d / 2, 1, -8.0, 8.0, k, 1.4, 6, 1.0)
        for s in (-1, 1):
            win(m, "y", s * w / 2, s, 0.5 - 3.0, 0.5 + 3.0, k, 1.4, 2, 1.0)
    flue(m, 5.0, 2.0, 5.0, 10.6, 0.7)
    text(m, "МОДЕЛЬНЫЙ ЦЕХ", "x", fy - 0.06, -1, 2.2, 2.75, 0.22, "frame")
    m.part("inside")
    for i in range(3):
        wbench(m, -4.0 + i * 4.0, 2.6, 180, 2.6, "plans", 1)
    rack(m, 0.0, 4.5, 8.0, 3, 1.4, 0.8, 0, "wood woodd wood", 0.8)
    return works(m, (-4.0, 1.8, 180), (0.0, 1.8, 180), (4.0, 1.8, 180))


@one
def sand_plant():
    """Three silos, a tall bucket elevator in a panel shaft and the mixer house it feeds, a cyclone on the roof."""
    m = Model("sand_plant")
    base(m, 16, 14, "slabd", (0, 0, 14, 12, "conc"))
    house(m, 0, 0, 13, 11)
    y0 = -5.5
    xm, wm, dm, h = -2.5, 8.0, 7.0, 5.6
    ym = y0 + dm / 2
    hall(m, xm, ym, wm, dm, h, "siding", [("s", xm - 1.5, 2.6)], "yellow", units=0)
    gates(m, "x", y0, xm - 1.5, 2.6, 3.0, "gate", lamp=False)
    m.lamp("x", y0, -1, xm + 1.0, 3.4)
    ribbon(m, "x", y0, -1, xm + 0.4, xm + wm / 2 - 0.4, 2.0, 1.2, 3.0)
    ribbon(m, "y", xm - wm / 2, -1, ym - 3.0, ym + 3.0, 2.0, 1.2, 3.0)
    cyclone(m, xm + 1.6, ym + 1.0, 0.8, 3.4)
    # the elevator shaft beside the house
    xe = xm + wm / 2 + 1.3
    mass(m, xe, ym - 1.0, 2.6, 2.6, 0.15, 15.0, "siding")
    m.part("shell").box(xe, ym - 1.0, 15.0, 3.4, 3.4, 2.2, "siding").box(xe, ym - 1.0, 17.2, 3.6, 3.6, 0.2, "concl", bottom=True)
    m.pane("x", ym - 2.3, -1, xe, 15.5, 2.0, 1.0, 0.03, 3 * 16 + 1)
    m.ladder(xe + 1.4, ym - 1.0, 0.15, 15.0, 1, 0)
    for i, (x, y) in enumerate(((-4.0, 3.2), (-0.5, 3.2), (3.0, 3.2))):
        silo(m, x, y, 1.4, 7.0, "steell", 3.0)
        m.tube((x, y, 11.2), (xe, ym - 1.0, 16.0), 0.14, "galv", seg=6)
    return works(m, (xm - 1.0, ym + 1.0, 90), (xe, ym - 3.0, 0))


@one
def fettling_shop():
    """Panel hall with a high lantern and a dust plant on the roof: filters, cyclones and their ducts."""
    m = Model("fettling_shop")
    base(m, 24, 16, "slabd", (0, 0, 22, 14, "conc"))
    w, d, h = 21.0, 13.0, 6.8
    y0 = -d / 2
    hall(m, 0, 0, w, d, h, "siding", [("s", -4.0, 3.8)], "warn", units=0)
    lantern(m, -3.0, 0, 0.15 + h + 0.12, 11.0, 3.6, 1.4)
    gates(m, "x", y0, -4.0, 3.8, 4.0, "gate", lamp=False)
    m.lamp("x", y0, -1, -4.0, 4.5)
    for yy, o in ((y0, -1), (d / 2, 1)):
        ribbon(m, "x", yy, o, 0.4 if o < 0 else -w / 2 + 0.6, w / 2 - 0.6, 2.2, 1.4, 3.4)
        ribbon(m, "x", yy, o, -w / 2 + 0.6, w / 2 - 0.6, 4.8, 1.0, 3.4)
    ribbon(m, "y", w / 2, 1, -5.6, 5.6, 2.2, 1.4, 3.7)
    for k in range(2):
        cyclone(m, 6.0 + k * 2.4, -3.0, 0.8, 3.0)
    m.box(7.2, 2.0, 0.27 + h, 4.0, 3.2, 2.8, "siding").box(7.2, 2.0, 3.07 + h, 4.3, 3.5, 0.15, "galv", bottom=True)
    m.tube((7.2, -3.0, 4.0 + h), (7.2, 0.4, 2.4 + h), 0.3, "galv", seg=10)
    smoke(m, 8.6, 3.0, 3.1 + h, 6.4 + h, 0.3, "galv", note=0.4)
    text(m, "ОБРУБНОЙ ЦЕХ", "x", y0 - 0.06, -1, 5.2, 4.6, 0.3, "frame")
    m.part("inside")
    for i in range(3):
        grinder(m, -6.0 + i * 3.2, 3.6)
    m.box(4.0, 2.4, 0.15, 3.0, 3.0, 1.6, "rollerd")   # shot blast drum
    crates(m, 6.0, -3.8, n=2, high=1, c="rust", l=1.4, w=1.0, h=0.6)
    return works(m, (-6.0, 2.8, 180), (-2.8, 2.8, 180), (4.0, 0.6, 0))


# ================================================================ chemicals ==
@one
def acid_plant():
    """Two tall absorption towers on platforms, a small control house, pipes on a trestle."""
    m = Model("acid_plant")
    base(m, 16, 16, "slabd", (0, 0, 14, 14, "conc"))
    house(m, 0, 0, 13, 13)
    y0 = -6.5
    xh, yh = -3.5, -4.0
    hall(m, xh, yh, 6.0, 5.0, 3.2, "white", [("s", xh + 1.6, 1.0)], "blue", units=1)
    door(m, "x", yh - 2.5, -1, xh + 1.6, 1.0, 2.1, "gate", lamp=True)
    win(m, "x", yh - 2.5, -1, xh - 2.4, xh + 0.4, 1.3, 1.1, 2, 1.1)
    win(m, "y", xh - 3.0, -1, yh - 1.2, yh + 1.2, 1.3, 1.1, 1, 1.4)
    m.part("body")
    for x, y in ((1.5, 2.0), (4.8, -1.8)):
        m.cyl(x, y, 0.15, 1.6, 0.4, "concl", seg=20)
        for k in range(4):
            m.cyl(x, y, 0.55 + k * 3.3, 1.25, 3.3, "steell" if k % 2 == 0 else "frame", seg=20)
        m.cyl(x, y, 13.75, 1.25, 0.8, "steell", r2=0.3, seg=20).tube((x, y, 14.4), (x, y, 15.6), 0.18, "galv", seg=8)
        for zz in (5.0, 10.0):
            m.cyl(x, y, zz, 1.9, 0.1, "diamond", seg=20)
            m.rail([(x + math.cos(t) * 1.85, y + math.sin(t) * 1.85, zz + 0.1) for t in (i * 2 * math.pi / 12 for i in range(13))], 1.0, "yellow", posts=True)
        m.ladder(x - 1.35, y, 0.55, 13.6, -1, 0)
    trestle(m, [(xh + 3.0, yh + 1.0), (1.5, -1.0), (4.8, 3.5)], 4.0, ((-0.3, 0.2, "galv"), (0.3, 0.16, "yellow")), 4.0, False)
    tank(m, -4.2, 3.2, 1.8, 3.6, "frame")
    return works(m, (xh, yh + 0.6, 90), (3.0, 0.0, 0))


@one
def tank_farm():
    """Four white tanks with their ladders inside a low bund wall, a pump house at the gate."""
    m = Model("tank_farm")
    base(m, 22, 16, "slabd", (0, 0, 20, 14, "concd"))
    house(m, 0, 0, 19, 13)
    m.part("body")
    for s in (-1, 1):   # bund wall
        m.box(0, s * 6.3, 0.15, 19.0, 0.3, 1.0, "concl").box(s * 9.35, 0, 0.15, 0.3, 12.3, 1.0, "concl")
    for i, (x, y) in enumerate(((-5.8, 2.4), (-0.8, 2.4), (4.2, 2.4), (-5.8, -2.8))):
        tank(m, x, y, 2.0, 4.6 + (i % 2) * 0.8, "frame")
    xh, yh = 4.6, -3.4
    hall(m, xh, yh, 5.6, 4.2, 3.0, "white", [("s", xh - 1.4, 1.0)], "yellow", units=0)
    door(m, "x", yh - 2.1, -1, xh - 1.4, 1.0, 2.1, "gate", lamp=True)
    win(m, "x", yh - 2.1, -1, xh + 0.2, xh + 2.4, 1.3, 1.0, 1, 1.4)
    trestle(m, [(-5.8, -0.2), (4.2, -0.2), (4.6, -1.2)], 2.6, ((-0.2, 0.14, "yellow"), (0.2, 0.14, "galv")), 4.0, False)
    stair(m, 8.2, -5.0, 0.15, 1.15, 1.0, 90, 0.8)
    return works(m, (xh, yh + 0.4, 90))


@one
def nitration_house():
    """Small concrete house behind thick blast walls higher than itself, a light roof that would blow off first."""
    m = Model("nitration_house")
    base(m, 14, 12, "slabd", (0, 0, 12, 10, "conc"))
    house(m, 0, 0, 11, 9)
    xh, yh, w, d, h = 0.0, 0.3, 6.0, 5.0, 3.4
    hut(m, xh, yh, w, d, h, "white", [("s", xh - 1.5, 1.0)], "concd", 0.5, 0.25)
    m.reveal = "concl"
    mono(m, xh, yh, 0.15 + h, w, d, 0.4, "roofl", "white", 0.25, hi="n")
    door(m, "x", yh - d / 2, -1, xh - 1.5, 1.0, 2.1, "gate", lamp=True)
    win(m, "x", yh - d / 2, -1, xh, xh + 2.6, 1.4, 1.1, 1, 1.4)
    m.part("body")
    for s in (-1, 1):   # blast walls on three sides, leaning back
        m.hull([(s * 5.4, -3.0, 0.15), (s * 4.4, -3.0, 0.15), (s * 5.4, 4.4, 0.15), (s * 4.4, 4.4, 0.15),
                (s * 4.9, -3.0, 4.6), (s * 4.5, -3.0, 4.6), (s * 4.9, 4.4, 4.6), (s * 4.5, 4.4, 4.6)], "concl", bev=0)
    m.hull([(-4.4, 3.4, 0.15), (4.4, 3.4, 0.15), (-4.4, 4.4, 0.15), (4.4, 4.4, 0.15), (-4.4, 3.8, 4.6), (4.4, 3.8, 4.6), (-4.4, 4.4, 4.6), (4.4, 4.4, 4.6)], "concl", bev=0)
    smoke(m, xh + 1.8, yh + 1.2, 3.8, 7.6, 0.2, "galv", note=0.3)
    m.box(-3.0, -3.8, 0.15, 1.0, 0.3, 1.8, "warn")
    return works(m, (xh, yh, 0))


# ============================================================ engine works ==
@one
def crank_shop():
    """Precast panel hall under three shallow barrel vaults, long bands of windows, a plant room on the roof."""
    m = Model("crank_shop")
    base(m, 24, 16, "slabd", (0, 0, 22, 14, "conc"))
    w, d, h = 21.0, 13.0, 5.6
    y0 = -d / 2
    gaps = [("s", 5.6, 3.4)]
    hut(m, 0, 0, w, d, h, "panell", gaps, "concd", 0.6, 0.25)
    m.reveal = "concl"
    band(m, 0, 0, w, d, 0.15 + h - 0.3, 0.3, "concl")
    shells(m, -w / 2, w / 2, y0, d / 2, 0.15 + h, 3, 1.6, "roofl", True, "concl", False)
    gates(m, "x", y0, 5.6, 3.4, 3.4, "gate", lamp=False)
    m.lamp("x", y0, -1, 5.6, 3.9)
    door(m, "x", y0, -1, -8.4, 1.0, 2.1, "gate", lamp=True)
    ribbon(m, "x", y0, -1, -7.4, 3.4, 2.0, 1.6, 3.6)
    ribbon(m, "x", d / 2, 1, -w / 2 + 0.6, w / 2 - 0.6, 2.0, 1.6, 3.3)
    for s in (-1, 1):
        ribbon(m, "y", s * w / 2, s, -5.8, 5.8, 2.0, 1.6, 2.9)
    text(m, "КОЛЕНВАЛЫ", "x", y0 - 0.06, -1, -2.0, 4.6, 0.3, "frame")
    m.part("inside")
    for i in range(4):
        lathe(m, -7.0 + i * 4.4, 2.6, 0, 3.6, 0.1)
    drill(m, -6.0, -3.6)
    return works(m, (-7.0, 1.6, 0), (-2.6, 1.6, 0), (1.8, 1.6, 0), (6.2, 1.6, 0))


@one
def test_cells():
    """A row of three concrete cells, each with its own exhaust stack and silencer, a glazed control room in front."""
    m = Model("test_cells")
    base(m, 20, 14, "slabd", (0, 0, 18, 12, "conc"))
    house(m, 0, 0, 17, 11)
    y0 = -5.5
    yc, dc, hc = 1.2, 8.6, 4.6
    m.part("body").box(0, yc, 0.15, 17, dc, CUT - 0.15, "concl", step=4)
    m.part("shell").box(0, yc, CUT, 17, dc, hc + 0.15 - CUT, "concl", step=4).box(0, yc, 0.15 + hc, 17.4, dc + 0.4, 0.3, "concd", bottom=True)
    house(m, 0, yc, 17, dc)
    for i in range(3):
        cx = -5.6 + i * 5.6
        m.part("body")
        gates(m, "x", yc - dc / 2, cx, 2.0, 2.4, "gate", lamp=False)
        m.wbox("y", 8.5, 1, yc, 0, 1.6, 3.0, 0.06, 2.0, "grille") if i == 2 else None
        m.part("shell")
        m.cyl(cx + 1.2, yc + 2.0, 0.45 + hc, 0.55, 2.4, "galv", seg=14).cyl(cx + 1.2, yc + 2.0, 2.85 + hc, 0.28, 4.2, "galv", seg=10)
        m.cyl(cx + 1.2, yc + 2.0, 7.05 + hc, 0.36, 0.22, "galv", r2=0.3, seg=10).note("smoke", cx + 1.2, yc + 2.0, 7.4 + hc, r=0.45)
        m.box(cx - 1.4, yc - 1.0, 0.45 + hc, 1.6, 1.6, 1.0, "grille")
    # the control room: a glazed strip in front of the cells
    hall(m, -2.8, yc - dc / 2 - 1.0, 9.0, 2.0, 3.0, "white", [], "blue", units=0)
    door(m, "x", y0, -1, -6.4, 0.9, 2.1, "gate", lamp=True)
    ribbon(m, "x", y0, -1, -5.6, 1.4, 1.2, 1.3, 2.4)
    text(m, "ИСПЫТАТЕЛЬНАЯ СТАНЦИЯ", "x", yc - dc / 2 - 0.06, -1, 5.0, 3.4, 0.22, "frame")
    m.part("inside")
    for i in range(3):
        m.box(-5.6 + i * 5.6, yc + 1.0, 0.15, 1.2, 2.4, 0.6, "steel").box(-5.6 + i * 5.6, yc + 1.0, 0.75, 1.0, 1.6, 0.9, "olive")
    return works(m, (-4.0, y0 + 1.0, 180), (-1.0, y0 + 1.0, 180))


@one
def heat_treat():
    """Brick furnace hall with a tall red and white chimney and a quench tank under a pitched roof."""
    m = Model("heat_treat")
    base(m, 16, 14, "slabd", (0, 0, 14, 12, "conc"))
    house(m, 0, 0, 13, 11)
    y0 = -5.5
    xh, wh, h = -1.2, 10.6, 6.6
    hut(m, xh, 0, wh, 11, h, "brickd", [("s", xh, 3.4)], "concd", 0.6, 0.3)
    m.reveal = "brick"
    piers(m, xh, 0, wh, 11, h, "brickd", 3.5, "snw", [("s", xh, 3.4)])
    eaves(m, xh, 0, wh, 11, 0.15 + h - 0.42, "brickd", "sn")
    pitch(m, xh, 0, 0.15 + h, wh, 11, 1.4, "roof", "brickd", 0.3)
    lantern(m, xh, 0, 0.15 + h + 1.05, 7.0, 2.0, 0.9, roof="roof")
    gates(m, "x", y0, xh, 3.4, 3.8, "gate", lamp=False)
    arches(m, "x", 5.5, 1, xh - wh / 2 + 0.6, xh + wh / 2 - 0.6, 1.6, 2.8, 3, 1.3, "brickd", "brick", "concl")
    arches(m, "y", xh - wh / 2, -1, -4.0, 4.0, 1.6, 2.8, 3, 1.3, "brickd", "brick", "concl")
    chimney(m, 5.4, 2.6, 0.75, 20.0, True, "concl")
    m.part("body").tube((xh + wh / 2, 2.6, 2.4), (4.8, 2.6, 2.4), 0.38, "rust", seg=10)
    text(m, "ТЕРМИЧКА", "x", y0 - 0.06, -1, xh, 4.6, 0.3, "frame")
    m.part("inside")
    furnace(m, xh - 2.4, 2.4, 0.8)
    m.box(xh + 2.6, 2.2, 0.15, 2.0, 3.0, 1.1, "framed").box(xh + 2.6, 2.2, 1.24, 1.8, 2.8, 0.02, "black")
    return works(m, (xh, 1.0, 0), (xh + 2.6, 0.2, 0))
