"""Houses for people and offices, after the user's references of the Soviet Far East (user, 2026-12-17): dark log
barracks and a carved log house, a five-storey block of pebble-dash panels, a grey Stalinist office with columns.
Calm colours, no lettering, one house per model."""

import math

from kit import Model
from kit_core import C
from stroy import canopy, crown, entrance, hipped, steps
from works_modules import band, hall
from works_small import base, door, flue, holes, house, hut, logs, mass, one, parapet, pitch, side, vent, win

C.update({
    "pebble": ("958a7a", "panel"), "pebbled": ("817767", "panel"), "stone": ("9c9284", "render"), "stoned": ("857766", "render"),
    "chimg": ("a49d90", "render"), "shutter": ("616752", "wood"),
})


def shutters(m, axis, fixed, out, a0, a1, z, h, n, w):
    """A pair of plank shutters beside each window of a row made by win()."""
    st = (a1 - a0) / n
    for i in range(n):
        a = a0 + st * (i + 0.5)
        for s in (-1, 1):
            m.wbox(axis, fixed, out, a + s * (w / 2 + 0.36), 0.02, z - 0.05, w / 2, 0.05, h + 0.1, "shutter")
    return m


# ================================================================== log houses ==
@one
def dormitory():
    """Two floors of dark logs under a hipped iron roof, the cross walls showing as log posts, pale brick chimneys."""
    m = Model("dormitory")
    w, d, h, r = 22.4, 10.2, 5.7, 0.15
    base(m, 24, 12, "trod", (0, 0, w, d, "floorw"))
    y0, y1 = -d / 2, d / 2
    m.reveal = "plankw"
    gaps = [("s", -0.6, 1.3, 0, 2.6)]
    rows = []
    for z in (1.0, 3.95):   # windows of both floors, tall and narrow, in twos between the cross walls
        for a0, a1, n in ((-10.8, -6.0, 2), (-5.2, -1.6, 2), (0.6, 5.2, 2), (6.0, 10.8, 2)):
            rows.append(("x", y0, -1, a0, a1, z, 1.55, n, 0.85))
        for a0, a1, n in ((-10.8, -6.0, 2), (-5.2, 5.2, 4), (6.0, 10.8, 2)):
            rows.append(("x", y1, 1, a0, a1, z, 1.55, n, 0.85))
        rows += [("y", -w / 2, -1, -3.4, 3.4, z, 1.55, 3, 0.85), ("y", w / 2, 1, -3.4, 3.4, z, 1.55, 3, 0.85)]
    for axis, fixed, out, a0, a1, z, hh, n, ww in rows:
        s_ = {(-1, "x"): "s", (1, "x"): "n", (-1, "y"): "w", (1, "y"): "e"}[(out, axis)]
        gaps += holes(s_, a0, a1, n, ww, z, hh)
    gaps += holes("s", -0.6, -0.6 + 0.01, 1, 1.0, 3.95, 1.55)
    logs(m, 0, 0, w, d, h, "log", r, gaps, 0.55, 0.32)
    for axis, fixed, out, a0, a1, z, hh, n, ww in rows:
        win(m, axis, fixed, out, a0, a1, z, hh, n, ww)
    win(m, "x", y0, -1, -1.1, -0.1, 3.95, 1.55, 1, 0.85)
    m.part("shell")
    for a in (-5.6, 5.6):   # ends of the cross walls
        for yy, o in ((y0, -1), (y1, 1)):
            m.wbox("x", yy, o, a, 0, 0.55, 0.5, 0.3, h - 0.3, "log")
    hipped(m, 0, 0, 0.15 + h + 0.25, w, d, 2.6, "roofr", 0.5)
    for a in (-8.0, -2.8, 2.8, 8.0):
        flue(m, a, 1.2, 7.2, 9.4, 0.8, "chimg", note=0.5 if a < 0 else 0)
    m.box(-5.6, -2.0, 7.0, 1.4, 1.0, 0.9, "plankd").box(-5.6, -2.0, 7.9, 1.7, 1.3, 0.1, "roofr", bottom=True)   # dormer vent
    # porch
    m.part("body").box(-0.6, y0 - 0.9, 0.15, 2.6, 1.8, 0.4, "plankd")
    door(m, "x", y0, -1, -0.6, 1.1, 2.1, "plankd", z=0.55, step=False, lamp=True)
    m.box(-0.6, y0 - 0.95, 2.75, 2.8, 2.0, 0.12, "roofr", bottom=True)
    for s in (-1, 1):
        m.cyl(-0.6 + s * 1.2, y0 - 1.75, 0.55, 0.07, 2.2, "plankd", seg=6)
    return m


