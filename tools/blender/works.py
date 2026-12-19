"""The halls of the works: production, stores and power in the manner of Soviet industry of the 1950s to 1970s.

Sizes match Defs.BUILDINGS. Fronts face -Y. interior.py has what stands inside, stroy.py the architecture.
Parts refit_<id> are modernisations that the player buys (Defs.REFITS), lv2 and lv3 appear with the upgrades. They stand
on foundations or roofs that are there from the beginning, so the ways of the vehicles never change.
"""
import math

from buildings import tank_v, text, transformer
from halls import bunting, coil, gantry, ibeams, mast, plates
from interior import (bench, cabin, cell, crane, duct, engine, flow, frame, furnace, gatepart, hoist, infeed, lathe, magazine,
                      outfeed, oven, process, rack, rollers, shelves, slots, stand, turbine_set, walkway, walls)
from kit import Model
from plant_kit import (air_tanks, annex_gate, bar_store, belt, cables, compressor, fan, filter_house, fire_post, gatehouse, jib, kiosk,
                       lane, loading, scales, scrap_bins, silo, ventilation, wall_pipes, wet_cooler)
from stroy import (arches, block, board, brickstack, canopy, chimney, cooling_tower, crown, cyclone, deflector, entrance, fence,
                   gates, grow, hipped, lantern, lean_to, nave, pad, pilasters, ribbon, row, shells, slate, steps, trestle, wins)

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


def text_row(m, x, y, n, step, size=1.3):
    """Numbers painted on the ground, read from the front."""
    for i in range(n):
        ground(m, str(i + 1), x + i * step, y, size)
    return m


def ground(m, s, x, y, size=1.2, c="frame"):
    """Lettering on the yard."""
    import bpy
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.size, cu.align_x, cu.resolution_u = s, size * 1.4, "CENTER", 2
    ob = bpy.data.objects.new("t", cu)
    me = ob.to_mesh()
    for p in me.polygons:
        pts = [(x + me.vertices[v].co.x, y + me.vertices[v].co.y, 0.175) for v in p.vertices]
        up = (pts[1][0] - pts[0][0]) * (pts[2][1] - pts[0][1]) - (pts[1][1] - pts[0][1]) * (pts[2][0] - pts[0][0])
        m._face(pts if up > 0 else pts[::-1], c)
    ob.to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    return m


def shop(m, axis, fixed, out, a, z, s, size=1.1, c="frame"):
    """Number of the shop on a painted field."""
    return text(m, s, axis, fixed + out * 0.07, out, a, z, size, c)


