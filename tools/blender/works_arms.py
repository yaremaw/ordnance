"""Chemistry, small arms, munitions, artillery and engines. See works.py."""
import math

from buildings import tank_v, text
from interior import (bench, cabin, cell, crane, duct, flow, frame, hoist, infeed, lathe, magazine, outfeed, process, rollers, slots,
                      stand, walkway, walls)
from kit import Model
from plant_kit import (air_tanks, annex_gate, bar_store, cables, fan, filter_house, fire_post, gatehouse, jib, kiosk, lane, loading,
                       scrap_bins, ventilation, wall_pipes, wet_cooler)
from stroy import (arches, block, brickstack, canopy, chimney, crown, deflector, entrance, gates, hipped, lantern, lean_to, pad,
                   pilasters, ribbon, row, shells, slate, steps, wins)
from works import REG, model, shop


def flat(m, x, y, z, sx, sy, c="felt"):
    """Flat roof with a parapet and nothing on it."""
    for s in (-1, 1):
        yy, xx = y + s * (sy / 2 - 0.12), x + s * (sx / 2 - 0.12)
        m.box(x, yy, z, sx + 0.1, 0.3, 0.7, "concl", step=6).box(x, yy, z + 0.7, sx + 0.24, 0.44, 0.07, "galv", bottom=True, step=8)
        m.box(xx, y, z, 0.3, sy - 0.5, 0.7, "concl", step=6).box(xx, y, z + 0.7, 0.44, sy - 0.64, 0.07, "galv", bottom=True, step=8)
    return m.box(x, y, z, sx - 0.4, sy - 0.4, 0.14, c, step=3)


def ring_rail(m, x, y, r, z, n=10):
    return m.rail([(x + math.cos(t) * r, y + math.sin(t) * r, z) for t in (2 * math.pi * i / n for i in range(n + 1))], 1.0, "yellow", posts=True)


