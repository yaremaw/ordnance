"""Vehicle assembly, warehouse, lorry depot and power station. See works.py."""
import math

from buildings import tank_v, text, transformer, tree
from halls import mast, plates
from interior import (bench, cabin, cell, crane, duct, frame, gatepart, hoist, infeed, magazine, robot, rollers, shelves, slots,
                      turbine_set, walkway, walls)
from kit import Model
from plant_kit import (air_tanks, annex_gate, bar_store, cables, fan, fire_post, gatehouse, jib, kiosk, lane, loading)
from stroy import (arches, block, canopy, chimney, cooling_tower, deflector, entrance, gates, lantern, lean_to, pad, pilasters,
                   ribbon, row, shells, slate, steps, wins)
from works import model, shop
from works_arms import flat


@model
def vehicle_assembly():
    """One wide hall. The main line runs to the east door: hulls are welded in a closed cell, get wheels and tracks from a
    magazine, the engine and the turret by crane, are painted, and leave through the door and the gate on their own."""
    m = Model("vehicle_assembly")
    m.slab(113, 56)
    X, Y, W, D, H = -6.0, 5.0, 92, 38, 13.4
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    doors = (-35, -21, 8, 32)
    walls(m, X, Y, W, D, H, "panel", [("s", d, 6) for d in doors] + [("e", -3.0, 8)])
    n = 10
    st = W / n
    shells(m, x0, x1, y0, y1, H + 0.15, n, 3.0, "roofl")
    m.part("shell").box(X, Y, H - 0.9, W + 0.5, D + 0.5, 1.0, "concl", bottom=True, step=6)
    for yy, o in ((y0, -1), (y1, 1)):
        pilasters(m, "x", yy, o, x0 + 0.4, x1 - 0.4, n, 1.35, H - 2.2, "concl", w=0.8, d=0.4,
                  skip=tuple(i for i in range(n + 1) if o < 0 and any(abs(x0 + 0.4 + (W - 0.8) / n * i - d) < 3.9 for d in doors)))
    for i in range(n):
        a = x0 + st * (i + 0.5)
        ribbon(m, "x", y1, 1, a - 4.0, a + 4.0, 2.4, 4.6, 4)
        ribbon(m, "x", y1, 1, a - 4.0, a + 4.0, 8.2, 3.0, 4)
        ribbon(m, "x", y0, -1, a - 4.0, a + 4.0, 8.6, 2.6, 4)
    for a, b in ((x0 + 0.8, -39.0), (-31.0, -25.0), (-17.0, 4.0), (12.0, 28.0)):
        ribbon(m, "x", y0, -1, a, b, 2.4, 3.6, 5)
    for z, h in ((2.4, 4.6), (8.2, 3.0)):
        ribbon(m, "y", x0, -1, y0 + 1, y1 - 1, z, h, 5)
    for d, sign in zip(doors, ("HULL PLATE", "ENGINES", "TURRET CASTINGS", "PAINT")):
        annex_gate(m, "x", y0, -1, d, 6, 6.0)
        loading(m, "x", y0, -1, d - 3.4, d + 3.4, 1, sign, 4.4, 7.3)
    shop(m, "x", y0, -1, -6.5, 6.65, "ЦЕХ 8", 1.0, "framed")
    frame(m, X, Y, W, D, 12.6, 7.6)
    LY = -3.0
    s0, s1, s2, s3, s4 = at = [-42.0, -28.0, -14.0, 0.0, 16.0]
    for q in (-1, 1):
        m.box(-1.5, LY + q * 1.5, 0.15, 80, 0.14, 0.05, "steel").mark(x0 + 10, LY + q * 2.7, x1 - 1, LY + q * 2.7, 0.2)
    cell(m, s0, LY, 0, 9.0, 5.0, 5.4, "machineb", "heat", ow=4.0, oh=4.6, z0=0.05, ends=(0, 1), work=False)
    text(m, "HULLS", "x", LY - 2.53, -1, s0, 3.9, 0.7, "frame")
    infeed(m, s0, LY + 2.5 + 3.13, -90, "castings")
    for k in (-2.4, 2.4):
        m.note("work", s0 + k, LY - 3.4, 0.15).note("spark", s0 + 4.6, LY + k * 0.3, 1.0, c="weld")
    for k, q in (("l", -1), ("r", 1)):
        magazine(m, k, s1, LY, q, 8.4, 3.3, "parts" if q > 0 else None)
    m.box(s1 - 3.6, LY, 4.6, 0.9, 11.6, 0.8, "maching", bottom=True)   # the bridge that feeds the far magazine
    for q in (-1, 1):
        m.box(s1 - 3.6, LY + q * 5.3, 2.6, 0.9, 1.0, 2.0, "maching")
    m.note("work", s1 - 4.9, LY - 2.6, 0.15, -30).note("work", s1 + 4.9, LY - 2.6, 0.15, 30)
    for x, names in ((s2, "ab"), (s3, "cd")):   # platforms beside the two crane stations
        for q in (-1, 1):
            yy = LY + q * 3.3
            m.box(x - 0.6, yy, 1.25, 6.4, 1.2, 0.1, "grilled", bottom=True).rail([(x - 3.8, yy + q * 0.55, 1.35), (x + 2.6, yy + q * 0.55, 1.35)], 1.0, "yellow")
            for a in (-3.0, 0, 3.0):
                for b_ in (-0.5, 0.5):
                    m.box(x - 0.6 + a, yy + b_, 0.15, 0.1, 0.1, 1.1, "steel")
            for k in range(4):
                m.box(x - 4.0 - k * 0.28, yy, 0.15, 0.28, 1.0, 1.1 - k * 0.27, "grilled")
            for dx in ((-2.2, 1.4) if q < 0 else (-0.6,)):
                m.note("work", x + dx, LY + q * 3.1, 1.35, 0 if q < 0 else 180)
        m.note("spark", x - 2.2, LY - 1.8, 1.4, c="weld")
        robot(m, names[0], x + 4.2, LY - 2.9, 180, 1.2)
    cell(m, s3 - 5.6, LY - 5.7, 0, 2.0, 2.4, 2.2, "grey", "test", ends=(1, 0), work=False)   # cabinets for the electronics
    infeed(m, s3 - 9.7, LY - 5.7, 0, "electronics", "signal")
    m.pipe([(s3 - 5.6, LY - 5.0, 2.3), (s3 - 5.6, LY - 5.0, 3.2), (s3 - 3.8, LY - 3.8, 3.2), (s3 - 3.8, LY - 3.8, 2.3)], 0.08, "black", 6)
    cell(m, 17.9, LY, 0, 13.0, 5.4, 5.9, "machinew", "wash", ow=4.2, oh=5.4, z0=0.05, work=False)
    text(m, "PAINT", "x", LY - 2.73, -1, 17.9, 4.4, 0.9, "signal")
    m.note("work", 10.3, LY - 3.4, 0.15, -40).note("work", 25.9, LY - 3.4, 0.15, 40)
    for x in (14.5, 21.5):
        duct(m, [(x, LY + 0.6, 6.0), (x, LY + 0.6, 10.6), (x, y1 - 0.7, 10.6)], 0.5)
    # the light tunnel: every vehicle is looked over before it leaves
    for x in (28.6, 31.2, 33.8):
        for q in (-1, 1):
            m.box(x, LY + q * 2.7, 0.15, 0.2, 0.2, 4.2, "frame").lampbox(x, LY + q * 2.52, 2.4, 0.12, 0.08, 2.6)
        m.box(x, LY, 4.3, 0.24, 5.7, 0.2, "frame", bottom=True).lampbox(x, LY, 4.2, 0.12, 4.0, 0.08)
    m.note("work", 30.0, LY - 3.6, 0.15).note("work", 33.4, LY + 3.6, 0.15, 180)
    # north side: engines are prepared in one cell, turrets and guns in the long one. Both come out on rails under the crane
    infeed(m, -26.4, 9.6, 0, "engine")
    cell(m, -21.75, 9.6, 0, 3.0, 2.3, 2.5, "smooth", "test", work=False)
    rollers(m, -20.4, 9.6, -17.2, 9.6, 1.2)
    m.note("work", -18.6, 8.0, 0.15).note("work", -21.4, 7.8, 0.15)
    infeed(m, -8.2, 12.6, 0, "castings")
    cell(m, 0.8, 12.6, 0, 11.7, 4.4, 4.9, "machineb", "mill", ow=3.7, oh=4.5, z0=0.08, work=False)
    text(m, "TURRETS", "x", 12.6 - 2.23, -1, 0.8, 3.6, 0.7, "frame")
    for q in (-1, 1):
        m.box(12.6, 12.6 + q * 1.0, 0.15, 12.0, 0.14, 0.05, "steel")
    for dx in (-2.8, 2.6):
        m.note("work", dx, 9.2, 0.15)
    m.note("work", 10.2, 9.6, 0.15, 200).note("work", 14.6, 9.6, 0.15, 160)
    m.note("assembly", 0, 0, 0.2, at=at, line=-LY, out=x1, slide=3.3, paint=4,
           engine={"st": 2, "from": [-22.0, -9.6], "to": [-18.0, -9.6], "y": 0.89, "hoist": "a"},
           turret={"st": 3, "from": [-2.2, -12.6], "to": [9.5, -12.6], "y": 0.72, "hoist": "b"})
    slots(m, -49.6, 21.6, 18, "in", 1.5)
    for i in range(5):
        bench(m, 18.4 + i * 3.4, 22.2, 0, 2.8)
    plates(m, 34.6, 8.0, 5, 3, 5)
    plates(m, 34.6, 12.4, 5, 3, 3)
    cabin(m, 36.6, 18.2, 4, 3.4)
    walkway(m, x0 + 1.6, 4.6, x1 - 1.6, 4.6, 1.2)
    hoist(m, "a", -18, Y, D, 12.6, [-16, 2], tag="32 t")
    hoist(m, "b", 9.5, Y, D, 12.6, [4, 22], tag="32 t")
    m.part("body")
    # works office beside the hall
    block(m, 49.3, 14.4, 12.4, 19.0, 14.0, "panelb", 4, "snew", 3.0, 2.4, 1.8, units=3, style="ribbon", skip={"s": [1], "w": [0, 1, 2, 3, 4, 5, 6, 7]})
    entrance(m, "x", 4.9, -1, 51.6, 1.9, 2.3, 0.45, "framed")
    steps(m, "x", 4.9, -1, 51.6, 3.4, 2, top=0.9)
    canopy(m, "x", 4.9, -1, 51.6, 3.8, 1.5, 3.3, posts=False)
    m.box(41.6, 17.0, 6.0, 3.2, 2.6, 0.3, "conc", bottom=True).box(41.6, 17.0, 8.8, 3.2, 2.8, 0.25, "conc", bottom=True)   # bridge from the office into the hall
    for s in (-1, 1):
        m.pane("x", 17.0 + s * 1.25, s, 41.6, 6.3, 3.0, 2.5, 0.0, 4 * 16 + 2)
    # the yard in front: plate arrives on the left, what the hall needs for air and power stands between the doors
    bar_store(m, -45.4, -21.2, 10.5, 0, 4)
    plates(m, -46.8, -17.0, 6, 2.8, 8)
    jib(m, -40.2, -18.6, 6.4, 5.4, 180, tag="3 t")
    kiosk(m, -28.6, -17.4, 0, "9")
    air_tanks(m, -28.4, -21.6, 3)
    cables(m, "x", y0, -1, -17, 4, 1.8)
    for x in (-14, -6, 2):
        fan(m, x, y0 - 1.0, 0.15, 180, 1.0, 8.2)
    for d in doors:
        lane(m, [(d, -26.8), (d, -18.8)])
    fire_post(m, -10, -14.6)
    fire_post(m, 20, -14.6)
    for x in (-52.5, -14, 24.4, 41.5):
        mast(m, x, -26.8, 12)
    # the way out: from the door over the yard to the gate in the front
    m.part("shell")
    for q in (-1, 1):
        m.wbox("y", x1, 1, -3.0 + q * 4.1, -0.02, 0.15, 0.22, 0.2, 7.5, "framed")
    m.wbox("y", x1, 1, -3.0, -0.02, 7.55, 8.5, 0.5, 0.5, "framed")
    m.part("body")
    gatepart(m, "out", "y", x1, -3.0, 8, 7.4)
    m.part("body")
    for q in (-2.4, 2.4):
        m.mark(48.5 + q, -27.6, 48.5 + q, -9.0 if q < 0 else -4.0, c="frame", w=0.14)
    m.mark(42.2, -0.6, 45, -0.6, c="frame", w=0.14)
    for q in (-2.8, 2.8):
        m.cyl(48.5 + q, -27.0, 0.15, 0.12, 1.1, "yellow", seg=8)
    gatehouse(m, 54.2, -23.0, 0)
    # modernisations
    pad(m, "line", -6.4, -22.2, 13.0, 7.0)
    m.part("refit_line")
    m.box(-6.4, -22.2, 0.5, 12.4, 6.4, 6.4, "panel", step=4)
    ribbon(m, "x", -25.4, -1, -12.2, -0.6, 3.2, 2.6, 4)
    flat(m, -6.4, -22.2, 6.9, 12.5, 6.5)
    gates(m, "x", -25.4, -10.2, 3, 2.6, "maching", z=0.5, lamp=False)
    m.box(-6.4, -16.4, 4.4, 2.4, 5.2, 2.2, "siding", bottom=True)
    for k in (-10, -6.4, -2.8):
        deflector(m, k, -22.2, 7.1, 0.5, 1.6)
    pad(m, "store", 19.6, -22.6, 13.0, 6.0)
    m.part("refit_store")
    for k in range(3):   # castings in frames
        for i in range(4):
            o = m.push(14.8 + i * 3.2, -23.0, 0.52 + k * 1.35)
            for a in (-1.3, 1.3):
                for b in (-1.6, 1.6):
                    m.box(a, b, 0, 0.12, 0.12, 1.3, "machineb")
            m.box(0, 0, 0, 2.7, 3.3, 0.12, "machineb").cbox(0, 0, 0.14, 2.1, 2.7, 0.9, "rust", 0.14)
            m.pop(o)
    lean_to(m, 19.6, -22.6, 13.2, 6.0, 5.0, open_=True)
    m.part("lv2")
    row(m, deflector, x0, y1 - 3, x1, y1 - 3, n, H + 2.9, 0.6, 1.6)
    m.part("lv3")
    row(m, deflector, x0, y0 + 5, x1, y0 + 5, n, H + 2.9, 0.6, 1.6)
    m.part("body")
    return m


