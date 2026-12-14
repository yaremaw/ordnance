"""Buildings of the plant and structures of the proving ground. Fronts face -Y (south in game)."""
import math

import bpy
from mathutils import Vector

from kit import Model
from vehicles import tank_hull

REG = {}


def model(fn):
    REG[fn.__name__] = fn
    return fn


# ================================================================== helpers ==
def text(m, s, axis, fixed, out, a, z, size, c="frame"):
    """Painted lettering on a wall, centred on a, baseline at z."""
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.size, cu.align_x, cu.resolution_u = s, size * 1.4, "CENTER", 2
    ob = bpy.data.objects.new("t", cu)
    me = ob.to_mesh()
    f = m._on_wall(axis, fixed, out)
    k = 1 if (axis == "x") == (out < 0) else -1
    for p in me.polygons:
        pts = [f(a + k * me.vertices[v].co.x, 0.012, z + me.vertices[v].co.y) for v in p.vertices]
        n = (Vector(pts[1]) - Vector(pts[0])).cross(Vector(pts[2]) - Vector(pts[0]))
        want = Vector((0, out, 0)) if axis == "x" else Vector((out, 0, 0))
        m._face(pts if n.dot(want) > 0 else pts[::-1], c)
    ob.to_mesh_clear()
    bpy.data.objects.remove(ob)
    bpy.data.curves.remove(cu)
    return m


def hall(m, x, y, sx, sy, h, c, base=1.1, trim="ledge", plinth="concd"):
    """Walls with a concrete plinth, flashing, corner trims and an eaves trim."""
    m.box(x, y, 0.15, sx, sy, h, c)
    if base:
        m.box(x, y, 0.15, sx + 0.12, sy + 0.12, base, plinth).box(x, y, 0.15 + base, sx + 0.18, sy + 0.18, 0.06, trim)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(x + a * sx / 2, y + b * sy / 2, 0.15 + base, 0.22, 0.22, h - base, trim)
    m.box(x, y, 0.15 + h - 0.24, sx + 0.14, sy + 0.14, 0.24, trim)
    return m


def tree(m, x, y, s=1.0, z=0.15):
    """Planted tree with a grate, drawn as many small leaf clumps."""
    r = m.rnd
    m.box(x, y, z, 1.2, 1.2, 0.03, "grilled").cyl(x, y, z, 0.09 * s, 1.7 * s, "trunk", 0.06 * s, seg=7)
    for _ in range(16):
        v = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(0, 0.8))).normalized() * 0.75 * s * r.uniform(0.6, 1)
        q = Vector((x, y, z + 2.35 * s)) + v
        m.hull([tuple(q + Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-0.7, 0.7))) * 0.42 * s) for _ in range(9)], r.choice(("leaf", "leaf2")))
    return m


def hedge(m, x0, x1, y, w=0.7, h=0.7, z=0.15):
    r = m.rnd
    n = max(1, int((x1 - x0) / 0.55))
    for i in range(n):
        x = x0 + (i + 0.5) * (x1 - x0) / n
        m.hull([(x + r.uniform(-0.42, 0.42), y + r.uniform(-w, w) / 2, z + r.uniform(0, h)) for _ in range(14)], r.choice(("leaf", "leaf2")))
    return m


def tank_v(m, x, y, r, h, c="cream", z=0.15, ladder=True):
    """Standing storage tank with rings, dome, manway, ladder and top rail."""
    m.cyl(x, y, z, r * 1.06, 0.2, "concd", seg=24).cyl(x, y, z + 0.2, r, h, c, seg=24)
    for k in range(1, 4):
        m.cyl(x, y, z + 0.2 + h * k / 4, r * 1.012, 0.05, "galv", seg=24)
    m.cyl(x, y, z + 0.2 + h, r, r * 0.22, "galv", r2=r * 0.15, seg=24)
    m.cyl(x, y, z + 0.2 + h + r * 0.2, 0.09, 0.45, "galv", seg=8)
    if ladder:
        m.ladder(x, y - r - 0.1, z + 0.3, z + h + 0.9)
        m.rail([(x + math.cos(t) * r * 0.96, y + math.sin(t) * r * 0.96, z + 0.2 + h) for t in (2 * math.pi * i / 10 for i in range(11))], 0.9, "yellow", posts=True)
    return m