@model
def chem_plant():
    m = Model("chem_plant")
    m.slab(59, 45, "slabd")
    # distillation columns
    for x, y, h, r in ((-20, 13, 30, 1.9), (-13.6, 15, 36, 1.55), (-8.6, 13, 24, 1.2)):
        m.cyl(x, y, 0.1, r * 1.35, 1.6, "conc", seg=8).cyl(x, y, 1.7, r, h - 1.7, "steell", seg=24).ball(x, y, h, r, "steell", 24, 10, 0.6, half=True, layer="metal")
        n = int(h / 3.2)
        for k in range(1, n + 1):
            m.cyl(x, y, 1.7 + (h - 1.7) * k / (n + 1), r * 1.03, 0.09, "galv", seg=24)
        for k in (0.22, 0.42, 0.62, 0.82, 0.97):
            m.cyl(x, y, h * k, r + 1.0, 0.07, "diamond", seg=20)
            ring_rail(m, x, y, r + 0.93, h * k)
        m.ladder(x, y - r - 0.14, 0.3, h * 0.97)
        m.pipe([(x + r + 0.3, y + 0.4, 0.6), (x + r + 0.3, y + 0.4, h + 1.6), (x, y, h + 1.6), (x, y, h + 0.5)], 0.2, "galv", 10, flange=3.2)
        m.pipe([(x - r - 0.25, y + 0.2, 1.2), (x - r - 0.25, y + 0.2, h * 0.6), (x - r * 0.8, y, h * 0.62)], 0.13, "steell", 8, flange=3.2)
    # open reactor building: a concrete frame with three floors of vessels
    sx0, sy0, q = 1.0, 7.6, 5.4
    for i in range(4):
        for j in range(3):
            m.box(sx0 + i * q, sy0 + j * q, 0.1, 0.5, 0.5, 15.2, "conc")
    for z in (5.0, 10.0, 15.0):
        for i in range(4):
            m.box(sx0 + i * q, sy0 + q, z, 0.4, q * 2 + 0.5, 0.5, "conc", bottom=True, step=5)
        for j in range(3):
            m.box(sx0 + q * 1.5, sy0 + j * q, z, q * 3 + 0.5, 0.4, 0.5, "conc", bottom=True, step=5)
        if z < 12:
            m.box(sx0 + q * 1.5, sy0 + 9.2, z + 0.5, q * 3, 3.0, 0.08, "diamond", bottom=True).box(sx0 + q * 1.5, sy0 + 1.3, z + 0.5, q * 3, 2.4, 0.08, "diamond", bottom=True)
            m.rail([(sx0, sy0, z + 0.55), (sx0 + q * 3, sy0, z + 0.55), (sx0 + q * 3, sy0 + q * 2, z + 0.55), (sx0, sy0 + q * 2, z + 0.55), (sx0, sy0, z + 0.55)], 1.0, "yellow")
    for i in range(3):
        x, y = sx0 + q * (i + 0.5), sy0 + 5.2
        for z, r, h in ((5.2, 1.5, 3.1), (10.2, 1.2, 2.8)):
            m.cyl(x, y, z, r, h, ("steell", "maching")[i % 2], seg=22).ball(x, y, z + h, r, "steell", 22, 8, 0.5, half=True, layer="metal").cyl(x, y, z - 0.9, 0.3, 0.95, "steell", r2=r, seg=22)
            m.cyl(x, y, z + h * 0.5, r * 1.02, 0.12, "galv", seg=22).cyl(x, y, z + h + r * 0.4, 0.28, 0.7, "maching", seg=10)
        m.pipe([(x + 1.1, y - 1.0, 1.4), (x + 1.1, y - 1.0, 9.0), (x + 0.5, y - 0.3, 10.4)], 0.14, "copper", 8, flange=2.4)
        m.tube((x - 1.5, sy0 + 2.6, 1.2), (x + 1.5, sy0 + 2.6, 1.2), 0.7, "steell", seg=16).box(x, sy0 + 2.6, 0.1, 1.8, 0.9, 0.5, "concd")
    for f in range(2):   # stairs up to the floors
        for i in range(10):
            m.box(sx0 - 1.0, sy0 + 0.6 + (i if f == 0 else 9 - i) * 0.5, 0.15 + f * 5.2 + i * 0.5, 1.1, 0.5, 0.1, "diamond", bottom=True)
        for s in (-0.55, 0.55):
            a, b = (sy0 + 0.4, sy0 + 5.5) if f == 0 else (sy0 + 5.3, sy0 + 0.2)
            m.tube((sx0 - 1.0 + s, a, 0.2 + f * 5.2), (sx0 - 1.0 + s, b, 5.2 + f * 5.2), 0.09, "steel", seg=4, smooth=False)
    # gas holders
    for y in (18.0, 9.4):
        x, r, z = 24.8, 3.4, 5.5
        m.ball(x, y, z, r, "cream", 28, 16, layer="plain")
        for k in (-0.4, 0, 0.4):
            m.tube((x, y, z + k * r - 0.05), (x, y, z + k * r + 0.05), r * math.sqrt(1 - k * k) * 1.008, "galv", seg=28, caps=False)
        for i in range(8):
            t = math.pi * (i + 0.5) / 4
            m.tube((x + math.cos(t) * r, y + math.sin(t) * r, 0.1), (x + math.cos(t) * r * 0.98, y + math.sin(t) * r * 0.98, z + 0.2), 0.16, "steel", seg=8)
        m._solid([(x - 3, y - 3, 0), (x + 3, y + 3, 9)])
        m.cyl(x, y, z + r * 0.98, 0.9, 0.12, "diamond", seg=14)
        ring_rail(m, x, y, 0.85, z + r, 8)
        m.pipe([(x, y, z - r), (x, y, 1.0), (x - 6.6, y, 1.0)], 0.16, "warn", 8, flange=2.6)
    # tank farm in a bund, filled from tank lorries at the stand beside it
    for i, (x, y, r, h) in enumerate(((-23.8, -6.8, 3.5, 8.6), (-15.4, -6.8, 3.5, 8.6), (-23.8, -15.4, 3.5, 7.0), (-15.4, -15.4, 3.5, 7.0))):
        tank_v(m, x, y, r, h, "cream" if i < 2 else "steell")
        for k in range(2):
            m.cyl(x, y, h * (0.4 + 0.3 * k), r * 1.006, 0.12, ("warn", "yellow", "signal", "maching")[i], seg=26)
        text(m, "%d" % (i + 1), "x", y - r - 0.02, -1, x + 1.6, h * 0.5, 0.9, "framed")
    for x0, y0, x1, y1 in ((-28.6, -20.2, -10.8, -20.2), (-28.6, -2.2, -10.8, -2.2), (-28.6, -20.2, -28.6, -2.2), (-10.8, -20.2, -10.8, -2.2)):
        m.box((x0 + x1) / 2, (y0 + y1) / 2, 0.1, abs(x1 - x0) + 0.35, abs(y1 - y0) + 0.35, 1.2, "conc")
    m.pipe([(-19.6, -19.4, 0.5), (-19.6, -3.0, 0.5), (-19.6, 1.4, 0.5), (-19.6, 1.4, 5.6)], 0.16, "steell", 8, flange=3)
    for y in (-15.4, -6.8):
        m.pipe([(-20.5, y, 0.7), (-18.8, y, 0.7)], 0.14, "steell", 8, flange=1.2)
    for i in range(3):   # day tanks between the drums and the reactors
        y = -3.4 - i * 2.4
        m.tube((-1.8, y, 1.9), (4.6, y, 1.9), 0.95, "cream", seg=20)
        for s, xx in ((-1, -1.8), (1, 4.6)):
            m.tube((xx, y, 1.9), (xx + s * 0.4, y, 1.9), 0.95, "cream", 0.5, 20)
        for xx in (-0.4, 3.2):
            m.box(xx, y, 0.15, 0.4, 1.5, 1.0, "concd").tube((xx - 0.06, y, 1.9), (xx + 0.06, y, 1.9), 0.975, "galv", seg=20)
    # pipe bridge on concrete portals through the whole plant
    for i in range(7):
        x = -26.5 + i * 7.2
        for y in (0.9, 3.5):
            m.box(x, y, 0.1, 0.4, 0.4, 7.0, "conc")
        for z in (5.1, 6.9):
            m.box(x, 2.2, z, 0.4, 3.2, 0.35, "conc", bottom=True)
    for (z, dy, r, c) in ((5.45, -0.9, 0.3, "galv"), (5.45, 0.0, 0.18, "copper"), (5.45, 0.8, 0.24, "steell"), (7.25, -0.8, 0.36, "galv"), (7.25, 0.2, 0.16, "yellow"), (7.25, 0.9, 0.16, "warn")):
        m.pipe([(-27, 2.2 + dy, z + r), (17.4, 2.2 + dy, z + r)], r, c, 8, flange=5.5)
    for x in (-20, -13.6, -8.6):
        m.pipe([(x, 2.9, 7.45), (x, 8.6, 7.45), (x, 11.6, 5.0)], 0.2, "galv", 8, flange=2.5)
    for i in range(3):
        m.pipe([(sx0 + q * (i + 0.5) - 1.0, 3.0, 5.7), (sx0 + q * (i + 0.5) - 1.0, 6.4, 5.7), (sx0 + q * (i + 0.5) - 1.0, 11.8, 5.9)], 0.16, ("copper", "steell", "yellow")[i], 8, flange=2.5)
    # filling hall: acid proof brick, no spark gets in
    X, Y, W, D, H = 19.2, -11.6, 18, 16, 6.8
    walls(m, X, Y, W, D, H, "brickw", [("s", 13.0, 4.2)])
    m.brickwork = None
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    slate(m, X, Y, H + 0.15, W, D, 2.4, "roofl", "brickw")
    lantern(m, X, Y, H + 1.9, 12, 3.6, 1.8)
    arches(m, "y", x0, -1, y0 + 0.8, y1 - 0.8, 2.0, 3.6, 5, 1.7, "brickw", "brick")
    arches(m, "y", x1, 1, y0 + 0.8, y1 - 0.8, 2.0, 3.6, 5, 1.7, "brickw", "brick")
    arches(m, "x", y0, -1, 16.6, 27.6, 2.0, 3.6, 4, 1.7, "brickw", "brick")
    annex_gate(m, "x", y0, -1, 13.0, 4.2, 4.2, c="warn")
    loading(m, "x", y0, -1, 10.4, 15.6, 1, "EXPLOSIVES OUT", 2.8, 5.2)
    shop(m, "x", y0, -1, 22.1, 6.0, "ЦЕХ 2", 0.45, "framed")
    for y in (-15.5, -7.5):   # vapours are sucked off
        fan(m, 27.0, y, H + 0.9, 90, 0.9, 2.4)
    frame(m, X, Y, W, D, 6.2, 6, rail=False, c="conc")
    # the pulp comes through the pipe from the reactors, is filled into drums, dried and packed
    LY = -11.0
    cell(m, 13.0, LY, 0, 2.6, 2.3, 2.6, "steell", "fill", ends=(0, 1))
    m.pipe([(8.6, 2.2, 5.6), (8.6, -2.6, 5.4), (12.7, -5.4, 5.3), (12.74, LY, 5.3), (12.74, LY, 4.6)], 0.16, "copper", 8, flange=2.2)
    rollers(m, 14.2, LY, 15.3, LY, 0.9)
    cell(m, 16.4, LY, 0, 2.4, 2.2, 2.4, "warn", "heat")
    rollers(m, 17.5, LY, 18.2, LY, 0.9)
    cell(m, 19.2, LY, 0, 2.0, 2.1, 2.2, "maching", "test")
    outfeed(m, 21.35, LY, 0, "warn")
    flow(m, [(13.0, LY), (21.35, LY)], [("wip_pulp", 4.2), ("item_explosives",)], 1.8, 0.85)
    slots(m, 12.4, -5.2, 9, "out", 1.6, high=2)
    m.cabinet(26.6, -17.4, 0.15, 1.0, -90)
    m.part("body")
    infeed(m, 2.6, -12.5, 90, "chemicals", "signal")   # drums are emptied into the tanks beside the reactors
    for k in (-0.5, 0.5):
        m.pipe([(2.6 + k, -10.5, 2.3), (2.6 + k, -10.5, 3.2), (2.6 + k, -8.2, 3.2), (2.6 + k, -8.2, 2.8)], 0.1, "galv", 8, flange=1.2)
    for y in (-8.2, -5.8):
        m.pipe([(1.4, y, 2.8), (1.4, y + 1.2, 3.2), (1.4, y + 2.4, 2.8)], 0.1, "galv", 8)
    m.pipe([(1.4, -3.4, 2.8), (1.4, -1.0, 3.4), (1.4, 2.2, 5.5)], 0.12, "copper", 8, flange=1.6)
    slots(m, -7.4, -16.8, 5, "in", 1.5, rz=0)
    lean_to(m, -4.4, -16.6, 8.2, 3.4, 3.8, open_=True)   # roof over the drums
    m.cabinet(6.4, -3, 0.15, 1.2, 90)
    lane(m, [(-4.4, -21.6), (-4.4, -18.8)])
    chimney(m, -26.4, 19.0, 1.2, 42, True)
    m.pipe([(-26.4, 17.6, 4.0), (-26.4, 13.0, 4.0), (-22.0, 13.0, 4.0)], 0.5, "rust", 12, flange=2.4)
    block(m, -3.4, 19.4, 5.4, 5.2, 7.6, "brickw", 2, "nw", 2.6, units=1)
    kiosk(m, 8.0, -20.4, 0, "4")
    fire_post(m, -8.6, -21.4)
    fire_post(m, 16.6, -20.6)
    # modernisations
    pad(m, "line", 20.8, 1.4, 4.4, 4.4)
    m.part("refit_line")
    m.cyl(20.8, 1.4, 0.5, 2.0, 1.2, "concd", seg=8).cyl(20.8, 1.4, 1.7, 1.6, 12.5, "steell", seg=24).ball(20.8, 1.4, 14.2, 1.6, "steell", 24, 10, 0.6, half=True, layer="metal")
    for z in (5, 9.5, 13.4):
        m.cyl(20.8, 1.4, z, 2.5, 0.07, "diamond", seg=18)
        ring_rail(m, 20.8, 1.4, 2.4, z)
    m.pipe([(17.4, 2.2, 7.6), (18.4, 2.0, 11), (19.4, 1.4, 11)], 0.2, "galv", 8, flange=2)
    pad(m, "care", -26.6, 7.6, 4.0, 7.2)
    m.part("refit_care")
    for dy in (-1.7, 1.7):
        tank_v(m, -26.6, 7.6 + dy, 1.4, 4.6, "warn", 0.5, ladder=False)
    m.pipe([(-25.0, 4.6, 0.8), (-25.0, 1.2, 0.8), (-25.0, 1.2, 7.2)], 0.12, "warn", 8)
    pad(m, "store", -3.6, 10.4, 3.9, 8.4)
    m.part("refit_store")
    for dy in (-2.0, 2.0):
        tank_v(m, -3.6, 10.4 + dy, 1.7, 8.8, "steell", 0.5)
    m.part("body")
    m.part("beacon", (-13.6, 15, 38.2)).ball(-13.6, 15, 38.2, 0.25, "warn", 10, 8, mat="hot").part("body")
    for lv, x in (("lv2", 5.0), ("lv3", 13.0)):
        m.part("body").box(x, 20.8, 0.1, 5.6, 1.5, 0.55, "concd")
        m.part(lv).tube((x - 2.4, 20.8, 1.7), (x + 2.4, 20.8, 1.7), 1.0, "cream", seg=18)
        for k in (-1.5, 1.5):
            m.box(x + k, 20.8, 0.6, 0.35, 1.4, 0.6, "conc")
    m.part("body")
    return m