@model
def raw_yard():
    m = Model("raw_yard")
    m.slab(54, 37, "slabd")
    X, Y, W, D, H = 0.5, 3.4, 50, 21, 9.6
    m.main = (X, Y, W, D)
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    # crane trestle: two rows of concrete columns with runway girders, the crane serves the whole yard
    n = 8
    for s in (-1, 1):
        yy = Y + s * (D / 2 - 0.6)
        for i in range(n + 1):
            x = x0 + 0.6 + i * (W - 1.2) / n
            m.box(x, yy, 0.1, 1.3, 1.1, 0.5, "concd").box(x, yy, 0.6, 0.62, 0.72, H - 0.6, "conc").box(x, yy - s * 0.35, H - 0.7, 0.62, 1.5, 0.5, "conc", bottom=True)
            if i < n:
                m.tube((x, yy + s * 0.2, 1.2), (x + (W - 1.2) / n, yy + s * 0.2, H - 1.0), 0.07, "rust", seg=5) if i in (0, 3, 7) else None
        m.box(X, yy - s * 0.42, H - 0.2, W, 0.5, 0.9, "concl", bottom=True, step=5).box(X, yy - s * 0.42, H + 0.7, W, 0.12, 0.14, "steel")
        m.rail([(x0, yy + s * 0.1, H + 0.7), (x1, yy + s * 0.1, H + 0.7)], 1.0, "steel")
    crane(m, "crane_a", -8, Y, D, H + 1.2, tag="16 t", run=[-13, 26], load="beam", low=3.0)
    m.part("body")
    m.ladder(x0 + 0.6, y0 + 0.2, 0.3, H + 0.7, 0, -1)
    for x, y, a in ((-14, -4, 0), (4, -0.8, 30), (14, 8.4, 180), (-8, -10.2, 170)):
        m.note("work", x, y, 0.15, a)
    # the places for what the suppliers bring
    for y in (11.4, 6.0):
        slots(m, -12.4, y, 12, "any", 1.75, high=2)
    for i in range(4):
        for j in range(2):
            coil(m, -23 + i * 2.1, 8.2 + j * 2.6, 0.9, 1.7)
    ibeams(m, 17.4, 11.6, 10, 3, 6, 90)
    plates(m, 16.6, 7.4, 8, 3.0, 5)
    plates(m, 16.6, 3.0, 8, 3.0, 3)
    scrap_bins(m, -18.6, 1.0, 3, 3.6, 5.0)
    bar_store(m, 16.6, -1.4, 11, 0, 4)
    # lorries and wagons are unloaded in this lane under the crane
    for yy in (-5.9, -2.3):
        m.mark(-12, yy, 9, yy, 0.17, "yellow", 0.16)
    lane(m, [(-12, -4.1), (9, -4.1)], "frame")
    text_row(m, -10, -4.6, 3, 7.2)
    # weighbridge and the house of the yard master, with the store behind it
    block(m, 20.2, -13.0, 12, 8, 3.8, "brickw", 1, "nwe", 2.6, units=2)
    wins(m, "x", -17.0, -1, 17.6, 25.8, 1.3, 1.6, 3, 1.5)
    entrance(m, "x", -17.0, -1, 15.6, 1.1, 2.1)
    scales(m, 7.6, -14.6, 9.0)
    text(m, "СКЛАД 1", "x", -17.0, -1, 21.8, 3.1, 0.42, "framed")
    for i in range(3):
        m.pallet(-25 + i * 1.8, -14.8, 0.15, "ibc" if i % 2 else "sacks")
    kiosk(m, -17.0, -15.6, 0, "1")
    fire_post(m, -13.2, -16.6)
    # second runway on the store
    pad(m, "store", -22.2, -10.2, 6.6, 3.4)
    m.part("refit_store")
    for i in range(3):
        rack(m, -22.2, -11.4 + i * 1.2, 6.2, 3, 1.5, 1.0, 0, "steel rust grey", 0.9)
    lean_to(m, -22.2, -10.2, 7.2, 4.4, 5.2, open_=True)
    m.part("body")
    for x, y in ((-26, -17.4), (26, -17.4), (-26, 17.4), (26, 17.4)):
        mast(m, x, y, 12)
    return m