def transformer(m, x, y, z=0.15):
    m.box(x, y, z, 2.1, 2.3, 0.15, "concd").cbox(x, y, z + 0.15, 1.5, 1.2, 1.6, "grey", 0.05)
    for s in (-1, 1):
        for k in range(8):
            m.box(x - 0.62 + k * 0.177, y + s * 0.8, z + 0.35, 0.05, 0.42, 1.2, "grey")
    m.tube((x - 0.6, y + 0.3, z + 2.1), (x + 0.6, y + 0.3, z + 2.1), 0.2, "grey", seg=12)
    for k in range(3):
        bx = x - 0.45 + k * 0.45
        m.cyl(bx, y - 0.2, z + 1.75, 0.06, 0.75, "brickl", seg=8, layer="plain")
        for j in range(4):
            m.cyl(bx, y - 0.2, z + 1.82 + j * 0.16, 0.13, 0.05, "brickl", 0.08, seg=10, layer="plain")
        m.cyl(bx, y - 0.2, z + 2.5, 0.03, 0.14, "copper", seg=6)
    m.box(x + 0.5, y - 0.62, z + 0.9, 0.3, 0.02, 0.3, "yellow")
    return m


def curtain(m, x, y, z, sx, sy, h, floors, bay=1.4, fin="framed"):
    """Glazed curtain wall: one lit pane per bay and floor, mullions and spandrels."""
    fh = h / floors
    for axis, fixed, out, a, l in (("x", y - sy / 2, -1, x, sx), ("x", y + sy / 2, 1, x, sx), ("y", x - sx / 2, -1, y, sy), ("y", x + sx / 2, 1, y, sy)):
        n = max(1, round(l / bay))
        w = l / n
        for k in range(floors):
            zz = z + k * fh
            m.wbox(axis, fixed, out, a, -0.02, zz, l, 0.06, 0.75, "framed")
            for i in range(n):
                m.pane(axis, fixed, out, a - l / 2 + (i + 0.5) * w, zz + 0.75, w, fh - 0.75, 0.02, panes=17)
            m.wbox(axis, fixed, out, a, 0, zz + 0.7, l, 0.1, 0.08, fin)
        for i in range(n + 1):
            m.wbox(axis, fixed, out, a - l / 2 + i * w, -0.02, z, 0.09, 0.16, h, fin)
        m.wbox(axis, fixed, out, a, -0.02, z + h - 0.12, l + 0.1, 0.16, 0.14, fin)
    return m


# =============================================================== production ==
@model
def hq():
    m = Model("hq")
    m.slab(16, 12, "slabl")
    m.box(-2, 1, 0.15, 9, 7, 11.2, "concl")
    curtain(m, -2, 1, 0.6, 9, 7, 10.8, 3)
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(-2 + a * 4.5, 1 + b * 3.5, 0.15, 0.6, 0.6, 11.3, "conc")
    m.box(-2, 1, 11.35, 9.5, 7.5, 0.35, "conc").rooftop(-2, 1, 11.7, 9.5, 7.5, 2)
    # brick annex
    m.box(5.2, 1.5, 0.15, 4.6, 6, 4.4, "brickl").box(5.2, 1.5, 0.15, 4.72, 6.12, 0.5, "concd")
    m.windows("x", -1.5, 3.2, 7.2, 1.3, 2.0, 3, out=-1).windows("y", 7.5, -1, 4, 1.3, 2.0, 3).windows("x", 4.5, 3.2, 7.2, 1.3, 2.0, 3)
    m.rooftop(5.2, 1.5, 4.55, 4.7, 6.1, 1)
    # entrance
    m.box(-2, -3.4, 3.15, 4.6, 2.5, 0.12, "framed", bottom=True).box(-2, -3.4, 3.27, 4.7, 2.6, 0.14, "ledge", bottom=True)
    for x in (-3.9, -0.1):
        m.cyl(x, -4.4, 0.15, 0.09, 3.0, "steell", seg=12)
    m.box(-2, -2.62, 0.15, 2.7, 0.14, 2.75, "framed").pane("x", -2.69, -1, -2, 0.25, 2.5, 2.55, 0.01, 2 * 16 + 1)
    for k in range(3):
        m.box(-2, -4.9 - k * 0.3, 0.15, 4, 0.9, 0.36 - k * 0.12, "concl")
    m.lampbox(-2, -3.4, 3.1, 1.6, 0.4, 0.05)
    m.cyl(5, -4, 0.1, 0.3, 0.35, "concl", seg=14).cyl(5, -4, 0.1, 0.07, 8.5, "steell", 0.045, seg=10).ball(5, -4, 8.65, 0.12, "brass", 10, 8)
    for i in range(6):  # waving flag
        x0, x1 = 5.06 + i * 0.32, 5.38 + i * 0.32
        y0, y1 = -4 + 0.14 * math.sin(i * 1.1), -4 + 0.14 * math.sin(i * 1.1 + 1.1)
        for za, zb, c in ((6.6, 7.2, "cream"), (7.2, 7.8, "signal")):
            m._face([(x0, y0, za), (x1, y1, za), (x1, y1, zb), (x0, y0, zb)], c, layer="canvas")
            m._face([(x0, y0, zb), (x1, y1, zb), (x1, y1, za), (x0, y0, za)], c, layer="canvas")
    for x in (2.9, 7.2):
        tree(m, x, -4.2, 0.9)
    hedge(m, -7.4, -4.8, -4.8)
    hedge(m, 0.8, 2.2, -4.8)
    for x in (-7, 0.6):
        m.box(x, -5.35, 0.15, 1.5, 0.4, 0.42, "wood")
    return m