@model
def small_arms():
    m = Model("small_arms")
    m.slab(54, 32)
    X, Y, W, D, H = 4.0, 4.5, 44, 20, 7.8
    walls(m, X, Y, W, D, H, "brick", [("s", -11.05, 4.0), ("s", 19.05, 4.0)])
    m.brickwork = None
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    slate(m, X, Y, H + 0.15, W, D, 3.8, "roofr", "brick")
    lantern(m, X, Y, H + 3.0, 34, 4.4, 2.2)
    n = 10
    for yy, o in ((y0, -1), (y1, 1)):
        pilasters(m, "x", yy, o, x0 + 0.5, x1 - 0.5, n, 1.35, H - 1.9, "brickl")
        arches(m, "x", yy, o, x0 + 0.5, x1 - 0.5, 2.1, 4.6, n, 2.7, skip=(1, 8) if o < 0 else ())
    arches(m, "y", x1, 1, y0 + 0.6, y1 - 0.6, 2.1, 4.6, 5, 2.5)
    m.tube((x1 - 0.05, Y, H + 1.7), (x1 + 0.1, Y, H + 1.7), 1.0, "concl", seg=20).tube((x1, Y, H + 1.7), (x1 + 0.14, Y, H + 1.7), 0.8, "black", seg=20)
    for x, sign in ((-11.05, "PARTS IN"), (19.05, "ARMS OUT")):
        annex_gate(m, "x", y0, -1, x, 3.7, 4.4)
        loading(m, "x", y0, -1, x - 2.4, x + 2.4, 1, sign, 4.2, 5.4)
    shop(m, "x", y0, -1, X, 6.95, "ЦЕХ 4", 0.45)
    for x in (2.0, 10.4):   # fumes of the hardening ovens go out through the roof
        m.cyl(x, 0.6, H + 1.2, 0.42, 3.4, "rust", seg=14).cyl(x, 0.6, H + 4.6, 0.7, 0.4, "rust", 0.08, seg=14)
    frame(m, X, Y, W, D, 7.2, 5.6, rail=False)
    # two lines: barrels and receivers are machined, hardened, put together at the benches, test fired and boxed
    for y in (0.6, 7.0):
        process(m, -12.4, 20.4, y, "parts", "item_parts", [("mill", 3.0, "", {"c": "maching"}), ("mill", 3.0, "wip_rifle", {"c": "machineb"}),
                ("heat", 3.6, "", {"c": "rust"}), ("bench", 5.4), ("test", 2.8, "*", {"c": "maching"})], size=0.74)
    walkway(m, x0 + 1.4, 3.8, x1 - 1.4, 3.8, 0.9)
    slots(m, -15.4, 12.6, 6, "in", 1.6)
    slots(m, 8.0, 12.6, 10, "out", 1.6, high=2)
    for i in range(3):
        bench(m, -3.6 + i * 3.2, 12.8, 0, 2.6)
    m.part("body")
    # the front house in the manner of the fifties
    bx, by, bw, bd, bh = -22.4, 0.6, 8.4, 25.0, 12.4
    block(m, bx, by, bw, bd, bh, "rendery", 3, "", roof=False, plinth="plinth")
    fh = bh / 3
    for k in range(3):
        z = 0.15 + k * fh + 1.2
        if k == 0:
            arches(m, "y", bx - bw / 2, -1, by - bd / 2 + 1.0, by + bd / 2 - 1.0, z, 2.1, 8, 1.4, "rendery", "concl")
            arches(m, "x", by - bd / 2, -1, bx - bw / 2 + 0.7, bx + bw / 2 - 0.7, z, 2.1, 3, 1.3, "rendery", "concl", skip=(1,))
        else:
            wins(m, "y", bx - bw / 2, -1, by - bd / 2 + 1.0, by + bd / 2 - 1.0, z, 2.1, 8, 1.4)
            wins(m, "x", by - bd / 2, -1, bx - bw / 2 + 0.7, bx + bw / 2 - 0.7, z, 2.1, 3, 1.3)
        wins(m, "x", by + bd / 2, 1, bx - bw / 2 + 0.7, bx + bw / 2 - 0.7, z, 2.1, 3, 1.3)
        wins(m, "y", bx + bw / 2, 1, by - bd / 2 + 0.6, y0 - 0.4, z, 2.1, 2, 1.3)
    m.box(bx, by, 0.15 + fh - 0.15, bw + 0.24, bd + 0.24, 0.3, "concl", bottom=True, step=6)
    pilasters(m, "y", bx - bw / 2, -1, by - bd / 2 + 0.4, by + bd / 2 - 0.4, 8, 0.3 + fh, fh * 2 - 0.2, "concl", w=0.5, d=0.16)
    pilasters(m, "x", by - bd / 2, -1, bx - bw / 2 + 0.35, bx + bw / 2 - 0.35, 3, 0.3 + fh, fh * 2 - 0.2, "concl", w=0.5, d=0.16)
    crown(m, bx, by, bw, bd, 0.15 + bh, sides="sw")
    hipped(m, bx, by, 0.8 + bh, bw, bd, 2.6, "tile", 0.7)
    m.box(bx, by - bd / 2 + 0.1, 0.8 + bh, 4.2, 0.6, 1.7, "rendery").box(bx, by - bd / 2 + 0.1, 2.5 + bh, 4.6, 0.8, 0.2, "concl", bottom=True)   # attic
    text(m, "1954", "x", by - bd / 2 - 0.2, -1, bx, 1.2 + bh, 0.7, "concl")
    entrance(m, "x", by - bd / 2, -1, bx, 1.7, 2.3, 0.6, "woodd")
    steps(m, "x", by - bd / 2, -1, bx, 3.6, 3)
    for s in (-1.5, 1.5):
        m.cyl(bx + s, by - bd / 2 - 1.1, 0.6, 0.2, 3.3, "concl", 0.17, seg=14)
    m.box(bx, by - bd / 2 - 0.7, 3.9, 4.2, 1.6, 0.35, "concl", bottom=True).rail([(bx - 2, by - bd / 2 - 1.4, 4.25), (bx + 2, by - bd / 2 - 1.4, 4.25)], 0.8, "framed")
    # boiler house of the hardening shop with its chimney, oil tank and the shooting tunnel
    block(m, 23.0, -12.2, 6.6, 5.6, 4.2, "brick", 1, "se", 2.6, units=0)
    brickstack(m, 24.4, -7.8, 0.85, 24, smoke=2.2)
    m.tube((16.0, -14.4, 1.3), (19.2, -14.4, 1.3), 0.85, "maching", seg=18).box(17.6, -14.4, 0.1, 2.6, 1.3, 0.5, "concd")
    kiosk(m, -15.6, -13.8, 0, "5")
    air_tanks(m, -15.8, -8.4, 1)
    cables(m, "x", y0, -1, -8, 16, 1.6)
    lane(m, [(-11.05, -15.6), (-11.05, -6.6)])
    lane(m, [(19.05, -6.6), (19.05, -12.6), (14.4, -12.6), (14.4, -15.6)])
    fire_post(m, 0.2, -6.1)
    # modernisations
    pad(m, "line", 5.8, -13.0, 9.6, 3.8)
    m.part("refit_line")
    m.box(5.8, -13.0, 0.5, 9.2, 3.4, 3.8, "brickw")
    ribbon(m, "x", -14.7, -1, 1.6, 10.0, 1.7, 1.7, 3.0)
    flat(m, 5.8, -13.0, 4.3, 9.3, 3.5)
    for k in (2.8, 8.8):
        deflector(m, k, -13.0, 4.5, 0.4, 1.4)
    m.box(5.8, -8.4, 3.4, 1.9, 5.8, 2.2, "siding", bottom=True)
    pad(m, "store", -5.6, -13.6, 6.0, 3.0)
    m.part("refit_store")
    lean_to(m, -5.6, -13.6, 5.8, 2.8, 3.2, "brickw")
    gates(m, "x", -15.0, -5.6, 2.8, 2.5, "warn", lamp=False, z=0.5)
    m.part("lv2")
    row(m, deflector, -12, -2.4, 20, -2.4, 4, H + 0.9, 0.45, 1.9)
    m.part("lv3")
    row(m, deflector, -12, 11.4, 20, 11.4, 4, H + 0.9, 0.45, 1.9)
    m.part("body")
    return m