@model
def machine_shop():
    m = Model("machine_shop")
    m.slab(54, 32)
    X, Y, W, D, H = 5.5, 3.5, 42, 22, 8.4
    walls(m, X, Y, W, D, H, "brick", [("s", 11.36, 5), ("s", -6.2, 5)])
    m.brickwork = None
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    m.sawtooth(X, Y, H + 0.15, W, D, 3.4, 7, "felt", "brick")
    pilasters(m, "x", y0, -1, x0 + 0.5, x1 - 0.5, 7, 1.35, H - 1.9, "brick")
    pilasters(m, "x", y1, 1, x0 + 0.5, x1 - 0.5, 7, 1.35, H - 1.9, "brick")
    arches(m, "x", y0, -1, x0 + 0.5, x1 - 0.5, 2.2, 5.2, 14, 2.1, skip=(2, 3, 8, 9))
    arches(m, "x", y1, 1, x0 + 0.5, x1 - 0.5, 2.2, 5.2, 14, 2.1)
    arches(m, "y", x1, 1, y0 + 0.6, y1 - 0.6, 2.2, 5.2, 7, 2.1)
    for x, sign in ((-6.2, "STEEL IN"), (11.36, "PARTS OUT")):
        annex_gate(m, "x", y0, -1, x, 5, 5.0)
        loading(m, "x", y0, -1, x - 2.9, x + 2.9, 1, sign, 4.4, 6.1)
    shop(m, "x", y0, -1, 2.6, 7.62, "ЦЕХ 1", 0.5)
    ventilation(m, "y", x1, 1, y0 + 1.5, y1 - 1.5, 8.0, 5)
    cables(m, "x", y0, -1, -3, 8.2, 1.75)
    frame(m, X, Y, W, D, 7.8, 6)
    # two lines side by side: bars are sawn, milled, turned and washed, the parts leave in boxes
    for y in (-0.4, 6.2):
        process(m, -10.0, 21.2, y, "steel", "item_steel", [("saw", 2.8, "wip_billet", {"c": "maching"}), ("mill", 3.4, "", {"c": "maching"}),
                ("mill", 3.4, "wip_turned", {"c": "machineb"}), ("wash", 3.0, "item_parts", {"c": "machinew"})], size=0.8)
    walkway(m, x0 + 1.4, 2.9, x1 - 1.4, 2.9, 1.0)
    slots(m, -13.4, 12.6, 6, "in", 1.6)
    slots(m, 9.0, 12.6, 9, "out", 1.6, high=2)
    for i in range(3):
        lathe(m, -1.0 + i * 3.6, 12.8, 0, 3.0, 0.12)
    m.cabinet(25.2, 12.4, 0.15, 1.1, -90)
    crane(m, "crane_a", -4, Y, D, 7.8, tag="5 t", run=[0, 0])
    m.part("body")
    # offices, changing rooms and the tool store: three floors across the end of the hall
    block(m, -21.0, -2.6, 10, 18, 11.6, "renderp", 3, "swe", 2.9, 1.5, 1.8, units=3, band="concl", skip={"s": [1]})
    pilasters(m, "x", -11.6, -1, -25.8, -16.2, 3, 0.9, 10.6, "concl", w=0.4, d=0.14)
    crown(m, -21.0, -2.6, 10, 18, 11.5, sides="sw")
    entrance(m, "x", -11.6, -1, -21.0, 1.8, 2.3, 0.6)
    steps(m, "x", -11.6, -1, -21.0, 3.4, 3)
    canopy(m, "x", -11.6, -1, -21.0, 3.6, 2.0, 3.6)
    kiosk(m, -24.5, -14.0, 0, "2")
    # compressor house, the numerically controlled machines get the floor above it
    block(m, -20.8, 11.0, 9.8, 8.4, 4.4, "brickw", 1, "nw", 2.8, units=0)
    air_tanks(m, -14.2, -9.3, 2)
    bar_store(m, -11.8, -14.2, 7.0, 0, 3)   # what the saws cut
    lane(m, [(-6.2, -15.6), (-6.2, -8.2)])
    lane(m, [(11.36, -8.2), (11.36, -15.6)])
    scrap_bins(m, 18.4, -13.9, 2, 2.7, 3.2)   # chips go back to the foundry
    fire_post(m, 3.0, -7.9)
    m.part("refit_line")
    m.box(-20.8, 11.0, 5.1, 9.6, 8.2, 3.6, "panelb", bottom=True)
    ribbon(m, "x", 15.1, 1, -25.2, -16.4, 5.9, 1.9, 3.0)
    ribbon(m, "y", -25.6, -1, 7.2, 14.8, 5.9, 1.9, 3.0)
    m.rooftop(-20.8, 11.0, 8.7, 9.7, 8.3, 2)
    trestle(m, [(-18.2, 8.2), (-18.2, 9.6)], 8.8, ((0.0, 0.3, "galv"),))
    m.part("body")
    pad(m, "care", 24.2, -12.6, 4.2, 5.2)
    m.part("refit_care")
    for dy in (-1.1, 1.2):
        cyclone(m, 24.2, -12.6 + dy, 0.95, 6.4, "machineb")
    duct(m, [(24.2, -13.7, 7.4), (24.2, -13.7, 8.4), (24.2, -7.2, 8.4), (24.2, -7.2, 7.4)], 0.4)
    duct(m, [(24.2, -11.4, 7.4), (24.2, -11.4, 8.4)], 0.34)
    m.part("body")
    pad(m, "store", 1.6, -14.2, 7.0, 2.8)
    m.part("refit_store")
    for k in range(2):
        rack(m, 1.6, -14.7 + k * 1.2, 6.6, 3, 1.3, 0.9, 0, "steel rust steell", 1.0)
    lean_to(m, 1.6, -14.2, 7.4, 3.2, 4.6, open_=True)
    m.part("lv2")
    for i in range(4):
        deflector(m, x0 + 4 + i * 11, Y + 6, H + 1.4, 0.55, 2.6)
    m.part("lv3")
    for i in range(4):
        deflector(m, x0 + 4 + i * 11, Y - 5, H + 1.4, 0.55, 2.6)
    m.part("body")
    return m