# ================================================================ logistics ==
# ==================================================================== power ==
# ================================================================ workforce ==
@model
def housing():
    m = Model("housing")
    m.slab(12, 12, "slabl")
    m.box(0, 1, 0.15, 9.6, 7, 14, "brickl").box(0, 1, 0.15, 9.72, 7.12, 0.9, "concd")
    for k in range(5):
        z = 1.5 + k * 2.75
        m.windows("x", 4.5, -4.4, 4.4, z, 1.5, 4, gap=1.0).windows("y", 4.8, -1.8, 3.8, z, 1.5, 2, gap=1.6).windows("y", -4.8, -1.8, 3.8, z, 1.5, 2, gap=1.6, out=-1)
        m.windows("x", -2.5, -2.2, 2.2, z, 1.5, 2, gap=1.0, out=-1)
        m.box(0, 1, z - 0.55, 9.66, 7.06, 0.14, "concl") if k else None
        for x in (-3.4, 3.4):
            m.pane("x", -2.5, -1, x, z - 0.35, 1.5, 1.95, 0.03, 2 * 16 + 1)
            if k:  # balcony
                m.box(x, -3.1, z - 0.62, 2.2, 1.25, 0.14, "concl", bottom=True).box(x, -3.7, z - 0.45, 2.2, 0.05, 0.85, "framed").rail([(x - 1.08, -2.5, z - 0.5), (x - 1.08, -3.72, z - 0.5), (x + 1.08, -3.72, z - 0.5), (x + 1.08, -2.5, z - 0.5)], 1.0, "steell", posts=True)
                if m.rnd.random() < 0.5:
                    m.box(x + 0.6, -2.9, z - 0.48, 0.5, 0.5, 0.45, "wood")
                if m.rnd.random() < 0.4:
                    m.box(x - 0.85, -2.65, z + 0.6, 0.7, 0.28, 0.5, "frame")
    m.rooftop(0, 1, 14.15, 9.7, 7.1, 1).box(-2.5, 2, 14.2, 2.4, 2.4, 1.9, "brickl").box(-2.5, 2, 16.1, 2.6, 2.6, 0.15, "concl", bottom=True)
    m.tube((-2.5, 2, 16.2), (-2.5, 2, 19), 0.03, "steell", seg=5)
    for z in (17.6, 18.2, 18.7):
        m.tube((-3.1, 2, z), (-1.9, 2, z), 0.015, "steell", seg=4)
    m.door("x", -2.5, 0, 1.4, 2.2, "warn", out=-1).box(0, -3.3, 2.75, 2.4, 1.6, 0.12, "framed", bottom=True)
    for x in (-4.4, 4.4):
        tree(m, x, -4.6, 0.9)
    hedge(m, -3.4, -1.3, -3.2, 0.5, 0.6)
    hedge(m, 1.3, 3.4, -3.2, 0.5, 0.6)
    for k in range(4):
        m.pipe([(2.0 + k * 0.4, -5.0, 0.15), (2.0 + k * 0.4, -5.0, 0.85), (2.0 + k * 0.4, -4.5, 0.85), (2.0 + k * 0.4, -4.5, 0.15)], 0.025, "steell", 5)
    m.box(-2.4, -4.9, 0.15, 1.6, 0.45, 0.45, "wood").dumpster(5.0, 4.9, 0.15, "rollerg", 90)
    return m