@model
def warehouse():
    m = Model("warehouse")
    m.slab(64, 40)
    X, Y, W, D, H = 0.0, 4.6, 58, 27, 9.6
    k = 9
    st = (W - 2) / k
    docks = [X - W / 2 + 1 + st * (i + 0.5) for i in range(k)]
    walls(m, X, Y, W, D, H, "panelb", [("s", d, 3.8) for d in docks])
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    flat(m, X, Y, H + 0.15, W, D)
    for i in range(4):
        lantern(m, x0 + 8 + i * 14, Y, H + 0.3, 21, 4.4, 1.9, along="y", c="concl")
    m.part("shell")
    for i in range(k + 1):
        a = x0 + 1 + st * i
        for yy, o in ((y0, -1), (y1, 1)):
            m.wbox("x", yy, o, a, 0, 1.35, 0.5, 0.34, H - 1.35, "concl")
    ribbon(m, "x", y0, -1, x0 + 1.4, x1 - 1.4, 7.2, 1.6, st)
    ribbon(m, "x", y1, 1, x0 + 1.4, x1 - 1.4, 7.2, 1.6, st)
    for s in (-1, 1):
        ribbon(m, "y", X + s * W / 2, s, y0 + 1, y1 - 1, 7.2, 1.6, 5)
        for j in range(4):
            m.wbox("y", X + s * W / 2, s, y0 + D * (j + 0.5) / 4, 0, 1.35, 0.5, 0.3, H - 1.35, "concl")
    for i, d in enumerate(docks):   # the forklifts drive through to the bays
        gates(m, "x", y0, d, 3.7, 3.7, "maching", lamp=False)
    loading(m, "x", y0, -1, x0 + 1, x1 - 1, k, "CENTRAL STORE", 5.0, 5.2)
    shop(m, "x", y0, -1, docks[1], 6.2, "СКЛАД 2", 0.62, "framed")
    frame(m, X, Y, W, D, 9.0, 7.2, rail=False, c="conc")
    # real places for what is in stock, the forklifts of the house fill and empty them
    for y, rz in ((16.8, 0), (11.1, 180), (9.8, 0), (4.1, 180), (2.8, 0)):
        shelves(m, 0.5, y, 47.6, rz=rz)
    for x, y in ((-27.4, 16.6), (27.4, 16.6), (27.4, -7.4)):   # out of the aisles of the forklifts
        m.note("work", x, y, 0.15)
    walkway(m, x0 + 1.6, -3.4, x1 - 1.6, -3.4, 1.2)
    cabin(m, -26.8, -6.4, 2.8, 3.4)
    m.part("body")
    lane(m, [(x0 + 1, -15.2), (x1 - 1, -15.2)], "frame")
    fire_post(m, -30.4, -6.0, 90)
    for x in (-31, 31):
        mast(m, x, -18.8, 10)
    # modernisations
    pad(m, "store", 0.0, 19.0, 40.0, 1.5)
    m.part("refit_store")
    for i in range(10):   # high steel racks behind the hall
        x = -18 + i * 4
        for j in range(3):
            m.box(x, 19.0, 0.52 + j * 1.7, 3.5, 1.0, 0.1, "orange", bottom=True).cbox(x - 0.85, 19.0, 0.62 + j * 1.7, 1.2, 0.9, 1.0, ("wood", "machineb", "maching")[(i + j) % 3], 0.04).cbox(x + 0.8, 19.0, 0.62 + j * 1.7, 1.2, 0.9, 1.1, ("maching", "wood", "warn")[(i * 2 + j) % 3], 0.04)
        for a in (-1.8, 1.8):
            for b in (-0.5, 0.5):
                m.box(x + a, 19.0 + b, 0.5, 0.1, 0.1, 5.0, "machineb")
    m.box(0, 19.0, 5.6, 40.4, 1.8, 0.1, "roofl", bottom=True, step=5)
    m.part("lv2")
    row(m, deflector, x0, y1 - 1.6, x1, y1 - 1.6, 6, H + 0.3, 0.5, 1.6)
    m.part("lv3")
    row(m, deflector, x0, y0 + 1.6, x1, y0 + 1.6, 6, H + 0.3, 0.5, 1.6)
    m.part("body")
    return m