@model
def foundry():
    m = Model("foundry")
    m.slab(70, 45, "slabd")
    X, W, y0, ya, y1 = -5.0, 48, -13.0, -7.0, 14.0
    x0, x1 = X - W / 2, X + W / 2
    LOW, HIGH = 7.4, 14.2
    walls(m, X, (y0 + y1) / 2, W, y1 - y0, LOW, "brick", [("s", -17.25, 5.2), ("s", 6.25, 5.2)])
    m.brickwork = None
    nave(m, X, W, y0, y1, ya, y1, LOW, HIGH, 3.2, "brick", "roofl", "felt", 3.6)
    lantern(m, X, (ya + y1) / 2, 0.15 + HIGH + 2.5, 38, 5.0, 2.6, c="rust")
    pilasters(m, "x", y0, -1, x0 + 0.5, x1 - 0.5, 8, 1.35, LOW - 1.9, "brick")
    arches(m, "x", y0, -1, x0 + 0.5, x1 - 0.5, 2.0, 4.6, 16, 2.1, skip=(3, 4, 11, 12))
    pilasters(m, "x", y1, 1, x0 + 0.5, x1 - 0.5, 8, 1.35, HIGH - 2.0, "brick")
    arches(m, "x", y1, 1, x0 + 0.5, x1 - 0.5, 2.2, 6.6, 8, 3.6)
    for s, xx in ((-1, x0), (1, x1)):
        if s < 0:
            arches(m, "y", xx, s, ya + 1, y1 - 1, 2.2, 8.4, 4, 3.4)
        m.part("shell").tube((xx - 0.05 * s, (ya + y1) / 2, HIGH + 1.6), (xx + 0.1 * s, (ya + y1) / 2, HIGH + 1.6), 1.1, "ledge", seg=20)
        m.tube((xx, (ya + y1) / 2, HIGH + 1.6), (xx + 0.14 * s, (ya + y1) / 2, HIGH + 1.6), 0.9, "black", seg=20)
    for x, sign in ((-17.25, "STEEL IN"), (6.25, "CASTINGS OUT")):
        annex_gate(m, "x", y0, -1, x, 5.2, 5.0, c="rust")
        loading(m, "x", y0, -1, x - 2.9, x + 2.9, 1, sign, 4.6, 6.0)
    shop(m, "x", y0, -1, X, 6.65, "ЦЕХ 3", 0.6)
    arches(m, "y", x1, 1, ya + 0.6, 1.2, 2.2, 8.4, 2, 3.2)
    wins(m, "y", x1, 1, 2.2, y1 - 0.8, 11.6, 1.9, 4, 2.3, "brickd")
    for i in range(5):   # roof fans over the cleaning benches
        fan(m, x0 + 4.5 + i * 9.7, -10.0, LOW + 0.85, 0, 1.15, 2.2, "rust")
    for x in (-18, -9.6):   # flues from the furnaces over the roof to the chimneys
        m.pipe([(x, 7.6, HIGH + 1.6), (x, 7.6, HIGH + 5.6), (x, 17.8, HIGH + 5.6)], 0.95, "rust", 14, flange=2.6)
    m.part("body")
    wall_pipes(m, "y", x1, 1, -12.6, -7.4, 3.2)
    frame(m, X, (ya + y1) / 2, W, y1 - ya, 13.2, 6.6)
    m.part("inside")
    # steel is charged into the furnaces from the line behind them, the ladle carries the melt to the mould line
    for x in (-18, -9.6):
        furnace(m, x, 7.6, 1.25)
    infeed(m, -13.8, 2.0, 90, "steel")
    m.box(-13.8, 7.4, 0.15, 2.2, 4.2, 2.4, "rust").box(-13.8, 7.4, 2.55, 7.4, 1.0, 0.5, "steel", bottom=True)   # scales and chute to both
    # moulds are pressed from sand, poured, cooled, knocked out, and the castings cleaned
    o = m.push(0, -2.6, 0)
    rollers(m, -19.0, 0, 9.2, 0, 1.5)
    cell(m, -18.4, 0, 0, 4.4, 3.0, 2.6, "maching", "press", ow=2.0, oh=2.0, ends=(0, 1))
    cell(m, -4.6, 0, 0, 7.2, 2.6, 2.4, "rust", "heat", ow=1.9, oh=1.95)
    cell(m, 2.8, 0, 0, 3.4, 2.8, 2.5, "rust", "mill", ow=1.9, oh=1.95)
    for k in range(2):
        for q in (-1, 1):
            bench(m, 5.9 + k * 2.6, q * 1.35, 0 if q < 0 else 180, 2.4)
    cell(m, 11.4, 0, 0, 2.6, 2.4, 2.3, "maching", "pack", ow=1.6, oh=1.9, work=False)
    m.pop(o)
    outfeed(m, 11.4, -2.6, 0)
    flow(m, [(-18.4, -2.6), (11.4, -2.6)], [("wip_flask", 8.2), ("item_mould", 21.2), ("wip_cast", 25.6), ("item_castings",)], 2.6, 1.0, pour=8.2)
    for k in (-1, 1):   # the pouring place
        m.box(-10.2, -2.6 + k * 1.6, 0.15, 3.0, 0.9, 0.9, "concd", top="grilled")
    m.note("spark", -10.2, -2.6, 1.9, c="melt").note("work", -11.6, -5.0, 0.15).note("work", -8.8, -5.0, 0.15)
    for k in range(3):   # sand plant, a closed chute leads to the mould press
        m.cyl(-25.6 + k * 2.9, 12.0, 2.4, 0.25, 1.6, "steell", r2=1.2, seg=18).cyl(-25.6 + k * 2.9, 12.0, 4.0, 1.2, 4.0, "steell", seg=18)
    duct(m, [(-25.6, 12.0, 2.6), (-25.6, 8, 5.0), (-25.6, -2.6, 4.6), (-19.4, -2.6, 3.4), (-19.4, -2.6, 2.6)], 0.3)
    for k in range(4):
        m.box(0.6 + k * 2.6, 6.6, 0.15, 2.0, 2.0, 0.9, "rust").box(0.6 + k * 2.6, 6.6, 1.05, 2.04, 2.04, 0.12, "steel")
    slots(m, -4.4, 12.6, 4, "in", 1.6)
    slots(m, 3.0, 12.6, 8, "out", 1.6, high=2)
    oven(m, 15.6, 6.5, 0, 4, 5.0, 3.4, "rust")
    m.cabinet(-27.8, 4, 0.15, 1.2, 90).cabinet(-27.8, 6, 0.15, 1.2, 90)
    hoist(m, "a", -12, (ya + y1) / 2, y1 - ya, 13.2, [-18, -9], tag="25 t", load="ladle", stops=[[-18, 3.9, 5.2], [-10.2, -2.6, 3.6], [-9.6, 3.9, 5.2], [-10.2, -2.6, 3.6]])
    crane(m, "crane_b", 9, (ya + y1) / 2, y1 - ya, 13.2, tag="10 t", run=[0, 0])
    m.part("body")
    for x in (-18, -9.6):
        brickstack(m, x, 18.8, 1.75, 38, smoke=5.0)
        m.tube((x, 17.6, 10.6), (x, 13.6, 10.6), 0.9, "rust", seg=18)
    for i in range(3):   # sand and coke bunkers
        x = 2.4 + i * 5.2
        for a in range(4):
            t = math.pi / 4 + a * math.pi / 2
            m.box(x + math.cos(t) * 1.9, 18.6 + math.sin(t) * 1.9, 0.1, 0.4, 0.4, 5.6, "conc")
        m.cyl(x, 18.6, 2.6, 0.3, 2.8, "concl", r2=2.1, seg=20).cyl(x, 18.6, 5.4, 2.1, 6.0, "concl", seg=22).cyl(x, 18.6, 11.4, 2.25, 0.3, "conc", seg=22)
    m.box(7.6, 18.6, 11.8, 15.4, 2.4, 2.5, "siding", bottom=True)   # gallery over the bunkers
    wins(m, "x", 19.8, 1, 0.4, 14.8, 12.6, 1.0, 5, 1.6, "framed")
    m.box(7.6, 18.6, 14.3, 15.9, 2.9, 0.14, "galv", bottom=True)
    belt(m, (28.0, 18.6, 1.2), (15.0, 18.6, 11.9), 2.0, 2.3, legs=2)
    wet_cooler(m, -26.0, 19.0, 0, 3)   # water for the furnace coils
    m.pipe([(-21.6, 18.0, 0.8), (-21.0, 18.0, 0.8), (-21.0, 15.0, 0.8), (-21.0, 13.9, 2.4)], 0.2, "maching", 8)
    m.box(29.6, 18.4, 0.1, 5.6, 5.4, 3.4, "brickw").rooftop(29.6, 18.4, 3.5, 5.7, 5.5, 1)
    # laboratory and offices
    block(m, 26.6, 7.6, 14.6, 11.6, 10.8, "brickw", 3, "se", 2.9, 1.5, 1.8, units=4, band="brick", skip={"s": [1]})
    entrance(m, "x", 1.8, -1, 24.4, 1.8, 2.3, 0.45)
    steps(m, "x", 1.8, -1, 24.4, 3.2, 2)
    canopy(m, "x", 1.8, -1, 24.4, 3.4, 1.8, 3.4)
    # scrap yard
    scrap_bins(m, 28.2, -17.2, 3, 3.5, 5.6)
    gantry(m, "body", 28.2, -21.0, -12.4, 7.2, 3.4, tag="5 t", run=[0, 0])
    m.notes.pop()   # it stands in the open and never moves
    kiosk(m, -25.4, -20.2, 0, "3")
    lane(m, [(-17.25, -21.8), (-17.25, -14.4)])
    lane(m, [(6.25, -14.4), (6.25, -21.8)])
    fire_post(m, -5, -13.6)
    # modernisations: arc furnace house, gas cleaning, yard for castings
    pad(m, "line", 27.6, -5.8, 12.4, 8.6)
    m.part("refit_line")
    m.box(27.6, -5.8, 0.5, 12, 8.2, 11.6, "paneld", step=5)
    ribbon(m, "x", -9.9, -1, 22.4, 32.8, 6.0, 3.4, 3.4)
    ribbon(m, "y", 33.6, 1, -9.2, -2.4, 6.0, 3.4, 3.4)
    gates(m, "x", -9.9, 25, 4, 4.4, "rust", z=0.5)
    m.rooftop(27.6, -5.8, 12.1, 12.1, 8.3, 2)
    transformer(m, 29.2, -8.0, 12.2)
    duct(m, [(22.4, -5, 10), (20.2, -5, 10), (18.8, -5, 10)], 0.7)
    m.part("body")
    pad(m, "care", -32.2, 3.4, 4.6, 14)
    m.part("refit_care")
    for i in range(3):
        y = -1.0 + i * 4.4
        m.box(-32.2, y, 3.8, 3.8, 3.8, 5.4, "siding", bottom=True).hull([(-32.2 + a * w, y + b * w, zz) for a in (-1, 1) for b in (-1, 1) for w, zz in ((1.9, 3.8), (0.3, 1.4))], "siding")
        for a in (-1, 1):
            for b in (-1, 1):
                m.box(-32.2 + a * 1.75, y + b * 1.75, 0.5, 0.2, 0.2, 3.4, "steel")
        m.ladder(-34.2, y, 0.6, 9.2, -1, 0)
    duct(m, [(-32.2, -2.4, 9.9), (-32.2, 12, 9.9), (-32.2, 18.8, 9.9), (-19.8, 18.8, 9.9)], 0.8)
    m.part("body")
    pad(m, "store", -31.8, -15.4, 5.4, 10.0)
    m.part("refit_store")
    for i in range(3):
        for k in range(3):
            m.box(-31.8, -18.6 + i * 3.1, 0.55 + k * 1.0, 4.0, 2.4, 0.9, ("rust", "steel", "rust")[(i + k) % 3])
    m.cyl(-33.6, -11.2, 0.5, 0.3, 7.0, "yellow", seg=12).box(-31.4, -13.0, 7.2, 0.4, 6.4, 0.4, "yellow", bottom=True)
    m.part("lv2")
    row(m, deflector, x0 + 5, 9.4, x1 - 5, 9.4, 5, HIGH + 1.6, 0.6, 2.6)
    m.part("lv3")
    row(m, deflector, x0 + 5, -2.6, x1 - 5, -2.6, 5, HIGH + 1.6, 0.6, 2.6)
    m.part("body")
    for x in (-24, 20):
        mast(m, x, -21.4, 13)
    return m