@model
def canteen():
    m = Model("canteen")
    m.slab(12, 8, "slabl")
    m.box(-0.6, 0.8, 0.15, 9.6, 5, 3.2, "brickl").box(-0.6, 0.8, 0.15, 9.7, 5.1, 0.45, "concd").rooftop(-0.6, 0.8, 3.35, 9.7, 5.1, 2)
    for i in range(5):
        m.pane("x", -1.7, -1, -4.1 + i * 1.72, 0.7, 1.58, 2.1, 0.05, 17)
    for i in range(6):
        m.box(-4.96 + i * 1.72, -1.8, 0.6, 0.12, 0.2, 2.25, "framed")
    m.box(-0.7, -1.8, 2.8, 8.75, 0.2, 0.1, "framed")
    for i in range(12):  # striped awning
        x0 = -5.3 + i * 0.78
        c = "orange" if i % 2 else "cream"
        m.quad((x0, -3.1, 2.55), (x0 + 0.78, -3.1, 2.55), (x0 + 0.78, -1.7, 3.1), (x0, -1.7, 3.1), c).quad((x0, -1.7, 3.08), (x0 + 0.78, -1.7, 3.08), (x0 + 0.78, -3.1, 2.53), (x0, -3.1, 2.53), c)
        m.quad((x0, -3.1, 2.35), (x0 + 0.78, -3.1, 2.35), (x0 + 0.78, -3.1, 2.55), (x0, -3.1, 2.55), c)
    m.cyl(-3.8, 2.2, 3.4, 0.25, 2.0, "galv", seg=14).cyl(-3.8, 2.2, 5.4, 0.38, 0.12, "galv", 0.1, seg=14)
    m.windows("y", 4.2, -1.2, 2.8, 1.1, 1.3, 3).windows("y", -5.4, -1.2, 2.8, 1.1, 1.3, 3, out=-1)
    text(m, "CANTEEN", "x", -1.78, -1, -0.7, 2.92, 0.3, "warn")
    for x in (-4.2, -1.8, 0.6, 3.0):  # picnic tables
        m.box(x, -3.1, 0.82, 1.6, 0.7, 0.06, "wood", bottom=True)
        for s in (-1, 1):
            m.box(x, -3.1 + s * 0.62, 0.52, 1.6, 0.26, 0.05, "wood", bottom=True)
            m.tube((x + s * 0.6, -3.75, 0.15), (x + s * 0.6, -2.85, 0.82), 0.03, "framed", seg=4).tube((x + s * 0.6, -2.45, 0.15), (x + s * 0.6, -3.35, 0.82), 0.03, "framed", seg=4)
    tree(m, 5.1, -2.6, 0.85)
    m.dumpster(5.1, 2.6, 0.15, "rollerg", 90)
    return m