@model
def truck_depot():
    """Open workshop bays and a yard. The lorries stand in the stalls outside, drawn by the fleet."""
    m = Model("truck_depot")
    m.slab(56, 43, "slabd")
    X, Y, W, D, H = -3.0, 11.6, 49, 16, 7.4
    x0, x1, y0, y1 = X - W / 2, X + W / 2, Y - D / 2, Y + D / 2
    k = 8
    st = W / k
    bays = [x0 + st * (i + 0.5) for i in range(k)]
    walls(m, X, Y, W, D, H, "brickw", [("s", b, 4.4) for b in bays])
    m.brickwork = None
    shells(m, x0, x1, y0, y1, H + 0.15, k, 1.9, "roofl")
    for yy, o in ((y0, -1), (y1, 1)):
        pilasters(m, "x", yy, o, x0 + 0.3, x1 - 0.3, k, 1.35, H - 1.3, "brick", w=0.7, d=0.26)
    for i, b in enumerate(bays):
        gates(m, "x", y0, b, 4.4, 4.7, "maching")
        text(m, str(i + 1), "x", y0 - 0.03, -1, b, 5.75, 0.95, "framed")
    wins(m, "x", y1, 1, x0 + 1, x1 - 1, 2.4, 2.6, k, 4.4, "framed")
    wins(m, "y", x0, -1, y0 + 0.6, y1 - 0.6, 2.4, 2.6, 4, 2.9, "framed")
    frame(m, X, Y, W, D, 6.9, 6, c="conc")
    for i, b in enumerate(bays):
        if i % 2 == 0:   # inspection pit
            m.box(b, 10.6, 0.16, 1.1, 7.4, 0.02, "black").mark(b - 0.7, 6.9, b - 0.7, 14.3, 0.19).mark(b + 0.7, 6.9, b + 0.7, 14.3, 0.19)
        else:            # lift
            for a in (-1.9, 1.9):
                m.box(b + a, 11, 0.15, 0.4, 0.5, 3.4, "warn")
        bench(m, b, 18.6, 0, 2.6)
        m.cabinet(b + 2.3, 18.6, 0.15, 0.8)
    crane(m, "crane_a", -6, Y, D, 6.9, tag="5 t", run=[0, 0])
    m.part("body")
    # the dispatcher sits in a glazed room on top and sees every gate
    block(m, 24.7, 11.0, 5.6, 13.0, 7.6, "brickw", 2, "sne", 2.6, 1.6, 1.6, units=0, roof=False, band="brick", skip={"s": [0]})
    m.box(24.7, 7.6, 7.75, 6.2, 6.8, 0.3, "concl", bottom=True).box(24.7, 14.2, 7.75, 5.9, 6.6, 0.12, "felt")
    for s in (-1, 1):
        m.pane("x", 7.6 + s * 2.9, s, 24.7, 8.1, 5.2, 2.0, 0.0, 6 * 16 + 2).pane("y", 24.7 + s * 2.6, s, 7.6, 8.1, 5.8, 2.0, 0.0, 6 * 16 + 2)
    m.box(24.7, 7.6, 10.1, 6.4, 7.0, 0.3, "concl", bottom=True).box(24.7, 7.6, 10.4, 6.2, 6.8, 0.05, "felt").cyl(26.4, 9.4, 10.4, 0.05, 5.0, "steell", 0.02, seg=5)
    m.rail([(21.9, 4.2, 7.9), (27.5, 4.2, 7.9)], 1.0, "steell").ladder(24.7, 17.62, 0.4, 7.8, 0, 1)
    entrance(m, "x", 4.5, -1, 23.2, 1.1, 2.1)
    # fuel: pumps under a roof, tanks in the ground behind a kerb
    fx, fy = -20.6, -14.4
    m.box(fx, fy, 0.1, 10.0, 2.0, 0.22, "concl")
    for x in (fx - 3.4, fx + 3.4):
        m.box(x, fy, 0.3, 0.4, 0.4, 4.4, "concl")
    for b in (-1, 1):   # folded roof
        q = [(fx - 5.8, fy, 4.7), (fx + 5.8, fy, 4.7), (fx + 5.8, fy + b * 3.4, 5.5), (fx - 5.8, fy + b * 3.4, 5.5)]
        m.quad(*(q if b > 0 else q[::-1]), "concl", step=5)
        low = [(x, y, z - 0.16) for x, y, z in q]
        m.quad(*(low[::-1] if b > 0 else low), "frame", step=5)
        m.box(fx, fy + b * 3.4, 5.3, 11.7, 0.16, 0.36, "warn", bottom=True)
    for x in (fx - 1.8, fx, fx + 1.8):
        m.cbox(x, fy, 0.32, 0.7, 0.5, 1.6, "frame", 0.06).cbox(x, fy, 1.92, 0.62, 0.44, 0.4, "warn", 0.06).box(x, fy - 0.26, 1.2, 0.5, 0.03, 0.4, "black")
        m.pipe([(x + 0.36, fy - 0.1, 1.7), (x + 0.6, fy - 0.1, 1.0), (x + 0.42, fy - 0.1, 0.8)], 0.03, "black", 5)
        m.lampbox(x, fy, 4.48, 0.9, 0.3, 0.06)
    for y in (-8.0, -5.6):
        m.tube((-26.0, y, 1.3), (-20.0, y, 1.3), 0.95, "cream", seg=18)
        for x in (-24.6, -21.4):
            m.box(x, y, 0.1, 0.4, 1.4, 0.6, "concd")
    m.pipe([(-20.2, -6.8, 0.6), (-18.4, -6.8, 0.6), (-18.4, -12.6, 0.4)], 0.08, "yellow", 6)
    # ramp to look under a lorry
    rx = -12.0
    for s in (-1.0, 1.0):
        m.box(rx + s, -8.6, 0.1, 0.8, 6.4, 1.25, "conc").hull([(rx + s + a, y, z) for a in (-0.4, 0.4) for y, z in ((-11.8, 0.1), (-11.8, 1.35), (-16.4, 0.1), (-16.4, 0.16))], "conc", bev=0)
    slots(m, -5.0, -3.4, 8, "any", 1.7, high=2)
    slots(m, 11.6, -3.4, 8, "any", 1.7, high=2)
    for a, b in ((-6.4, 7.6), (10.4, 24.4)):   # roofs over the goods that change lorries
        lean_to(m, (a + b) / 2, -3.2, b - a, 2.6, 5.0, open_=True)
    m.mark(-6, -6.0, 25, -6.0, c="frame", w=0.14)
    for i in range(5):
        for j in range(m.rnd.randint(2, 4)):
            m.cyl(-26.4 + i * 1.2, 1.4, 0.15 + j * 0.34, 0.54, 0.32, "rubber", seg=16).cyl(-26.4 + i * 1.2, 1.4, 0.16 + j * 0.34, 0.3, 0.325, "black", seg=12)
    kiosk(m, -24.4, -19.4, 0, "11")
    fire_post(m, -14.6, -19.6)
    lane(m, [(-2, -20.6), (-2, -7.0)])
    lane(m, [(16, -20.6), (16, -7.0)])
    for x in (-27, 27):
        mast(m, x, -20.6, 11)
    m.part("lv2")
    row(m, deflector, x0, Y - 3, x1, Y - 3, k, H + 1.9, 0.4, 1.3)
    m.part("lv3")
    row(m, deflector, x0, Y + 3, x1, Y + 3, k, H + 1.9, 0.4, 1.3)
    m.part("body")
    return m


