"""Whole branches put together from scanned twigs, photographed from above for the trees: one PNG for every tile.

    blender -b --factory-startup -P tools/blender/twig_scans.py -- <folder for the pictures> <folder with the scans> [names]

The scans are trees of https://polyhaven.com/models (CC0, .blend with 1K pictures, each in a folder of its name):
fir_tree_01, fir_sapling_medium, pine_sapling_medium, tree_small_02, island_tree_02, shrub_04. They are not in the repository.
A branch runs from the lower left corner to the upper right one: FloraMesh folds its cards along that line.
tools/textures/make_flora.py puts the pictures together.
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1:]
OUT, SCANS, ONLY = ARGS[0], ARGS[1], ARGS[2:]
DIAG = Vector((1, 1, 0)).normalized()
Z = Vector((0, 0, 1))
R = random.Random(5)

## name: (file, objects, the way they grow)
TWIGS = {
    "fir": ("fir_tree_01", ["fir_tree_01_twig_main_a", "fir_tree_01_twig_main_b", "fir_tree_01_twig_main_c", "fir_tree_01_twig_tip_d"], "y"),
    "pine": ("pine_sapling_medium", ["pine_sapling_medium_twig_%s_LOD0" % c for c in "abcfg"], "y"),
    "oval": ("tree_small_02", ["tree_small_02_leaves_%s_LOD0" % c for c in "abc"], "y"),
    "laurel": ("island_tree_02", ["island_tree_leaves_%s_LOD0" % c for c in "abc"], "z"),
    "shoot": ("shrub_04", ["shrub_04_%s_LOD0" % c for c in "abcd"], "z"),
    "dead": ("fir_sapling_medium", ["fir_sapling_medium_dead_branches_%s" % c for c in "aehij"], "z"),
}


def turn(d, a):
    return Vector((d.x * math.cos(a) - d.y * math.sin(a), d.x * math.sin(a) + d.y * math.cos(a), d.z))


def wander(p, d, l, n, bend, bow=0.0):
    out = [p.copy()]
    for _ in range(n):
        d = turn(d, R.gauss(0, bend) + bow / n)
        p = p + d * (l / n)
        out.append(p.copy())
    return out


def at(pts, t):
    t = max(0.0, min(0.9999, t)) * (len(pts) - 1)
    i = int(t)
    return pts[i].lerp(pts[i + 1], t - i), (pts[i + 1] - pts[i]).normalized()


class Branch:
    def __init__(self, scene, twigs, wood=(0.11, 0.08, 0.055)):
        self.s, self.twigs = scene, twigs
        self.v, self.f, self.wood = [], [], wood
        self.lo, self.hi = Vector((9, 9)), Vector((-9, -9))

    def tube(self, pts, r0, r1, sides=6):
        a, n = len(self.v), len(pts)
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            x = d.cross(Vector((0.2, 0.1, 1))).normalized()
            y = d.cross(x)
            rad = r0 + (r1 - r0) * i / (n - 1)
            self.v += [tuple(p + (x * math.cos(6.2832 * s / sides) + y * math.sin(6.2832 * s / sides)) * rad) for s in range(sides)]
        for i in range(n - 1):
            for s in range(sides):
                t = (s + 1) % sides
                self.f.append((a + i * sides + s, a + i * sides + t, a + (i + 1) * sides + t, a + (i + 1) * sides + s))
        self.grow(pts)

    def grow(self, pts):
        for p in pts:
            self.lo = Vector(map(min, self.lo, p.xy))
            self.hi = Vector(map(max, self.hi, p.xy))

    def twig(self, p, d, l, roll=0.35):
        """One scanned twig of length l, with its foot at p."""
        me, long_, some = R.choice(self.twigs)
        o = bpy.data.objects.new("t", me)
        d = d.normalized()
        x = d.cross(Z).normalized()
        m = Matrix((x, d, x.cross(d))).transposed() @ Matrix.Rotation(R.gauss(0, roll), 3, "Y")
        if R.random() < 0.5:
            m = m @ Matrix.Diagonal((-1, 1, 1))
        o.matrix_world = Matrix.Translation(p) @ (m * (l / long_)).to_4x4()
        self.s.collection.objects.link(o)
        self.grow([o.matrix_world @ q for q in some])


def conifer(b, sides, l, wide, gap, spread=(0.75, 1.0), bow=0.35, naked=0.06, length=1.2):
    """A bough of a fir: side branches that get shorter towards the tip, all of them set with twigs."""
    main = wander(Vector((0, 0, 0)), DIAG, length, 12, 0.025)
    b.tube(main, 0.0075, 0.0025)
    for i in range(sides):
        t = naked + (0.94 - naked) * i / (sides - 1)
        p, d = at(main, t)
        s = 1 if i % 2 else -1
        ln = wide * (1 - t) ** 0.72 * min(1, 0.45 + t * 3) * R.choice((0.5, 0.8, 1.0, 1.2)) + 0.03
        x = (turn(d, s * R.uniform(*spread)) + Vector((0, 0, R.uniform(-0.1, 0.1)))).normalized()
        side = wander(p, x, ln, 6, 0.05, -s * bow)
        b.tube(side, 0.0045, 0.0015)
        n = max(1, int(ln / gap))
        for j in range(n):
            q, e = at(side, 0.1 + 0.85 * j / n)
            k = 1 if j % 2 else -1
            b.twig(q + Vector((0, 0, R.uniform(-0.02, 0.03))), turn(e, k * R.uniform(0.35, 0.85)) + Vector((0, 0, R.uniform(-0.25, 0.1))), l * R.uniform(0.7, 1.15) * (1 - 0.3 * t))
        q, e = at(side, 0.93)
        b.twig(q, e, l * R.uniform(0.85, 1.1) * (1 - 0.3 * t))
    for j in range(7):
        q, e = at(main, 0.5 + 0.49 * j / 6)
        b.twig(q + Vector((0, 0, 0.02)), turn(e, R.gauss(0, 0.25)), l * 0.9)


def leafy(b, sides, l, wide, gap, spread=(0.5, 1.05)):
    """A branch of a broad-leaved tree: side branches of very different length, with air in between."""
    main = wander(Vector((0, 0, 0)), DIAG, 1.15, 10, 0.08)
    b.tube(main, 0.011, 0.002)
    for i in range(sides):
        t = 0.1 + 0.8 * i / (sides - 1) + R.uniform(-0.02, 0.02)
        p, d = at(main, t)
        s = 1 if i % 2 else -1
        ln = wide * math.sin(math.pi * min(1, 0.22 + t * 0.8)) ** 0.7 * R.choice((0.5, 0.8, 1.05, 1.25))
        x = (turn(d, s * R.uniform(*spread)) + Vector((0, 0, R.uniform(-0.2, 0.2)))).normalized()
        side = wander(p, x, ln, 6, 0.13, -s * 0.35)
        b.tube(side, 0.0048, 0.0014)
        n = max(2, int(ln / gap))
        for j in range(n):
            q, e = at(side, 0.15 + 0.8 * (j + R.random() * 0.5) / n)
            k = 1 if j % 2 else -1
            b.twig(q + Vector((0, 0, R.uniform(-0.05, 0.05))), turn(e, k * R.uniform(0.4, 1.1)) + Vector((0, 0, R.uniform(-0.35, 0.35))), l * R.uniform(0.75, 1.2), 0.5)
        q, e = at(side, 0.95)
        b.twig(q, e, l, 0.5)
    for j in range(5):
        q, e = at(main, 0.62 + 0.37 * j / 4)
        b.twig(q, turn(e, R.gauss(0, 0.4)), l, 0.5)


def dead(b):
    main = wander(Vector((0, 0, 0)), DIAG, 0.75, 8, 0.09)
    b.tube(main, 0.016, 0.004)
    for i in range(13):
        p, d = at(main, 0.15 + 0.84 * i / 12)
        b.twig(p, turn(d, (1 if i % 2 else -1) * R.uniform(0.35, 1.0)), R.uniform(0.22, 0.5) * (1.1 - 0.4 * i / 12), 1.0)


TILES = {
    "bough": ("fir", lambda b: conifer(b, 26, 0.23, 0.5, 0.085)),
    "bough2": ("fir", lambda b: conifer(b, 20, 0.27, 0.42, 0.1, (0.6, 0.85), 0.2)),
    "bough3": ("fir", lambda b: conifer(b, 15, 0.25, 0.55, 0.13, (0.8, 1.15), 0.5, naked=0.2)),
    "tufts": ("pine", lambda b: conifer(b, 13, 0.3, 0.6, 0.12, (0.6, 1.05), 0.3, naked=0.18, length=0.85)),
    "tufts2": ("pine", lambda b: conifer(b, 10, 0.34, 0.6, 0.15, (0.6, 1.1), 0.3, naked=0.2, length=0.8)),
    "broad": ("laurel", lambda b: leafy(b, 13, 0.15, 0.42, 0.07)),
    "broad2": ("laurel", lambda b: leafy(b, 11, 0.14, 0.48, 0.075)),
    "birch": ("oval", lambda b: leafy(b, 14, 0.25, 0.4, 0.095)),
    "birch2": ("oval", lambda b: leafy(b, 10, 0.23, 0.46, 0.1)),
    "shrub": ("shoot", lambda b: leafy(b, 11, 0.36, 0.34, 0.11, (0.35, 0.8))),
    "dead": ("dead", dead),
}


def scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 14
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 5
    s.cycles.transparent_max_bounces = 32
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
    bg.inputs[1].default_value = 0.75
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.2
    sun.data.angle = 0.25
    sun.rotation_euler = (math.radians(-28), math.radians(24), 0)
    s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    s.collection.objects.link(cam)
    s.camera = cam
    return s


def load(s, name):
    """The meshes of scanned twigs with everything that their nodes make, foot at the origin, growing along +Y."""
    file, names, way = TWIGS[name]
    with bpy.data.libraries.load(os.path.join(SCANS, file, file + ".blend"), link=False) as (src, dst):
        dst.objects = [n for n in names if n in src.objects]
    out = []
    for o in dst.objects:
        s.collection.objects.link(o)
        o.matrix_world = Matrix()
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    for i in deps.object_instances:
        own = i.parent.original if i.is_instance and i.parent else i.object.original
        if own not in dst.objects[:] or i.object.type != "MESH" or not len(i.object.data.polygons):
            continue
        me = bpy.data.meshes.new_from_object(i.object)
        me.transform(i.matrix_world)
        out.append(me)
    res = []
    for me in out:
        if way == "z":
            me.transform(Matrix.Rotation(-math.pi / 2, 4, "X"))
        far = max((v.co for v in me.vertices), key=lambda c: c.length)
        if way == "z":   # some of them lean a lot
            me.transform(Matrix.Rotation(math.atan2(far.x, far.y) * 0.8, 4, "Z"))
        pts = [v.co.copy() for v in me.vertices]
        res.append((me, max(p.y for p in pts), pts[::max(1, len(pts) // 60)]))
        print("TWIG", name, len(me.polygons), round(res[-1][1], 2), flush=True)
    for o in dst.objects:
        bpy.data.objects.remove(o)
    return res


for tile, (name, make) in TILES.items():
    if ONLY and tile not in ONLY:
        continue
    R.seed(tile)
    s = scene()
    b = Branch(s, load(s, name))
    make(b)
    me = bpy.data.meshes.new("wood")
    me.from_pydata(b.v, [], b.f)
    mat = bpy.data.materials.new("wood")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*b.wood, 1)
    bsdf.inputs["Roughness"].default_value = 1
    me.materials.append(mat)
    s.collection.objects.link(bpy.data.objects.new("wood", me))
    size = max(b.hi.x - b.lo.x, b.hi.y - b.lo.y) * 1.0
    s.camera.data.ortho_scale = size
    s.camera.location = (b.lo.x + size / 2, b.lo.y + size / 2, 5)
    s.render.filepath = os.path.join(OUT, tile + ".png")
    bpy.ops.render.render(write_still=True)
    print("TILE", tile, flush=True)