@model
def design_bureau():
    m = Model("design_bureau")
    m.slab(16, 12, "slabl")
    m.box(-2, 1, 0.15, 10, 8, 4.2, "concl")
    curtain(m, -2, 1, 0.5, 10, 8, 3.7, 1, 1.25)
    m.box(-2, 1, 4.35, 10.7, 8.7, 0.3, "concl", bottom=True).box(-2, 1, 4.65, 10.5, 8.5, 0.06, "feltl")
    m.box(-0.4, 1.4, 4.7, 8.4, 6, 3.4, "concl")
    curtain(m, -0.4, 1.4, 4.75, 8.4, 6, 3.3, 1, 1.2)
    m.rooftop(-0.4, 1.4, 8.1, 8.8, 6.4, 1)
    m.rail([(-7.2, -3.2, 4.7), (3.2, -3.2, 4.7)], 1.0, "steell").rail([(-7.2, -3.2, 4.7), (-7.2, 5.2, 4.7)], 1.0, "steell")
    m.box(5.4, 1.4, 0.15, 3.4, 6, 5.6, "brickd").box(5.4, 1.4, 5.75, 3.6, 6.2, 0.2, "concl", bottom=True).windows("x", -1.6, 4.2, 6.6, 1.2, 1.4, 1, out=-1).door("y", 7.1, 1.4, 2.6, 2.8, "dark")
    m.part("dish", (1.6, 2.4, 9.6)).tube((1.6, 2.4, 8.2), (1.6, 2.4, 9.6), 0.14, "steell", seg=10)
    d = Vector((0, -0.89, 0.45))
    c = Vector((1.6, 2.3, 9.7))
    for k in range(5):  # paraboloid
        r0, r1 = 1.5 * k / 5, 1.5 * (k + 1) / 5
        m.tube(c + d * r0 * r0 * 0.28, c + d * r1 * r1 * 0.28, r0, "frame", r1, 24, caps=False)
        m.tube(c + d * (r1 * r1 * 0.28 + 0.02), c + d * (r0 * r0 * 0.28 + 0.02), r1, "frame", r0, 24, caps=False) if k else None
    for t in (0.5, 2.6, 4.7):
        p = c + d * 0.6 + (Vector((1, 0, 0)) * math.cos(t) + Vector((0, 0.45, 0.89)) * math.sin(t)) * 1.4
        m.tube(p, c + d * 1.5, 0.02, "steell", seg=4)
    m.tube(c + d * 1.35, c + d * 1.6, 0.1, "framed", seg=10)
    m.part("body")
    m.box(-2, -3.06, 0.15, 2.4, 0.16, 2.7, "framed").pane("x", -3.14, -1, -2, 0.25, 2.2, 2.5, 0.01, 2 * 16 + 1).box(-2, -3.8, 3.0, 3.4, 1.8, 0.14, "framed", bottom=True)
    for k in range(2):
        m.box(-2, -4.0 - k * 0.3, 0.15, 3, 1.4, 0.24 - k * 0.12, "concl")
    text(m, "DESIGN BUREAU", "x", -4.7, -1, -2, 3.02, 0.1, "frame")
    for x in (3.4, 6.6):
        tree(m, x, -4, 0.95)
    hedge(m, -7.2, -4.4, -4.4)
    hedge(m, 0.4, 2.4, -4.4)
    return m


# ========================================================== proving grounds ==
@model
def range_gate():
    m = Model("range_gate")
    m.box(0, 0, 0, 2.6, 2.6, 0.2, "concd")
    for a in (-1, 1):
        for b in (-1, 1):
            m.box(a * 1.05, b * 1.05, 0.2, 0.18, 0.18, 6.1, "woodd")
        for z0, z1 in ((0.3, 2.2), (2.3, 4.2)):
            m.tube((a * 1.05, -1.05, z0), (a * 1.05, 1.05, z1), 0.05, "woodd", seg=4, smooth=False).tube((-1.05, a * 1.05, z0), (1.05, a * 1.05, z1), 0.05, "woodd", seg=4, smooth=False)
    m.box(0, 0, 4.2, 3.0, 3.0, 0.15, "wood", bottom=True)
    for s in (-1, 1):
        m.box(0, s * 1.22, 4.35, 2.5, 0.07, 1.0, "wood").box(s * 1.22, 0, 4.35, 0.07, 2.5, 1.0, "wood")
    m.box(0, 0, 4.4, 1.9, 1.9, 1.8, "black").gable(0, 0, 6.25, 2.6, 2.6, 0.8, "roof", "wood", over=0.35)
    m.ladder(1.65, 0, 0, 5.2, 1, 0).sandbags(-1.5, -1.6, 1.5, -1.6, 3)
    m.cbox(-0.8, -1.25, 5.4, 0.35, 0.3, 0.35, "framed", 0.03).tube((-0.8, -1.4, 5.57), (-0.8, -1.42, 5.57), 0.14, "cream", seg=12)
    m.part("flag", (0, 0, 7)).cyl(0, 0, 6.9, 0.04, 2.6, "steell", seg=8)
    for i in range(4):
        x0, x1 = 0.05 + i * 0.3, 0.35 + i * 0.3
        y0, y1 = 0.08 * math.sin(i * 1.2), 0.08 * math.sin(i * 1.2 + 1.2)
        q = [(x0, y0, 8.6), (x1, y1, 8.6), (x1, y1, 9.35), (x0, y0, 9.35)]
        m._face(q, "warn", layer="canvas")
        m._face(q[::-1], "warn", layer="canvas")
    m.part("body")
    return m