@one
def drawing_office():
    """Old two-floor log house of a merchant: a steep gable to the front with an arched window in it, carved boards
    round every window and plank shutters."""
    m = Model("drawing_office")
    w, d, h, r = 12.6, 8.4, 5.4, 0.16
    base(m, 14, 10, "trod", (0, 0, w, d, "floorw"))
    y0, y1 = -d / 2, d / 2
    m.reveal = "plankw"
    rows = [("x", y0, -1, -5.6, -1.4, 1.0, 1.35, 2, 0.9), ("x", y0, -1, 1.4, 5.6, 1.0, 1.35, 2, 0.9), ("x", y0, -1, -5.6, 5.6, 3.6, 1.35, 4, 0.9),
            ("x", y1, 1, -5.6, 5.6, 3.6, 1.35, 4, 0.9), ("x", y1, 1, -5.6, 2.4, 1.0, 1.35, 3, 0.9),
            ("y", -w / 2, -1, -2.8, 2.8, 1.0, 1.35, 2, 0.9), ("y", -w / 2, -1, -2.8, 2.8, 3.6, 1.35, 2, 0.9),
            ("y", w / 2, 1, -2.8, 2.8, 3.6, 1.35, 2, 0.9)]
    gaps = [("s", 0.0, 1.2, 0, 2.6)]
    for axis, fixed, out, a0, a1, z, hh, n, ww in rows:
        s_ = {(-1, "x"): "s", (1, "x"): "n", (-1, "y"): "w", (1, "y"): "e"}[(out, axis)]
        gaps += holes(s_, a0, a1, n, ww, z, hh)
    logs(m, 0, 0, w, d, h, "log", r, gaps, 0.6, 0.36)
    for axis, fixed, out, a0, a1, z, hh, n, ww in rows:
        win(m, axis, fixed, out, a0, a1, z, hh, n, ww)
        shutters(m, axis, fixed, out, a0, a1, z, hh, n, ww)
    m.part("shell")
    m.box(0, 0, 0.15 + h + 0.1, w + 0.9, d + 0.9, 0.18, "plankd", bottom=True)   # eaves board
    pitch(m, 0, 0, 0.15 + h + 0.1, w, d, 4.6, "roofl", "log", 0.55, along="y")
    for s in (-1, 1):   # the gable is boarded, with an arched window in the middle
        yy = s * (d / 2 + 0.02)
        m.pane("x", yy, s, 0, 6.6, 1.3, 1.7, 0.04, 2 * 16 + 3)
        n_ = 8
        for k in range(n_):
            t0, t1 = math.pi * k / n_, math.pi * (k + 1) / n_
            m.tube((math.cos(t0) * 0.85, yy + s * 0.06, 8.3 + math.sin(t0) * 0.85), (math.cos(t1) * 0.85, yy + s * 0.06, 8.3 + math.sin(t1) * 0.85), 0.09, "plankw", seg=5)
        m.wbox("x", yy, s, 0, 0.04, 6.45, 2.2, 0.12, 0.12, "plankw")
    for s in (-1, 1):   # carved bargeboards along the gables
        for yy in (y0 - 0.55, y1 + 0.55):
            m.tube((s * (w / 2 + 0.55), yy, 0.15 + h + 0.05), (0, yy, 0.15 + h + 4.75), 0.08, "plankw", seg=5)
    flue(m, -2.4, 1.0, 8.4, 11.0, 0.7, "chimg", note=0.4)
    m.part("body")
    door(m, "x", y0, -1, 0.0, 1.1, 2.1, "plankd", z=0.6, step=False, lamp=True)
    m.box(0.0, y0 - 0.8, 0.15, 2.4, 1.6, 0.45, "plankd")
    return m