@model
def munitions():
    m = Model("munitions")
    m.slab(59, 37)
    X, Y, W, D, H = -5.0, 4.0, 40, 22, 6.2
    walls(m, X, Y, W, D, H, "brickw", [("s", 11.0, 4.0), ("s", -21.0, 4.0)])
    m.brickwork = None
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    shells(m, x0, x1, y0, y1, H + 0.15, 5, 2.4, "roofl")
    for yy, o in ((y0, -1), (y1, 1)):
        pilasters(m, "x", yy, o, x0 + 0.3, x1 - 0.3, 5, 1.35, H - 1.3, "concl", w=0.5, d=0.3)
    for i in range(5):
        a = x0 + i * 8 + 4
        if i in (1, 2, 3):
            ribbon(m, "x", y0, -1, a - 3.3, a + 3.3, 2.6, 2.2, 3.3)
        ribbon(m, "x", y1, 1, a - 3.3, a + 3.3, 2.6, 2.2, 3.3)
    wins(m, "y", x0, -1, y0 + 1, y1 - 1, 2.6, 2.2, 6, 2.2, "framed")
    for x, sign in ((-21.0, "CASES IN"), (11.0, "ROUNDS OUT")):
        annex_gate(m, "x", y0, -1, x, 4.0, 3.9, c="warn")
        loading(m, "x", y0, -1, x - 2.8, x + 2.8, 1, sign, 4.2, 4.9)
    shop(m, "x", y0, -1, -5, 5.2, "ЦЕХ 5", 0.5, "framed")
    frame(m, X, Y, W, D, 5.8, 8, rail=False, c="conc")
    # two lines: cases, shells or grenade bodies are pressed, varnished, filled between blast walls, checked and boxed
    for y, q in ((1.0, -1), (6.2, 1)):
        process(m, -19.6, 10.2, y, "steel parts castings", "@steel parts castings",
                [("press", 2.8, "ammo:wip_case grenade:wip_grenade shell:wip_shell", {"c": "maching"}), ("wash", 2.8, "", {"c": "machinew"}),
                 ("fill", 3.2, "*", {"c": "warn", "keys": "explosives", "s": q}), ("test", 2.6, "", {"c": "maching"})], size=0.8)
    for x in (-8.0, -2.4, 3.2):    # blast walls between the lines
        m.box(x, 3.6, 0.15, 0.35, 2.2, 2.6, "conc")
    slots(m, -23.0, 13.2, 7, "in", 1.5)
    slots(m, 1.4, 13.2, 8, "out", 1.6, high=2)
    m.part("body")
    # magazines for the explosives under earth, each with its own gate; a covered way leads to the filling cells
    for i, y in enumerate((12.6, 3.4, -5.8)):
        m.hull([(18.6, y - 4.1, 0.1), (28.6, y - 4.1, 0.1), (28.6, y + 4.1, 0.1), (18.6, y + 4.1, 0.1), (19.4, y - 2.4, 3.7), (26.6, y - 2.4, 3.9), (26.6, y + 2.4, 3.9), (19.4, y + 2.4, 3.7)], "grass", bev=0)
        for _ in range(7):
            m.note("plant", m.rnd.uniform(20, 26), y + m.rnd.uniform(-2.0, 2.0), 3.6, id=m.rnd.choice(("bush", "scrub", "scrub")), s=round(m.rnd.uniform(0.6, 0.9), 2))
        m.hull([(18.2, y - 3.6, 0.1), (18.9, y - 3.6, 0.1), (18.2, y + 3.6, 0.1), (18.9, y + 3.6, 0.1), (18.2, y - 2.0, 4.2), (18.9, y - 2.0, 4.2), (18.2, y + 2.0, 4.2), (18.9, y + 2.0, 4.2)], "conc", bev=0)
        gates(m, "y", 18.2, y, 2.6, 2.8, "warn", -1)
        text(m, str(i + 1), "y", 18.2, -1, y, 3.62, 0.4, "frame")
        m.cyl(23, y, 3.6, 0.2, 1.4, "galv", seg=8).cyl(23, y, 5.0, 0.36, 0.2, "galv", 0.05, seg=10)
        lane(m, [(16.6, y), (15.4, y)], "warn")
    lane(m, [(16.6, -8.6), (16.6, 14.8)], "warn")
    m.box(16.6, 4.0, 4.5, 3.0, 24, 0.14, "roofl", bottom=True, step=5)
    for y in (-7.6, 0, 8, 15.6):
        m.box(15.5, y, 0.1, 0.16, 0.16, 4.4, "steel")
    for y in (-2, 4, 10):   # earth bank towards the neighbour
        m.hull([(-28.8, y - 3.2, 0.1), (-25.6, y - 3.2, 0.1), (-25.6, y + 3.2, 0.1), (-28.8, y + 3.2, 0.1), (-27.6, y - 2.6, 2.4), (-26.8, y - 2.6, 2.4), (-26.8, y + 2.6, 2.4), (-27.6, y + 2.6, 2.4)], "grass", bev=0)
    block(m, 23.6, -14.8, 8.6, 5.2, 3.6, "brickw", 1, "swe", 2.7, units=0, skip={"s": [0]})
    entrance(m, "x", -17.4, -1, 20.9, 1.1, 2.1)
    kiosk(m, 16.2, -15.8, 0, "6")
    for x, y in ((-28, 17), (28, 17.6), (-28, -17), (28.4, -10.8)):   # lightning rods
        m.cyl(x, y, 0.1, 0.14, 21, "steell", 0.03, seg=6)
    lane(m, [(-21, -8.4), (-21, -10.2)])
    lane(m, [(11, -8.4), (11, -18)])
    fire_post(m, 3.8, -7.6)
    fire_post(m, -13, -7.6)
    # modernisations
    pad(m, "line", -5.0, -14.2, 12.6, 4.4)
    m.part("refit_line")
    m.box(-5.0, -14.2, 0.5, 12.2, 4.0, 3.6, "conc")
    wins(m, "x", -16.2, -1, -10.8, 0.8, 2.2, 1.1, 5, 1.6, "framed")
    flat(m, -5.0, -14.2, 4.1, 12.3, 4.1)
    for k in (-9, -5, -1):
        m.cyl(k, -14.2, 4.2, 0.2, 0.5, "steell", seg=10).cyl(k, -14.2, 4.7, 0.2, 0.7, "steell", 0.9, seg=16).cyl(k, -14.2, 5.4, 0.9, 1.2, "steell", seg=16)
    m.box(-5.0, -9.6, 3.0, 1.6, 5.4, 1.9, "siding", bottom=True)
    pad(m, "store", -21.0, -14.4, 11.0, 5.0)
    m.part("refit_store")
    m.hull([(-26.4, -16.8, 0.5), (-15.6, -16.8, 0.5), (-15.6, -12.0, 0.5), (-26.4, -12.0, 0.5), (-25.4, -15.6, 3.6), (-16.6, -15.6, 3.6), (-16.6, -13.2, 3.6), (-25.4, -13.2, 3.6)], "grass", bev=0)
    m.box(-21.0, -12.4, 0.5, 4.2, 1.2, 3.4, "conc")
    gates(m, "x", -11.8, -21.0, 2.8, 2.7, "warn", 1, 0.5, lamp=False)
    m.part("lv2")
    row(m, deflector, x0, Y - 4, x1, Y - 4, 5, H + 2.4, 0.5, 1.5)
    m.part("lv3")
    row(m, deflector, x0, Y + 6, x1, Y + 6, 5, H + 2.4, 0.5, 1.5)
    m.part("body")
    return m