@model
def firing_line():
    m = Model("firing_line")
    m.box(0, 0, 0, 11.6, 3.6, 0.18, "slabl", step=1.5)
    for x in (-5.4, -1.8, 1.8, 5.4):
        m.box(x, 1.5, 0.18, 0.16, 0.16, 2.8, "woodd").box(x, -1.5, 0.18, 0.16, 0.16, 2.4, "woodd").box(x, 0, 0.18, 0.08, 2.4, 1.5, "wood")
        m.tube((x, 1.5, 2.3), (x, 0.6, 2.85), 0.05, "woodd", seg=4)
    for y, z in ((1.5, 2.95), (-1.5, 2.55)):
        m.box(0, y, z, 11.8, 0.14, 0.16, "woodd", bottom=True)
    m.quad((-6.0, -2.0, 2.68), (6.0, -2.0, 2.68), (6.0, 1.95, 3.2), (-6.0, 1.95, 3.2), "roofl")
    m.quad((-6.0, 1.95, 3.12), (6.0, 1.95, 3.12), (6.0, -2.0, 2.6), (-6.0, -2.0, 2.6), "wood")
    for x in (-3.6, 0, 3.6):
        m.box(x, 1.1, 0.95, 2.6, 0.65, 0.07, "wood", bottom=True)
        for k in (-1.1, 1.1):
            m.box(x + k, 1.1, 0.18, 0.09, 0.5, 0.78, "woodd")
        m.box(x, 0.2, 0.18, 1.0, 1.6, 0.04, "tarp").cbox(x + 0.8, 1.1, 1.02, 0.35, 0.22, 0.2, "olive", 0.015).sandbags(x - 0.5, 1.35, x + 0.5, 1.35, 1, 1.02)
        m.lampbox(x, 0.2, 2.75, 1.0, 0.14, 0.06).tube((x - 0.9, 1.0, 1.02), (x - 0.9, 1.0, 1.15), 0.09, "framed", seg=10)
    return m


@model
def target_row():
    m = Model("target_row")
    r = m.rnd
    m.hull([(-5.8, -1.8, 0), (5.8, -1.8, 0), (5.8, 0.6, 0), (-5.8, 0.6, 0), (-5.2, -1.1, 2.3), (5.2, -1.1, 2.3)], "dirt")
    for _ in range(26):
        x, k = r.uniform(-5.6, 5.6), r.random()
        m.hull([(x + r.uniform(-0.3, 0.3), 0.6 - k * 1.7 + r.uniform(-0.3, 0.3), k * 2.2 + r.uniform(-0.2, 0.22)) for _ in range(9)], r.choice(("dirt", "grass", "dirt")))
    for i in range(6):
        x = -4.6 + i * 1.84
        for k in (-0.4, 0.4):
            m.box(x + k, 1.1, 0, 0.06, 0.06, 2.1, "woodd")
        m.box(x, 1.15, 0.85, 1.0, 0.04, 1.25, "cream", bottom=True)
        for q, c in ((0.42, "black"), (0.33, "cream"), (0.24, "black"), (0.14, "warn")):
            m.tube((x, 1.16, 1.48), (x, 1.185 + (0.42 - q) * 0.06, 1.48), q, c, seg=18)
        text(m, str(i + 1), "x", 1.2, 1, x, 2.2, 0.28, "black").box(x, 1.15, 2.14, 0.4, 0.06, 0.36, "frame", bottom=True)
    return m