# =================================================================== panel blocks ==
@one
def housing():
    """Five floors of pebble-dash panels with white joints, a column of glazed balconies, a gas pipe along the front."""
    m = Model("housing")
    w, d, n, fh = 17.0, 10.6, 5, 2.8
    base(m, 18, 12, "slabd")
    house(m, 0, 0, w, d + 1.2)   # with the slab over the door and the balconies
    y0, y1 = -d / 2, d / 2
    z0 = 1.0
    h = z0 + n * fh
    m.box(0, 0, 0.1, w, d, h, "pebble", step=4).box(0, 0, 0.1, w + 0.12, d + 0.12, 0.9, "pebbled", step=5)
    m.box(0, 0, 0.1, w + 0.16, d + 0.16, 0.35, "dark", step=5)
    for k in range(n + 1):   # white joints between the panels
        m.box(0, 0, z0 + k * fh - 0.04, w + 0.03, d + 0.03, 0.07, "frame", bottom=True, step=9)
    cols = [-6.4, -3.2, 0.0, 3.2, 6.4]
    for i in range(6):
        a = -w / 2 + w * i / 5
        for yy, o in ((y0, -1), (y1, 1)):
            m.wbox("x", yy, o, a, -0.02, z0, 0.07, 0.03, h - z0, "frame")
    for s in (-1, 1):
        for b in (-d / 2, -1.8, 1.8, d / 2):
            m.wbox("y", s * w / 2, s, b, -0.02, z0, 0.07, 0.03, h - z0, "frame")
    for k in range(n):
        z = z0 + k * fh + 0.8
        for i, a in enumerate(cols):
            for yy, o in ((y0, -1), (y1, 1)):
                if o < 0 and i == 2:   # the stair: small windows between the floors
                    m.pane("x", yy, o, a, z + 0.9, 1.0, 1.0, 0.04, 2 * 16 + 1) if k else None
                elif o > 0 and i in (1, 3):   # balconies, glazed in by the people who live there
                    m.wbox("x", yy, o, a, 0, z - 0.75, 2.6, 0.62, 0.12, "concl")
                    m.wbox("x", yy, o, a, 0.56, z - 0.63, 2.6, 0.06, 1.0, ("pebbled", "plankw", "concl", "plankb")[(k + i) % 4])
                    if (k + i) % 3:
                        m.pane("x", yy + o * 0.45, o, a, z + 0.4, 2.5, 1.4, 0.0, 4 * 16 + 1)
                    m.pane("x", yy, o, a + 0.4, z - 0.6, 0.8, 2.1, 0.04, 1 * 16 + 3)
                    m.pane("x", yy, o, a - 0.55, z, 0.9, 1.4, 0.04, 2 * 16 + 1)
                else:
                    ww = 1.5 if i % 2 == 0 else 0.9
                    m.pane("x", yy, o, a, z, ww, 1.4, 0.04, (2 if ww > 1 else 1) * 16 + 2)
        for s in (-1, 1):
            m.pane("y", s * w / 2, s, 0.0, z, 0.9, 1.4, 0.04, 1 * 16 + 2)
    # the roof: low parapet, shafts of the stairs and the vents
    m.box(0, 0, h, w + 0.2, d + 0.2, 0.25, "concl", bottom=True)
    m.box(0, 0, h + 0.25, w - 0.2, d - 0.2, 0.05, "felt")
    for a in (-5.0, 0.0, 5.0):
        m.box(a, 1.5, h + 0.25, 0.8, 0.5, 0.7, "pebble").box(a, 1.5, h + 0.95, 1.0, 0.7, 0.08, "concl", bottom=True)
    m.box(0.0, y0 + 2.0, h + 0.25, 2.6, 2.4, 1.8, "pebble").box(0.0, y0 + 2.0, h + 2.05, 2.9, 2.7, 0.12, "concl", bottom=True)
    # entrance with its slab, the gas pipe along the front
    entrance(m, "x", y0, -1, 0.0, 1.4, 2.1, 0.45, "plankd")
    canopy(m, "x", y0, -1, 0.0, 2.6, 1.2, 2.85, posts=False)
    steps(m, "x", y0, -1, 0.0, 2.0, 2)
    m.tube((-w / 2 - 0.15, y0 - 0.2, 2.6), (w / 2 + 0.15, y0 - 0.2, 2.6), 0.06, "yellow", seg=8)
    for a in (-6.0, 6.0):
        m.tube((a, y0 - 0.2, 2.6), (a, y0 - 0.2, 0.3), 0.05, "yellow", seg=8)
    m.tube((w / 2 + 0.15, y0 - 0.2, 2.6), (w / 2 + 0.15, y0 - 0.2, 0.3), 0.05, "yellow", seg=8)
    return m