@model
def artillery_plant():
    m = Model("artillery_plant")
    m.slab(75, 40)
    X, Y, W, D, H = -1.0, 3.6, 56, 24, 10.6
    walls(m, X, Y, W, D, H, "brick", [("s", -15.25, 5.2), ("s", 12.2, 5.2), ("e", 2, 6.5)])
    m.brickwork = None
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    flat(m, X, Y, H + 0.15, W, D)
    for i in range(5):   # lanterns across the hall
        lantern(m, x0 + 6.4 + i * 10.8, Y, H + 0.3, 19, 5.4, 2.6, along="y", c="rust")
    n = 10
    st = (W - 1.0) / n
    for yy, o in ((y0, -1), (y1, 1)):
        pilasters(m, "x", yy, o, x0 + 0.5, x1 - 0.5, n, 1.35, H - 2.0, "brickl")
    for i in range(n):
        a = x0 + 0.5 + st * (i + 0.5)
        if i not in (2, 7):
            wins(m, "x", y0, -1, a - 2.2, a + 2.2, 2.2, 4.0, 1, 3.9, "brickd", 5 * 16 + 5)
        wins(m, "x", y0, -1, a - 2.2, a + 2.2, 7.6, 1.5, 1, 3.9, "brickd", 5 * 16 + 2)
        wins(m, "x", y1, 1, a - 2.2, a + 2.2, 2.2, 6.6, 1, 3.9, "brickd", 5 * 16 + 8)
    wins(m, "y", x0, -1, y0 + 1, 2.0, 2.2, 6.6, 2, 3.4, "brickd", 4 * 16 + 8)
    for x, sign in ((x0 + 0.5 + st * 2.5, "CASTINGS IN"), (x0 + 0.5 + st * 7.5, "GUNS OUT")):
        annex_gate(m, "x", y0, -1, x, 4.7, 4.9)
        loading(m, "x", y0, -1, x - 2.8, x + 2.8, 1, sign, 4.6, 6.0)
    gates(m, "y", x1, 2, 6.5, 6, "maching", 1)
    shop(m, "x", y0, -1, x0 + 0.5 + st * 4.5, 6.62, "ЦЕХ 6", 0.55)
    frame(m, X, Y, W, D, 10.0, 6.6)
    # carriages are welded in a closed cell, get their wheels, then the barrel, and are painted. The gun leaves on its wheels
    LY = 0.0
    s0, s1, s2, s3 = -21.0, -12.4, -4.0, 7.6
    m.box(-3, LY, 0.15, 42, 2.9, 0.03, "slabl", step=4)
    for k in (-1, 1):
        m.box(-3, LY + k * 1.3, 0.15, 44, 0.14, 0.05, "steel").mark(x0 + 5, LY + k * 1.6, 17, LY + k * 1.6, 0.19)
    cell(m, s0 + 0.4, LY, 0, 6.8, 3.8, 3.4, "maching", "heat", ow=3.0, oh=2.9, z0=0.08, ends=(0, 1))
    infeed(m, s0, LY + 1.9 + 3.13, -90, "castings")
    for k, q in (("l", -1), ("r", 1)):
        magazine(m, k, s1, LY, q, 3.0, 2.5, "parts" if q > 0 else None)
    for dx, q in ((-2.4, -1), (2.0, 1), (2.4, -1)):
        m.note("work", s2 + dx, LY + q * 2.6, 0.15, 0 if q < 0 else 180)
    m.note("work", s1 - 2.4, LY - 2.4, 0.15).note("spark", s2, LY - 0.6, 1.3, c="weld")
    cell(m, 8.0, LY, 0, 11.0, 3.8, 3.6, "machinew", "wash", ow=3.0, oh=3.1, z0=0.06)
    # barrels: forgings are bored and rifled in a long closed mill and come out on a trolley
    infeed(m, -15.4, 8.4, 0, "castings")
    cell(m, -7.95, 8.4, 0, 8.6, 2.6, 2.6, "maching", "mill", ow=1.8, oh=2.1, z0=0.1)
    for k in (-1, 1):
        m.box(2.2, 8.4 + k * 0.6, 0.15, 11.0, 0.12, 0.05, "steel")
    lathe(m, 5.0, 11.4, 0, 8.4, 0.2)
    lathe(m, 14.4, 11.4, 0, 7.0, 0.16)
    m.note("assembly", 0, 0, 0.2, at=[s0, s1, s2, s3], line=-LY, out=16.0, slide=2.5, paint=3,
           turret={"st": 2, "from": [-9.2, -8.4], "to": [0.2, -8.4], "y": 1.05, "hoist": "a"})
    slots(m, -26.6, 13.6, 8, "in", 1.5)
    slots(m, 18.4, 5.4, 1, "gun", rz=0, sx=2.8, sy=8.6)
    slots(m, 18.4, -3.0, 1, "gun", rz=0, sx=2.8, sy=8.0)
    hoist(m, "a", 0.2, Y, D, 10.0, [-13, 12], tag="16 t")
    m.part("body")
    # the tower where barrels hang upright in the furnace and are lowered into oil
    tx, ty = -33.2, 8.4
    m.box(tx, ty, 0.1, 7.6, 9.0, 27, "brick", step=5).box(tx, ty, 0.1, 7.9, 9.3, 1.4, "plinth").box(tx, ty, 21.4, 8.1, 9.5, 0.4, "concl", bottom=True).box(tx, ty, 26.8, 8.3, 9.7, 0.5, "concl", bottom=True)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(tx + a * 3.6, ty + b * 4.3, 1.4, 0.9, 0.9, 25.6, "brickl")
    for yy, o in ((ty - 4.5, -1), (ty + 4.5, 1)):
        wins(m, "x", yy, o, tx - 2.2, tx + 2.2, 6.6, 13.4, 2, 1.3, "brickd", 2 * 16 + 12)
        wins(m, "x", yy, o, tx - 2.8, tx + 2.8, 22.6, 2.8, 3, 1.4, "brickd")
    wins(m, "y", tx - 3.8, -1, ty - 3.4, ty + 3.4, 3.0, 17.0, 3, 1.3, "brickd", 2 * 16 + 14)
    wins(m, "y", tx - 3.8, -1, ty - 3.4, ty + 3.4, 22.6, 2.8, 3, 1.4, "brickd")
    gates(m, "x", ty - 4.5, tx, 3.6, 4.6, "maching")
    m.rooftop(tx, ty, 27.1, 8.2, 9.6, 2)
    m.ladder(tx + 3.3, ty - 4.7, 1.0, 27.8, 0, -1)
    for k in (-1.4, 1.4):
        m.cyl(tx + k, ty + 2.4, 27.2, 0.4, 4.6, "rust", seg=14).cyl(tx + k, ty + 2.4, 31.8, 0.62, 0.3, "rust", 0.1, seg=14)
        m.note("smoke", tx + k, ty + 2.4, 32.2, r=1.2)
    tank_v(m, -35.2, 1.0, 1.5, 4.6, "dark")   # quenching oil
    m.pipe([(-33.8, 1.0, 1.0), (-33.2, 1.0, 1.0), (-33.2, 3.8, 1.0)], 0.14, "black", 8)
    # offices
    block(m, 32.4, 7.4, 8.6, 15, 10.8, "renderg", 3, "sne", 2.9, 1.5, 1.8, units=3, band="concl", skip={"s": [0]})
    entrance(m, "x", -0.1, -1, 30.0, 1.6, 2.3, 0.45)
    steps(m, "x", -0.1, -1, 30.0, 3.0, 2)
    canopy(m, "x", -0.1, -1, 30.0, 3.2, 1.6, 3.3)
    # forgings wait in front of the gate under their own crane
    for i in range(6):
        x = -34.6 + i * 0.9
        m.tube((x, -17.4, 0.85), (x, -11.2, 0.85), 0.24, "steel", 0.15, 14).tube((x, -17.42, 0.85), (x, -17.4, 0.85), 0.11, "black", seg=12)
    for y in (-16.6, -12.6):
        m.box(-32.4, y, 0.15, 5.6, 0.3, 0.46, "woodd")
    jib(m, -28.2, -14.4, 6.0, 5.6, 180, tag="3 t")
    kiosk(m, -27.6, -18.2, 0, "7")
    air_tanks(m, -26.8, -10.2, 2)
    cables(m, "x", y0, -1, -11, 8, 1.6)
    lane(m, [(-15.25, -19.4), (-15.25, -9.6)])
    lane(m, [(12.2, -9.6), (12.2, -19.4)])
    scrap_bins(m, 21.6, -17.2, 2, 3.0, 3.8)
    fire_post(m, 3, -9.0)
    # modernisations
    pad(m, "line", 31.6, -11.4, 9.6, 8.6)
    m.part("refit_line")
    m.box(31.6, -11.4, 0.5, 9.2, 8.2, 7.4, "panel", step=4)
    ribbon(m, "x", -15.5, -1, 27.6, 35.6, 4.2, 2.6, 4)
    ribbon(m, "y", 36.2, 1, -15.0, -7.8, 4.2, 2.6, 3.6)
    gates(m, "x", -15.5, 31.6, 4, 3.2, "maching", z=0.5, lamp=False)
    flat(m, 31.6, -11.4, 7.9, 9.3, 8.3)
    m.box(26.0, -9.4, 4.4, 2.2, 2.6, 2.4, "siding", bottom=True)
    pad(m, "store", -3.4, -15.8, 12.0, 4.2)
    m.part("refit_store")
    for k in range(2):
        for i in range(7):
            m.tube((-8.6, -17.3 + i * 0.5, 1.2 + k * 1.2), (1.2, -17.3 + i * 0.5, 1.2 + k * 1.2), 0.2, "steel", 0.13, 12)
        for x in (-7.8, -3.4, 0.6):
            m.box(x, -15.8, 0.95 + k * 1.2, 0.2, 3.8, 0.12, "rust", bottom=True)
    lean_to(m, -3.4, -15.8, 12.2, 4.4, 4.4, open_=True)
    m.part("lv2")
    row(m, deflector, x0 + 6, y1 - 1.4, x1, y1 - 1.4, 5, H + 0.3, 0.55, 2.0)
    m.part("lv3")
    row(m, deflector, x0 + 6, y0 + 1.4, x1, y0 + 1.4, 5, H + 0.3, 0.55, 2.0)
    m.part("body")
    return m