@model
def blast_pit():
    m = Model("blast_pit")
    m.cyl(0, 0, 0, 3.0, 0.06, "dirt", seg=28)
    pts = [(3.1 * math.cos(t), 3.1 * math.sin(t)) for t in (2 * math.pi * i / 10 + 0.3 for i in range(10))]
    for a, b in zip(pts[:9], pts[1:]):
        m.sandbags(a[0], a[1], b[0], b[1], 3)
    for x, y in ((-1.2, 0.9), (1.1, 1.2), (0.2, -1.4)):
        m.cbox(x, y, 0.05, 0.6, 0.06, 1.2, "steel", 0.02).tube((x, y, 0.8), (x, y - 0.5, 0.05), 0.03, "steel", seg=5)
    r = m.rnd
    for _ in range(18):
        a, d = r.uniform(0, 6.28), r.uniform(0.5, 2.4)
        m.hull([(math.cos(a) * d + r.uniform(-0.12, 0.12), math.sin(a) * d + r.uniform(-0.12, 0.12), r.uniform(0.04, 0.2)) for _ in range(7)], "rock")
    m.cyl(0, 0, 0.05, 0.7, 0.03, "black", 0.4, seg=16)
    return m


@model
def arty_pad():
    m = Model("arty_pad")
    m.cyl(0, 0, 0, 3.7, 0.2, "conc", seg=32).cyl(0, 0, 0.2, 2.9, 0.015, "concd", seg=32)
    for k in range(12):
        t = math.pi * k / 6
        m.mark(math.cos(t) * 3.0, math.sin(t) * 3.0, math.cos(t) * 3.4, math.sin(t) * 3.4, 0.21, "frame", 0.07)
    m.sandbags(-3.5, -3.0, -3.5, 2, 4).sandbags(3.5, -3.0, 3.5, 2, 4).sandbags(-2.6, -3.5, 2.6, -3.5, 3)
    m.box(-2.2, -2.2, 0.2, 1.3, 1.5, 0.1, "woodd")
    for i in range(4):
        for j in range(2):
            z = 0.42 + j * 0.25
            y = -2.65 + i * 0.28 + j * 0.14
            if i < 4 - j:
                m.tube((-2.75, y, z), (-2.0, y, z), 0.125, "olive", seg=12).tube((-2.0, y, z), (-1.6, y, z), 0.125, "olive", 0.03, 12).tube((-2.6, y, z), (-2.55, y, z), 0.13, "copper", seg=12)
    m.pallet(2.3, -2.2, 0.2, "wood", 0.5)
    return m


@model
def bunker_target():
    m = Model("bunker_target")
    r = m.rnd
    m.hull([(-3.4, -3.2, 0), (3.4, -3.2, 0), (3.4, 2.8, 0), (-3.4, 2.8, 0), (-2.4, -2, 2.2), (2.4, -2, 2.2), (2.4, 1.6, 2.2), (-2.4, 1.6, 2.2)], "conc", bev=0.1)
    m.hull([(x * k, y * k, z) for x in (-2.1, 2.1) for y in (-1.5, 1.5) for k, z in ((1, 2.2), (1.06, 2.45), (1, 2.7))], "concl", bev=0.06)
    m.box(0, 1.95, 1.05, 3, 0.75, 0.5, "black").hull([(x, y, z) for x in (-1.8, 1.8) for y, z in ((1.9, 1.6), (2.5, 1.55), (2.4, 1.75), (1.9, 1.85))], "concl")
    m.sandbags(-3.4, 3.3, 3.4, 3.3, 3)
    for i in range(9):
        x, y = r.uniform(-1.9, 1.9), r.uniform(-1.3, 1.3)
        m.pipe([(x, y, 2.6), (x + r.uniform(-0.1, 0.1), y, 3.0), (x + r.uniform(-0.3, 0.3), y + r.uniform(-0.3, 0.3), 3.2)], 0.018, "rust", 4)
    for _ in range(22):  # spalled concrete
        a, d = r.uniform(0, 6.28), r.uniform(3.3, 4.2)
        m.hull([(math.cos(a) * d + r.uniform(-0.25, 0.25), math.sin(a) * d * 0.95 + r.uniform(-0.25, 0.25), r.uniform(0, 0.3)) for _ in range(8)], "concd")
    return m