# ================================================================ stone offices ==
@one
def design_bureau():
    """Grey Stalinist office of four floors: a rusticated ground floor, half columns over three floors, heavy cornice,
    the end bays standing forward with their own attics."""
    m = Model("design_bureau")
    w, d = 18.0, 10.0
    base(m, 19, 11, "slabd")
    house(m, 0, 0, w, d)
    y0 = -d / 2
    fh, n = 3.3, 4
    h = 0.6 + fh * n
    m.box(0, 0.3, 0.15, w - 0.4, d - 0.6, h, "stone", step=4)
    for s in (-1, 1):   # end bays forward
        m.box(s * (w / 2 - 2.6), 0, 0.15, 5.2, d, h + 1.2, "stone", step=4)
        m.box(s * (w / 2 - 2.6), 0, h + 1.35, 5.4, d + 0.2, 0.3, "stoned", bottom=True)
    m.box(0, 0, 0.15, w + 0.1, d + 0.1, 0.6 + fh - 0.1, "stoned", step=4)   # rusticated ground floor
    for k in range(6):
        m.box(0, 0, 0.6 + k * 0.55, w + 0.14, d + 0.14, 0.05, "stone", bottom=True, step=9)
    m.box(0, 0, 0.6 + fh - 0.1, w + 0.25, d + 0.25, 0.25, "stone", bottom=True)
    crown(m, 0, 0.3, w - 10.4, d - 0.6, 0.15 + h, "stone", False)
    for s in (-1, 1):
        crown(m, s * (w / 2 - 2.6), 0, 5.2, d, 0.15 + h + 1.2, "stone", False)
    yc = y0 + 0.6
    for i in range(5):   # half columns between the windows of the middle
        a = -3.2 + i * 1.6
        m.cyl(a, yc - 0.05, 0.6 + fh + 0.15, 0.3, fh * 3 - 0.3, "stone", seg=12)
        m.box(a, yc - 0.05, 0.6 + fh * 4 - 0.25, 0.75, 0.75, 0.3, "stone")
    for k in range(n):
        z = 0.6 + k * fh + 0.95
        for i in range(4):
            win(m, "x", yc, -1, -3.2 + i * 1.6 + 0.1, -3.2 + (i + 1) * 1.6 - 0.1, z, 1.6, 1, 0.9) if k else None
        for s in (-1, 1):
            win(m, "x", y0, -1, s * (w / 2 - 2.6) - 1.9, s * (w / 2 - 2.6) + 1.9, z, 1.6, 2, 1.0)
            win(m, "x", d / 2, 1, s * (w / 2 - 2.6) - 1.9, s * (w / 2 - 2.6) + 1.9, z, 1.6, 2, 1.0)
            win(m, "y", s * w / 2, s, -3.0, 3.0, z, 1.6, 3, 1.0)
        win(m, "x", d / 2, 1, -3.4, 3.4, z, 1.6, 4, 1.0)
    for s in (-1, 1):   # balcony on stone brackets over each entrance
        m.wbox("x", y0, -1, s * (w / 2 - 2.6), 0, 0.6 + fh * 2, 2.4, 0.9, 0.18, "stone")
        m.wbox("x", y0, -1, s * (w / 2 - 2.6), 0.8, 0.78 + fh * 2, 2.4, 0.1, 0.9, "stone")
    entrance(m, "x", y0 + 0.6, -1, 0.0, 2.0, 2.5, 0.75, "plankd")
    steps(m, "x", y0 + 0.6, -1, 0.0, 4.0, 4)
    m.wbox("x", y0 + 0.6, -1, 0.0, 0, 3.6, 3.6, 0.6, 0.3, "stoned")
    m.box(-4.0, 1.5, h + 0.4, 1.4, 1.4, 1.2, "stone")
    return m