@model
def engine_works():
    m = Model("engine_works")
    m.slab(59, 37)
    X, Y, W, D, H = -4.0, 5.0, 46, 22, 9.4
    walls(m, X, Y, W, D, H, "panelb", [("s", 13, 5), ("s", -9, 5)])
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    flat(m, X, Y, H + 0.15, W, D)
    for i in range(7):   # zenith lights
        for j in range(3):
            x, y = x0 + 4 + i * 6.35, y0 + 4.4 + j * 6.6
            m.box(x, y, H + 0.25, 3.2, 3.2, 0.55, "concl")
            q = [(x - 1.4, y - 1.4), (x + 1.4, y - 1.4), (x + 1.4, y + 1.4), (x - 1.4, y + 1.4)]
            for a, b in zip(q, q[1:] + q[:1]):
                m._face([(*a, H + 0.8), (*b, H + 0.8), (x, y, H + 1.6)], "blue", "glass", glass=17)
    ribbon(m, "x", y0, -1, x0 + 0.6, x1 - 0.6, 6.9, 1.8)
    ribbon(m, "x", y0, -1, -5.4, 9.4, 2.2, 3.0, 5)
    ribbon(m, "x", y0, -1, x0 + 0.6, -12.6, 2.2, 3.0, 5)
    ribbon(m, "x", y1, 1, x0 + 0.6, x1 - 0.6, 2.2, 3.0)
    ribbon(m, "x", y1, 1, x0 + 0.6, x1 - 0.6, 6.9, 1.8)
    for z, h in ((2.2, 3.0), (6.9, 1.8)):
        ribbon(m, "y", x0, -1, y0 + 0.8, y1 - 0.8, z, h, 5)
    for x, sign in ((-9, "BLOCKS IN"), (13, "ENGINES OUT")):
        annex_gate(m, "x", y0, -1, x, 5, 4.7, c="signal")
        loading(m, "x", y0, -1, x - 3.0, x + 3.0, 1, sign, 4.6, 5.8)
    shop(m, "x", y0, -1, 2, 5.6, "ЦЕХ 7", 0.6, "framed")
    frame(m, X, Y, W, D, 8.8, 6.4, c="conc")
    # blocks are milled and washed, put together with parts from the side, finished by hand and run in the test cell
    process(m, -21.6, 14.2, 2.4, "castings", "item_castings", [("mill", 3.6, "wip_block", {"c": "maching"}), ("wash", 3.0, "", {"c": "machinew"}),
            ("bench", 5.4), ("pack", 3.4, "item_engine", {"keys": "parts", "s": -1, "c": "machineb"}), ("bench", 2.7),
            ("test", 3.6, "", {"c": "conc", "h": 2.8})], gap=2.6, size=1.0, w=1.1)
    walkway(m, x0 + 1.4, 6.8, x1 - 1.4, 6.8, 1.2)
    slots(m, -24.6, 13.8, 8, "in", 1.6)
    slots(m, 4.0, 13.8, 8, "out", 1.6, high=1)
    for i in range(5):
        stand(m, -9.4 + i * 2.3, 13.0, 90, i % 2 == 0)
    cabin(m, 16.6, 8.8, 3.0, 4.0)
    crane(m, "crane_a", -9, Y, D, 8.8, tag="5 t", run=[0, 0])
    m.part("body")
    # test house: thick walls, every cell has its own exhaust with a silencer, fuel comes from the tanks in front
    bx, by = 24.2, 5.0
    m.box(bx, by, 0.1, 9.2, 20.6, 7.4, "conc", step=4).box(bx, by, 7.0, 9.5, 20.9, 0.5, "concl", bottom=True)
    flat(m, bx, by, 7.5, 9.2, 20.6)
    for i in range(4):
        y = by - 7.7 + i * 5.1
        if i < 3:
            m.wbox("y", 28.8, 1, y + 2.55, 0, 0.15, 0.4, 0.5, 7.2, "concl")
        gates(m, "y", 28.8, y, 2.8, 3.2, "signal", 1, lamp=False)
        wins(m, "y", 28.8, 1, y - 1.4, y + 1.4, 4.6, 1.2, 1, 2.2, "framed")
        m.cyl(bx - 1.5, y, 7.6, 1.15, 0.5, "concd", seg=18).cyl(bx - 1.5, y, 8.1, 0.95, 4.2, "steell", seg=20).cyl(bx - 1.5, y, 12.3, 0.95, 0.6, "steell", 0.5, seg=20).cyl(bx - 1.5, y, 12.9, 0.5, 1.8, "rust", seg=14)
        m.box(bx + 2.0, y, 7.6, 2.4, 2.6, 1.4, "grille", top="galv")
    ribbon(m, "x", by - 10.3, -1, 20.4, 28.0, 4.2, 1.8, 3.8)
    text(m, "TEST CELLS", "x", by - 10.34, -1, 24.2, 3.2, 0.42, "framed")
    for i in range(2):
        tank_v(m, 22.2 + i * 4.2, -13.0, 1.6, 4.6, "cream")
    for p in ((24.3, -15.6, 9.0, 0.25), (24.3, -10.4, 9.0, 0.25), (19.9, -13.0, 0.25, 5.4), (28.7, -13.0, 0.25, 5.4)):
        m.box(p[0], p[1], 0.1, p[2], p[3], 0.9, "conc")
    m.pipe([(24.3, -11.4, 0.6), (24.3, -9.8, 1.3), (24.3, -7.4, 1.3), (24.3, -5.2, 1.3)], 0.1, "yellow", 8)
    # design office with a glazed bridge into the hall
    block(m, -20.4, -13.0, 16.0, 7.6, 10.4, "panel", 3, "snwe", 3.2, 2.7, 1.6, units=3, style="ribbon", skip={"s": [2]})
    entrance(m, "x", -16.8, -1, -20.4, 1.9, 2.3, 0.45, "framed")
    steps(m, "x", -16.8, -1, -20.4, 3.4, 2)
    canopy(m, "x", -16.8, -1, -20.4, 4.0, 1.4, 3.2, posts=False)
    m.box(-23.6, -7.6, 4.2, 2.6, 3.4, 0.3, "conc", bottom=True).box(-23.6, -7.6, 7.0, 2.8, 3.4, 0.25, "conc", bottom=True)
    for s in (-1, 1):
        m.pane("y", -23.6 + s * 1.25, s, -7.6, 4.5, 3.2, 2.5, 0.0, 4 * 16 + 2)
    lane(m, [(-9, -17.8), (-9, -7.6)])
    lane(m, [(13, -7.6), (13, -11.4), (4.6, -11.4), (4.6, -17.8)])
    kiosk(m, 16.6, -16.2, 0, "8")
    cables(m, "x", y0, -1, -5, 9, 1.6)
    fire_post(m, 4.2, -6.6)
    # modernisations
    pad(m, "line", -2.0, -14.8, 8.8, 4.6)
    m.part("refit_line")
    m.box(-2.0, -14.8, 0.5, 8.4, 4.2, 5.0, "panelb")
    ribbon(m, "x", -16.9, -1, -5.8, 1.8, 2.2, 2.2, 3.8)
    flat(m, -2.0, -14.8, 5.5, 8.5, 4.3)
    m.box(-2.0, -9.4, 3.6, 2.2, 6.8, 2.2, "siding", bottom=True)
    pad(m, "care", 9.6, -15.4, 6.6, 3.2)
    m.part("refit_care")
    for i in range(3):
        m.cyl(7.6 + i * 2.0, -15.4, 0.5, 0.85, 3.2, "maching", seg=18).ball(7.6 + i * 2.0, -15.4, 3.7, 0.85, "maching", 18, 8, 0.4, half=True)
    m.pipe([(6.8, -14.4, 1.0), (12.6, -14.4, 1.0), (12.6, -14.4, 5.4), (17.6, -14.4, 5.4), (17.6, -6.2, 5.4)], 0.16, "copper", 8, flange=2.4)
    pad(m, "store", 17.0, -11.0, 3.4, 4.4)
    m.part("refit_store")
    for k in range(3):
        for j in range(3):
            o = m.push(17.0, -12.4 + j * 1.4, 0.5 + k * 1.15)
            m.box(0, 0, 0, 3.0, 1.2, 0.1, "woodd", bottom=True)
            for i in range(3):
                m.cbox(-0.95 + i * 0.95, 0, 0.1, 0.75, 1.05, 0.8, "rust", 0.06)
            m.pop(o)
    m.part("lv2")
    row(m, deflector, x0 + 1, y0 + 1.2, x1, y0 + 1.2, 6, H + 0.3, 0.45, 1.5)
    m.part("lv3")
    row(m, deflector, x0 + 1, y1 - 1.2, x1, y1 - 1.2, 6, H + 0.3, 0.45, 1.5)
    m.part("body")
    return m