@model
def hulk_target():
    m = Model("hulk_target")
    r = m.rnd
    m.cyl(0, 0, 0, 3.6, 0.04, "dirt", seg=24)
    tank_hull(m, "rust", "body", 6, False)
    m.at(0.3, 0.1, 0.05, 24)
    m.hull([(-1.2, -1.3, 1.55), (1.2, -1.3, 1.55), (1.2, 0.9, 1.55), (-1.2, 0.9, 1.55), (-0.8, -1, 2.2), (0.8, -1, 2.2), (0.7, 0.6, 2.2), (-0.7, 0.6, 2.2)], "rust", bev=0.04)
    m.cyl(0.4, -0.3, 2.2, 0.3, 0.01, "black", seg=14).tube((0, 0.9, 1.85), (0, 3.6, 1.4), 0.11, "rust", 0.09, 12)
    m.at()
    for _ in range(14):
        a, d = r.uniform(0, 6.28), r.uniform(2.4, 3.6)
        m.at(math.cos(a) * d, math.sin(a) * d, 0.03, r.uniform(0, 180)).box(0, 0, 0, r.uniform(0.2, 0.6), r.uniform(0.1, 0.35), 0.06, "rust")
    return m.at()


@model
def telemetry():
    m = Model("telemetry")
    m.box(0, 0, 0, 3.4, 3.4, 0.15, "slabl")
    hall(m, -0.7, 0.7, 1.7, 1.7, 2.1, "white", 0.2)
    m.box(-0.7, 0.7, 2.25, 1.95, 1.95, 0.1, "galv", bottom=True).door("x", -0.15, -0.7, 0.8, 1.8, "grey", out=-1).box(0.25, 0.9, 1.1, 0.25, 0.9, 0.7, "grille")
    m.truss((0.8, -0.5, 0.1), (0.8, -0.5, 9), 0.6, "galv").ladder(0.8, -0.95, 0.2, 8.8)
    m.part("dish", (0.8, -0.5, 9.4)).tube((0.8, -0.5, 8.9), (0.8, -0.5, 9.5), 0.12, "steel", seg=8)
    c, d = Vector((0.8, -0.4, 9.6)), Vector((0, 0.94, 0.34))
    for k in range(4):
        r0, r1 = 0.9 * k / 4, 0.9 * (k + 1) / 4
        m.tube(c + d * r0 * r0 * 0.4, c + d * r1 * r1 * 0.4, r0, "frame", r1, 20, caps=False)
        m.tube(c + d * (r1 * r1 * 0.4 + 0.02), c + d * (r0 * r0 * 0.4 + 0.02), r1, "frame", r0, 20, caps=False) if k else None
    m.tube(c, c + d * 0.8, 0.025, "steell", seg=5).part("body")
    for z in (5, 7):
        m.cbox(0.8, -0.95, z, 0.4, 0.5, 0.35, "framed", 0.03)
    for s in (-1, 1):
        m.tube((0.8, -0.5, 8.5), (s * 1.6, 1.6 * s, 0.1), 0.012, "steell", seg=3)
    m.cabinet(1.1, 1.1, 0.15, 0.7, 180)
    return m


@model
def sea_target():
    m = Model("sea_target", ao_ground=False)
    for x in (-1.9, 1.9):
        m.tube((x, -3.3, -0.6), (x, 3.3, -0.6), 0.75, "rust", seg=16)
    m.box(0, 0, 0.0, 5.6, 6.8, 0.16, "woodd", bottom=True)
    for x in (-2.2, 2.2):
        m.box(x, 0, 0.1, 0.2, 0.2, 4.3, "steel").tube((x, 0, 3.4), (x, -2.6, 0.15), 0.06, "steel", seg=6).tube((x, 0, 3.4), (x, 2.6, 0.15), 0.06, "steel", seg=6)
    m.box(0, 0, 1.2, 4.6, 0.1, 2.9, "cream", bottom=True)
    for q, c in ((1.2, "black"), (0.9, "cream"), (0.6, "black"), (0.3, "warn")):
        for s in (-1, 1):
            m.tube((0, s * 0.05, 2.6), (0, s * (0.08 + (1.2 - q) * 0.04), 2.6), q, c, seg=24)
    m.part("beacon", (2.2, 0, 4.5)).ball(2.2, 0, 4.5, 0.12, "warn", 8, 6, mat="hot").part("body")
    return m