@one
def canteen():
    """Works canteen of pale brick: the dining room in front, the kitchen behind it taller, its shafts and stack."""
    m = Model("canteen")
    w, d = 15.2, 8.7
    base(m, 16, 10, "slabd")
    house(m, 0, 0, w, d)
    y0 = -d / 2
    dd, hd = 5.0, 3.8
    yd = y0 + dd / 2
    hut(m, 0, yd, w, dd, hd, "brickw", [("s", -3.0, 1.8)], "brick", 0.6, 0.3)
    m.reveal = "concl"
    band(m, 0, yd, w, dd, 0.15 + hd - 0.55, 0.3, "brick", "swe")
    parapet(m, 0, yd, 0.15 + hd, w, dd, "brickw", 0.45)
    yk, hk = y0 + dd + (d - dd) / 2, 5.2
    hut(m, 0, yk, w, d - dd, hk, "brickw", [], "brick", 0.6, 0.3)
    m.reveal = "concl"
    parapet(m, 0, yk, 0.15 + hk, w, d - dd, "brickw", 0.45)
    entrance(m, "x", y0, -1, -3.0, 1.8, 2.2, 0.3, "plankd")
    canopy(m, "x", y0, -1, -3.0, 3.2, 1.6, 3.0)
    steps(m, "x", y0, -1, -3.0, 2.6, 1)
    win(m, "x", y0, -1, -7.0, -4.6, 1.2, 1.6, 1, 1.5)
    win(m, "x", y0, -1, -1.2, 7.0, 1.2, 1.6, 4, 1.5)
    for s in (-1, 1):
        win(m, "y", s * w / 2, s, yd - 1.6, yd + 1.6, 1.2, 1.6, 2, 1.3)
        win(m, "y", s * w / 2, s, yk - 0.6, yk + 0.6, 1.4, 1.2, 1, 1.0)
    win(m, "x", d / 2, 1, -6.5, 3.0, 1.4, 1.2, 4, 1.0)
    door(m, "x", d / 2, 1, 5.0, 1.3, 2.1, "gate")
    m.part("shell")
    for a in (-4.5, -1.5):
        vent(m, a, yk, 0.75 + hk, 0.3, 1.1)
    m.box(3.0, yk, 0.75 + hk, 1.2, 1.2, 1.6, "brickw").box(3.0, yk, 2.35 + hk, 1.5, 1.5, 0.12, "concl", bottom=True)
    m.cyl(5.6, yk + 0.6, 0.75 + hk, 0.25, 3.4, "galv", seg=10).note("smoke", 5.6, yk + 0.6, 4.3 + hk, r=0.6, steam=1)
    return m