@model
def power_plant():
    m = Model("power_plant")
    m.main = (-11.0, 0.4, 42.0, 25.8)   # turbine hall and the boiler house behind it, one building
    m.slab(70, 48, "slabd")
    # turbine hall
    X, Y, W, D, H = -11.0, -5.0, 42, 15, 10.6
    walls(m, X, Y, W, D, H, "brick", [("s", 3.98, 3.2), ("w", -5.0, 4)])
    m.brickwork = None
    y0, y1, x0, x1 = Y - D / 2, Y + D / 2, X - W / 2, X + W / 2
    slate(m, X, Y, H + 0.15, W, D, 2.2, "roofl", "brick")
    lantern(m, X, Y, H + 1.6, 32, 4.0, 1.8)
    n = 11
    pilasters(m, "x", y0, -1, x0 + 0.4, x1 - 0.4, n, 1.35, H - 2.0, "brickl")
    arches(m, "x", y0, -1, x0 + 0.4, x1 - 0.4, 2.2, 6.8, n, 2.5, skip=(9,))
    arches(m, "y", x1, 1, y0 + 0.5, y1 - 0.5, 2.2, 6.8, 4, 2.4)
    gates(m, "x", y0, 3.98, 3.2, 4.6, "maching")
    gates(m, "y", x0, -5.0, 4, 4.4, "maching")
    for a in (-10.2, 0.4):
        arches(m, "y", x0, -1, a - 1.6, a + 1.2, 2.2, 6.8, 1, 2.0)
    frame(m, X, Y, W, D, 10.0, 6.6)
    turbine_set(m, -22, -4.6, "a", 1.1)
    turbine_set(m, -4.6, -4.6, "b", 1.1)
    walkway(m, x0 + 0.5, y0 + 1.3, x1 - 0.5, y0 + 1.3, 1.2)
    for i in range(8):
        m.cabinet(-29 + i * 1.5, 1.7, 0.15, 1.2)
    cabin(m, 7.4, 0.0, 3.6, 3.6)
    for x, y, a in ((-27.4, 0.7, 0), (-22, 0.7, 0), (-13, -8.4, 0), (1.2, -8.4, 10)):
        m.note("work", x, y, 0.15, a)
    crane(m, "crane_a", -24, Y, D, 10.0, tag="32 t", run=[0, 26])
    m.part("body")
    # boiler house: the tallest building of the works, filters and the chimney behind it
    bx, by, bw, bd, bh = -13.0, 8.0, 34, 10.6, 25
    m.box(bx, by, 0.1, bw, bd, bh, "brick", step=5).box(bx, by, 0.1, bw + 0.3, bd + 0.3, 1.5, "plinth", step=5).box(bx, by, bh - 0.6, bw + 0.7, bd + 0.7, 0.7, "concl", bottom=True, step=6)
    m.rooftop(bx, by, bh + 0.1, bw + 0.1, bd + 0.1, 3)
    pilasters(m, "x", by - bd / 2, -1, bx - bw / 2 + 0.5, bx + bw / 2 - 0.5, 8, 12.4, bh - 13.4, "brickl", w=0.9, d=0.3)
    wins(m, "x", by - bd / 2, -1, bx - bw / 2 + 0.5, bx + bw / 2 - 0.5, 14.2, 8.2, 8, 2.5, "brickd", 3 * 16 + 9)
    for s in (-1, 1):
        pilasters(m, "y", bx + s * bw / 2, s, by - bd / 2 + 0.5, by + bd / 2 - 0.5, 3, 1.4, bh - 2.6, "brickl", w=0.9, d=0.3)
        wins(m, "y", bx + s * bw / 2, s, by - bd / 2 + 0.5, by + bd / 2 - 0.5, 3.0, 8.4, 3, 2.1, "brickd", 3 * 16 + 9)
        wins(m, "y", bx + s * bw / 2, s, by - bd / 2 + 0.5, by + bd / 2 - 0.5, 14.2, 8.2, 3, 2.1, "brickd", 3 * 16 + 9)
    m.ladder(bx + bw / 2 + 0.5, by + 4.4, 0.4, bh + 0.6, 1, 0)
    for i in range(4):   # steam goes from the boilers to the turbines over the roof
        x = -24 + i * 6.6
        m.pipe([(x, 2.6, 18.4), (x, 0.6, 18.4), (x, 0.6, 12.0)], 0.42, "galv", 12, flange=2.2)
    for i in range(3):   # electric filters for the fly ash
        x = -23.4 + i * 10.4
        m.box(x, 16.4, 4.6, 8.4, 5.4, 7.6, "siding", bottom=True).box(x, 16.4, 12.2, 8.7, 5.7, 0.14, "galv", bottom=True)
        for a in (-2.1, 2.1):
            m.hull([(x + a + p * w, 16.4 + q * w * 1.25, z) for p in (-1, 1) for q in (-1, 1) for w, z in ((2.05, 4.6), (0.4, 2.2))], "siding")
        for a in (-4, 0, 4):
            for b in (-2.5, 2.5):
                m.box(x + a, 16.4 + b, 0.1, 0.3, 0.3, 4.5, "steel")
        m.box(x, 13.4, 8.0, 4.0, 1.2, 2.6, "galv", bottom=True).box(x, 19.6, 8.0, 4.0, 1.2, 2.6, "galv", bottom=True)
        m.rail([(x - 4.2, 13.8, 12.3), (x + 4.2, 13.8, 12.3), (x + 4.2, 19.0, 12.3), (x - 4.2, 19.0, 12.3)], 1.0, "yellow", posts=True)
    m.box(-13.0, 20.8, 8.2, 26.0, 1.6, 2.2, "galv", bottom=True, step=5)
    m.tube((0.0, 20.8, 9.3), (4.4, 20.2, 9.3), 1.2, "galv", seg=18)
    chimney(m, 7.4, 8.0, 2.3, 62, True)   # beside the boiler house, inside the outline of the house
    cooling_tower(m, 24.0, 13.4, 9.0, 27)
    for d in (-0.7, 0.7):
        m.pipe([(16.2, 8.6 + d, 1.0), (9.4 + d, 8.6 + d, 1.0), (9.4 + d, 3.6, 1.0), (9.4 + d, -1.2, 1.0)], 0.5, "maching", 12, flange=2.6)
    # heavy oil: two tanks in a bund and the pump house
    for i in range(2):
        tank_v(m, 19.4 + i * 9.0, -6.4, 3.8, 8.4, "cream")
        m.cyl(19.4 + i * 9.0, -6.4, 6.4, 3.83, 0.14, "warn", seg=26)
    for p in ((23.9, -11.4, 18.6, 0.3), (23.9, -1.4, 18.6, 0.3), (14.6, -6.4, 0.3, 10), (33.2, -6.4, 0.3, 10)):
        m.box(p[0], p[1], 0.1, p[2], p[3], 1.2, "conc")
    block(m, 29.4, -18.4, 7.0, 5.0, 4.0, "brickw", 1, "swe", 2.8, units=1)
    m.pipe([(24.0, -10.6, 0.6), (24.0, -18.0, 0.6), (25.9, -18.0, 0.6)], 0.16, "black", 8, flange=2)
    m.pipe([(27.0, -15.9, 1.0), (27.0, -13.2, 1.0), (12.6, -13.2, 1.0), (12.6, 4.6, 1.0), (4.0, 6.0, 1.0)], 0.14, "yellow", 8, flange=3)
    # transformers and switchyard
    for i in range(4):
        x = -29.4 + i * 6.4
        transformer(m, x, -17.2)
        if i < 3:
            m.box(x + 3.2, -17.2, 0.15, 0.25, 4.4, 3.6, "conc")
    for x in (-33.0, -19.8, -6.6):
        for s in (-1.4, 1.4):
            m.tube((x, -17.2 + s, 0.1), (x, -17.2, 10.4), 0.2, "conc", seg=6)
        m.cyl(x, -17.2, 10, 0.05, 3.2, "steell", seg=4)
    m.truss((-33.0, -17.2, 9.9), (-6.6, -17.2, 9.9), 0.6, "galv")
    for i in range(4):
        for k in range(3):
            x = -29.85 + i * 6.4 + k * 0.45
            for j in range(4):
                m.cyl(x, -17.2, 8.7 + j * 0.22, 0.11, 0.1, "brickl", 0.05, seg=8, layer="plain")
            m.tube((x, -17.2, 8.7), (x, -17.4, 2.7), 0.02, "black", seg=4)
    pts = [(-34.4, -22.6, 0.15), (-4.4, -22.6, 0.15), (-4.4, -14.0, 0.15)]
    m.rail(pts, 1.9, "galv").rail(pts, 1.2, "galv")
    kiosk(m, -1.2, -20.6, 0, "12")
    fire_post(m, 3.4, -13.2)
    lane(m, [(8.4, -23.4), (8.4, -14.0)])
    # modernisations
    pad(m, "line", 11.2, -18.2, 12.6, 5.6)
    m.part("refit_line")   # a gas turbine in its container with its own exhaust
    m.box(10.2, -18.2, 0.5, 8.4, 3.4, 3.4, "machineb").box(10.2, -18.2, 3.9, 8.6, 3.6, 0.12, "galv", bottom=True).box(6.6, -18.2, 4.0, 2.6, 3.0, 2.2, "grille", top="galv")
    m.box(15.2, -18.2, 0.5, 2.0, 2.6, 3.0, "rust").cyl(15.2, -18.2, 3.5, 1.1, 8.5, "steell", 0.95, seg=20).cyl(15.2, -18.2, 12.0, 1.1, 0.3, "rust", seg=20)
    pad(m, "care", 17.4, 2.0, 5.0, 4.6)
    m.part("refit_care")   # water treatment
    for a in (-1.1, 1.1):
        m.cyl(17.4 + a, 2.0, 0.5, 0.95, 3.6, "machineb", seg=18).ball(17.4 + a, 2.0, 4.1, 0.95, "machineb", 18, 8, 0.45, half=True)
    m.pipe([(16.3, 0.6, 0.9), (18.5, 0.6, 0.9)], 0.1, "maching", 8)
    m.part("lv2")
    row(m, deflector, bx - 14, by, bx + 2, by, 4, bh + 0.2, 0.6, 2.2)
    m.part("lv3")
    row(m, deflector, bx - 14, by + 3, bx + 14, by + 3, 6, bh + 0.2, 0.6, 2.2)
    m.part("body")
    return m
