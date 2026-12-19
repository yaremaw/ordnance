"""Twigs with modelled leaves and needles, photographed from above for the trees and bushes: one PNG for every tile.

    blender -b --factory-startup -P tools/blender/twigs.py -- <folder> [names]

A twig runs from the lower left corner to the upper right one: FloraMesh folds its cards along that line.
tools/textures/make_flora.py puts the pictures together.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT = ARGS[0]
ONLY = ARGS[1:]
R = random.Random(11)
GREENS = ((0.46, 0.55, 0.3), (0.42, 0.52, 0.29), (0.5, 0.58, 0.31), (0.39, 0.5, 0.28), (0.52, 0.56, 0.3))
TWIG = (0.17, 0.125, 0.085)
Z = Vector((0, 0, 1))
DIAG = Vector((1, 1, 0)).normalized()


class Plant:
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def quad(self, pts, cols):
        a = len(self.v)
        self.v += [tuple(p) for p in pts]
        self.c += cols
        self.f.append(tuple(range(a, a + len(pts))))

    def tube(self, pts, r0, r1, col=TWIG, sides=5):
        a = len(self.v)
        n = len(pts)
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            x = d.cross(Vector((0.2, 0.1, 1))).normalized()
            y = d.cross(x)
            rad = r0 + (r1 - r0) * i / (n - 1)
            for s in range(sides):
                q = 2 * math.pi * s / sides
                self.v.append(tuple(p + (x * math.cos(q) + y * math.sin(q)) * rad))
                self.c.append(col)
        for i in range(n - 1):
            for s in range(sides):
                t = (s + 1) % sides
                self.f.append((a + i * sides + s, a + i * sides + t, a + (i + 1) * sides + t, a + (i + 1) * sides + s))

    def leaf(self, p, d, up, l, w, shape, col, curl=0.25, fold=0.35):
        """A blade with a raised edge on both sides of a light rib, bent down towards its tip."""
        x = d.normalized()
        y = up.cross(x).normalized()
        z = x.cross(y)
        n = len(shape) - 1
        a = len(self.v)
        rib = tuple(min(1, q * 1.35 + 0.03) for q in col)
        edge = tuple(q * 0.94 for q in col)
        wave = R.uniform(0, 6)
        for i, half in enumerate(shape):
            u = i / n
            bend = -curl * l * u * u
            for side in (-1, -0.07, 0.07, 1):
                q = half * w * side
                lift = abs(q) * fold + (0.05 * w * math.sin(u * 9 + wave + side) if abs(side) == 1 else 0)
                self.v.append(tuple(p + x * (u * l) + y * q + z * (bend + lift)))
                self.c.append(edge if abs(side) == 1 else rib)
        for i in range(n):
            for s in range(3):
                k = a + i * 4 + s
                self.f.append((k, k + 4, k + 5, k + 1))

    def needle(self, p, d, l, w, col):
        s = d.cross(Z)
        s = (s.normalized() if s.length > 1e-4 else Vector((1, 0, 0))) * w
        tip = p + d * l
        dark = tuple(q * 0.75 for q in col)
        self.quad([p - s, p + s, tip + s * 0.35, tip - s * 0.35], [dark, dark, col, col])


OVATE = (0.03, 0.26, 0.42, 0.5, 0.49, 0.42, 0.31, 0.19, 0.09, 0.0)
TOOTH = (0.03, 0.3, 0.46, 0.43, 0.5, 0.42, 0.44, 0.32, 0.33, 0.2, 0.2, 0.08, 0.0)
OVAL = (0.03, 0.2, 0.36, 0.46, 0.5, 0.49, 0.42, 0.28, 0.0)


def green(k=1.0):
    c = R.choice(GREENS)
    k *= R.uniform(0.82, 1.14)
    return tuple(min(1, q * k) for q in c)


def turn(d, a):
    return Vector((d.x * math.cos(a) - d.y * math.sin(a), d.x * math.sin(a) + d.y * math.cos(a), d.z))


def wander(p, d, l, n, bend, bow=0.0):
    """A line that is not quite straight."""
    out = [p.copy()]
    for i in range(n):
        d = turn(d, R.gauss(0, bend) + bow / n)
        p = p + d * (l / n)
        out.append(p.copy())
    return out


def at(pts, t):
    t = max(0.0, min(0.9999, t)) * (len(pts) - 1)
    i = int(t)
    return pts[i].lerp(pts[i + 1], t - i), (pts[i + 1] - pts[i]).normalized()


def dress(m, pts, n, l, w, shape, first=0.15, open_=0.9, droop=0.0, tip=True):
    """Leaves on both sides of a twig in turn, and one at its end."""
    for i in range(n):
        t = first + (1 - first) * (i + R.random() * 0.6) / n
        p, d = at(pts, t)
        s = 1 if i % 2 else -1
        x = turn(d, s * open_ * R.uniform(0.65, 1.3)) + Vector((0, 0, R.uniform(-0.35, 0.3)))
        if droop:
            x = (x + Vector((R.gauss(0, 0.4), R.gauss(0, 0.4), -droop * R.random()))).normalized()
        up = (Z + Vector((R.gauss(0, 0.38), R.gauss(0, 0.38), 0))).normalized()
        stalk = p + x.normalized() * l * 0.2 + Vector((0, 0, R.uniform(-0.02, 0.035)))
        m.tube([p, stalk], 0.0012, 0.0009, (0.3, 0.32, 0.14), 3)
        m.leaf(stalk, x, up, l * R.uniform(0.72, 1.12), w * R.uniform(0.85, 1.1), shape, green(), R.uniform(0.05, 0.45), R.uniform(0.1, 0.5))
    if tip:
        p, d = at(pts, 1)
        m.leaf(p, d, Z, l, w, shape, green(1.08))


def branch(m, sides, l, w, shape, wide, gap, droop=0.0, open_=0.9, length=1.2):
    """A branch with side branches of very different length, each with leafy twigs, and air in between."""
    main = wander(Vector((0.02, 0.02, 0)), DIAG, length, 10, 0.07)
    m.tube(main, 0.011, 0.002)
    for i in range(sides):
        t = 0.1 + 0.8 * i / (sides - 1) + R.uniform(-0.02, 0.02)
        p, d = at(main, t)
        s = 1 if i % 2 else -1
        ln = wide * math.sin(math.pi * min(1, 0.22 + t * 0.8)) ** 0.7 * R.choice((0.55, 0.85, 1.05, 1.25))
        x = (turn(d, s * R.uniform(0.5, 1.05)) + Vector((0, 0, R.uniform(-0.2, 0.2)))).normalized()
        side = wander(p, x, ln, 6, 0.12, -s * 0.35)
        m.tube(side, 0.005, 0.0014)
        n = max(2, int(ln / gap))
        for j in range(n):
            q, e = at(side, 0.2 + 0.75 * (j + R.random() * 0.5) / n)
            k = 1 if j % 2 else -1
            y = (turn(e, k * R.uniform(0.5, 1.1)) + Vector((0, 0, R.uniform(-0.3, 0.3)))).normalized()
            twig = wander(q, y, l * R.uniform(1.3, 2.9), 3, 0.15)
            m.tube(twig, 0.0022, 0.001, sides=3)
            dress(m, twig, R.choice((4, 5, 6, 7)), l, w, shape, 0.15, open_, droop)
        dress(m, side, int(ln / l * 1.6), l, w, shape, 0.3, open_, droop)
    dress(m, main, 12, l, w, shape, 0.5, open_, droop)


def broad(m):
    branch(m, 13, 0.056, 0.038, OVATE, 0.4, 0.06)


def birch(m):
    branch(m, 14, 0.043, 0.032, TOOTH, 0.37, 0.05, 0.5)


def needles(m, pts, per, l, flat=0.8, k=1.0):
    total = sum((pts[i + 1] - pts[i]).length for i in range(len(pts) - 1))
    for i in range(int(total * per)):
        t = R.random()
        p, d = at(pts, t)
        s = 1 if i % 2 else -1
        x = turn(d, s * R.uniform(0.45, 1.05)) + Vector((0, 0, R.uniform(-0.25, 0.65)))
        m.needle(p, x.normalized(), l * R.uniform(0.75, 1.15) * (1 - 0.3 * t), 0.002, green(k * (0.82 + 0.4 * t)))


def bough(m):
    """Spruce: side twigs that get shorter, each with its own smaller ones; the ends carry the light young needles."""
    main = wander(Vector((0.015, 0.015, 0)), DIAG, 1.33, 12, 0.02)
    m.tube(main, 0.011, 0.002)
    needles(m, main, 520, 0.03)
    for i in range(34):
        t = 0.04 + 0.92 * i / 33
        p, d = at(main, t)
        s = 1 if i % 2 else -1
        ln = 0.5 * (1 - t) ** 0.72 * min(1, 0.5 + t * 4) * R.choice((0.45, 0.75, 1.0, 1.2)) + 0.03
        x = (turn(d, s * R.uniform(0.72, 0.95)) + Vector((0, 0, R.uniform(-0.12, 0.02)))).normalized()
        side = wander(p, x, ln, 6, 0.05, -s * 0.3)
        m.tube(side, 0.004, 0.0012)
        needles(m, side, 560, 0.027)
        for j in range(int(ln / 0.042)):
            q = 0.15 + 0.8 * j / max(1, int(ln / 0.042))
            p2, d2 = at(side, q)
            s2 = 1 if j % 2 else -1
            x2 = (turn(d2, s2 * R.uniform(0.6, 0.9)) + Vector((0, 0, R.uniform(-0.3, 0.15)))).normalized()
            small = wander(p2, x2, 0.36 * ln * (1 - q) + 0.028, 3, 0.06)
            m.tube(small, 0.002, 0.001, sides=3)
            needles(m, small, 600, 0.023, k=1.05)


def tufts(m):
    """Pine: bare twigs that end in brushes of long needles."""
    main = wander(Vector((0.02, 0.02, 0)), DIAG, 1.12, 8, 0.06)
    m.tube(main, 0.013, 0.005)
    ends = [main[-4:]]
    for i in range(17):
        t = 0.16 + 0.76 * i / 16
        p, d = at(main, t)
        s = 1 if i % 2 else -1
        ln = 0.36 * math.sin(math.pi * min(1, 0.25 + t * 0.75)) ** 0.7 * R.uniform(0.4, 1.25)
        x = (turn(d, s * R.uniform(0.55, 0.95)) + Vector((0, 0, R.uniform(-0.1, 0.25)))).normalized()
        side = wander(p, x, ln, 5, 0.07, -s * 0.5)
        m.tube(side, 0.006, 0.003)
        ends.append(side)
    for e in ends:
        for i in range(330):
            t = 1 - min(0.9, 0.07 / max(0.05, (e[-1] - e[0]).length)) * R.random()
            p, d = at(e, t)
            x = Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0.2, 1))).normalized()
            x = (x * 0.9 + d * 0.55).normalized()
            m.needle(p, x, 0.085 * R.uniform(0.7, 1.1), 0.0022, green(0.8 + 0.35 * max(0, x.z)))


def twigs(m):
    def grow(p, d, l, w):
        if l < 0.03 or w < 0.0012:
            return
        pts = wander(p, d, l, 4, 0.13)
        m.tube(pts, w * 1.7, w * 1.25, (0.42, 0.37, 0.32))
        for i in range(R.choice((2, 3, 3))):
            q, e = at(pts, 1 if i == 0 else R.uniform(0.35, 0.95))
            grow(q, turn(e, R.gauss(0, 0.16) if i == 0 else R.choice((-1, 1)) * R.uniform(0.45, 0.95)), l * R.uniform(0.62, 0.84), w * (0.72 if i == 0 else 0.55))
    grow(Vector((0.02, 0.02, 0)), DIAG, 0.37, 0.011)


def fern(m):
    """One frond: pairs of feathers, each with its own little leaves."""
    main = wander(Vector((0.015, 0.015, 0)), DIAG, 1.35, 14, 0.012)
    m.tube(main, 0.007, 0.0015, (0.33, 0.36, 0.14))
    n = 25
    for i in range(n):
        t = 0.1 + 0.88 * i / n
        ln = 0.3 * math.sin(math.pi * min(1, (t * 0.82 + 0.18))) ** 0.85 + 0.012
        for s in (-1, 1):
            p, d = at(main, t + 0.008 * s)
            x = (turn(d, s * R.uniform(1.1, 1.25)) + Vector((0, 0, R.uniform(-0.14, 0.05)))).normalized()
            side = wander(p, x, ln, 5, 0.03, -s * 0.35)
            m.tube(side, 0.002, 0.0008, (0.36, 0.42, 0.17), 3)
            c = green()
            k = max(3, int(ln / 0.0155))
            for j in range(k):
                q = 0.04 + 0.95 * j / k
                for e in (-1, 1):
                    p2, d2 = at(side, q)
                    m.leaf(p2, turn(d2, e * 1.1), (Z + Vector((R.gauss(0, 0.15), R.gauss(0, 0.15), 0))).normalized(), 0.044 * (1 - q) ** 0.8 * (0.35 + ln * 1.7) + 0.006, 0.013, OVAL, tuple(v * R.uniform(0.92, 1.08) for v in c), 0.2, 0.2)


def shrub(m):
    """A young shoot: steep side shoots, full of oval leaves."""
    branch(m, 12, 0.07, 0.042, OVAL, 0.34, 0.085, 0.0, 0.75)


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 24
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 5
    s.cycles.filter_width = 1.1
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = 1024
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (1, 1, 1, 1)
    bg.inputs[1].default_value = 0.65
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 1.9
    sun.data.angle = 0.25
    sun.rotation_euler = (math.radians(-28), math.radians(24), 0)
    s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 1.0
    cam.location = (0.5, 0.5, 5)
    s.collection.objects.link(cam)
    s.camera = cam
    mat = bpy.data.materials.new("plant")
    mat.use_nodes = True
    t = mat.node_tree
    t.nodes.clear()
    col = t.nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    dif = t.nodes.new("ShaderNodeBsdfDiffuse")
    tra = t.nodes.new("ShaderNodeBsdfTranslucent")
    mix = t.nodes.new("ShaderNodeMixShader")
    mix.inputs[0].default_value = 0.3
    out = t.nodes.new("ShaderNodeOutputMaterial")
    for n in (dif, tra):
        t.links.new(col.outputs[0], n.inputs[0])
    t.links.new(dif.outputs[0], mix.inputs[1])
    t.links.new(tra.outputs[0], mix.inputs[2])
    t.links.new(mix.outputs[0], out.inputs[0])
    return s, mat


for make in (broad, birch, bough, tufts, twigs, fern, shrub):
    if ONLY and make.__name__ not in ONLY:
        continue
    s, mat = scene()
    m = Plant()
    make(m)
    lo = [min(p[i] for p in m.v) for i in (0, 1)]
    k = 0.98 / max(max(p[i] for p in m.v) - lo[i] for i in (0, 1))   # all of it into the picture
    m.v = [((p[0] - lo[0]) * k + 0.01, (p[1] - lo[1]) * k + 0.01, p[2] * k) for p in m.v]
    me = bpy.data.meshes.new("m")
    me.from_pydata(m.v, [], m.f)
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    ca.data.foreach_set("color", [x for c in m.c for x in (*c, 1.0)])
    me.materials.append(mat)
    s.collection.objects.link(bpy.data.objects.new("m", me))
    s.render.filepath = os.path.join(OUT, make.__name__ + ".png")
    bpy.ops.render.render(write_still=True)
    print("TWIG", make.__name__, len(m.f), "faces")
