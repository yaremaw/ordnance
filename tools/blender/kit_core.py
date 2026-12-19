"""Geometry core of the modelling kit: faces, primitives, baked occlusion, export.

Every model is made of primitives with a colour and a surface layer. Per vertex data:
  colour  flat colour with ambient occlusion multiplied in (sRGB)
  UV      metres on the surface: u horizontal, v uphill. Textures therefore keep their real size
  UV2     x = layer of assets/textures/surf_*.png, y = random number per part, or above 1 the hub of the wheel it belongs to
Glass is different: UV runs 0..1 over the pane, UV2.x = columns * 16 + rows of the glazing (0 = lamp).
Five materials cover the whole game:
  body  - everything static, shaders/body.gdshader
  paint - military paint with camouflage, tinted by specification
  glass - windows and lamps, lit at night, shaders/glass.gdshader
  hot   - permanently glowing parts (furnace, beacons)
  leaf  - foliage cards cut out of assets/textures/leaves.png, UV2.x = how much the wind moves them
"""
import math
import random

import os
import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

LAYERS = ["plain", "sheet", "brick", "conc", "seam", "metal", "bitumen", "wood", "army", "track", "rust",
          "yard", "roller", "louver", "tiles", "canvas", "brickw", "plaster", "panel", "diamond", "ballast", "render"]
SIZES = [2, 2, 1.6, 4, 4, 2, 6, 2, 3, 2, 2, 4, 2, 1, 2, 1, 1.5, 4, 6, 1, 1.5, 4]
L = {n: i for i, n in enumerate(LAYERS)}
MATS = ["body", "paint", "glass", "hot", "leaf"]
UP = Vector((0, 0, 1))

BUILDING = [False]   # build_models sets it while a building is made: rounded corners, windows set back in the wall

# name -> (hex, surface layer). Clean but calm: the muted greys, browns and faded paint of the Soviet Far East (user, 2026-12-17)
C = {
    "conc": ("7c7266", "conc"), "concd": ("655c51", "conc"), "concl": ("8c8174", "conc"),
    "slab": ("7f7264", "yard"), "pour": ("7a736a", "yard"), "pourd": ("6a645c", "yard"), "slabl": ("928677", "yard"), "slabd": ("6f6355", "yard"),
    "white": ("b9b8b0", "sheet"), "siding": ("857e76", "sheet"), "blue": ("535a5e", "sheet"),
    "green": ("52533c", "sheet"), "sand": ("9a917c", "sheet"), "red": ("673e2f", "sheet"), "dark": ("4b5053", "plain"),
    "brick": ("6f422f", "brick"), "brickl": ("7d4e3a", "brick"), "brickd": ("4f3c33", "brick"),
    "roof": ("767370", "seam"), "roofl": ("838282", "seam"), "roofr": ("6e6058", "seam"), "tile": ("7a5c4d", "tiles"),
    "tiled": ("5b4d47", "tiles"), "felt": ("43403d", "bitumen"), "feltl": ("514d4a", "bitumen"),
    "steel": ("6a655d", "metal"), "steell": ("7a6e63", "metal"), "galv": ("8a8784", "metal"),
    "black": ("222426", "plain"), "rubber": ("232324", "plain"), "track": ("4a4641", "track"),
    "yellow": ("9f8f5f", "plain"), "orange": ("86664f", "plain"), "wood": ("7a6a58", "wood"), "woodd": ("554439", "wood"),
    "olive": ("575d42", "army"), "sandbag": ("a3936f", "canvas"), "tarp": ("565b42", "canvas"), "dirt": ("6e5a45", "ballast"),
    "rust": ("673e2f", "rust"), "plain": ("c9cbc7", "army"), "smooth": ("a3a6a2", "plain"), "grey": ("868b8d", "plain"),
    "maching": ("5d5f4a", "plain"), "machineb": ("6a7781", "plain"), "machinew": ("9ea39f", "plain"),
    "ledge": ("8f8c80", "plain"), "frame": ("cfccbd", "plain"), "framed": ("54554f", "plain"),
    "signal": ("56667a", "plain"), "warn": ("6a4234", "plain"), "roller": ("78736d", "roller"), "rollerd": ("4a4744", "roller"),
    "rollerg": ("5d5e43", "roller"), "rollerb": ("4f5355", "roller"), "grille": ("6f716b", "louver"), "grilled": ("33373a", "louver"),
    "leaf": ("4d6130", "canvas"), "leaf2": ("5b7038", "canvas"), "trunk": ("5b4a39", "wood"), "rock": ("746a5f", "conc"),
    "skin": ("b98d6c", "plain"), "hivis": ("d0a526", "canvas"), "denim": ("3a4656", "canvas"),
    "uniform": ("525a3f", "canvas"), "navy": ("77848b", "army"), "deck": ("51585d", "army"),
    "hullred": ("6f372f", "army"), "copper": ("a0653f", "metal"), "brass": ("b4904a", "metal"),
    # white brick, plaster that comes off the bricks, precast panels of 6 x 1.2 m, chequer plate, ballast, sound plaster
    "gate": ("6f6a63", "plain"), "brickw": ("a08460", "brickw"), "brickg": ("8c7455", "brickw"), "plaster": ("827e7b", "plaster"), "plastery": ("bea589", "plaster"),
    "panel": ("998e81", "panel"), "panell": ("a69e94", "panel"), "paneld": ("837667", "panel"), "panelb": ("88877f", "panel"),
    "diamond": ("75787a", "diamond"), "ballast": ("6e675e", "ballast"), "render": ("8a8580", "render"), "rendery": ("b9a283", "render"),
    "renderg": ("717762", "render"), "renderp": ("9a8476", "render"), "renderw": ("c2b6a2", "render"), "plinth": ("6d655c", "render"),
    "coal": ("232221", "ballast"), "pcb": ("2d6b4a", "plain"), "cream": ("aaa48e", "plain"), "grass": ("566236", "plain"),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def _overlap(a, b):
    """Area that two convex polygons have in common."""
    def area(p):
        return sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p))) / 2
    s = 1 if area(b) > 0 else -1
    for i in range(len(b)):
        (x0, y0), (x1, y1) = b[i], b[(i + 1) % len(b)]
        out = []
        for k in range(len(a)):
            p, q = a[k], a[(k + 1) % len(a)]
            fp = s * ((x1 - x0) * (p[1] - y0) - (y1 - y0) * (p[0] - x0))
            fq = s * ((x1 - x0) * (q[1] - y0) - (y1 - y0) * (q[0] - x0))
            if fp >= 0:
                out.append(p)
            if fp * fq < 0:
                u = fp / (fp - fq)
                out.append((p[0] + (q[0] - p[0]) * u, p[1] + (q[1] - p[1]) * u))
        a = out
        if len(a) < 3:
            return 0.0
    return abs(area(a))


class Part:
    """One exported object (static body or an animated child)."""

    def __init__(self, name, origin=(0, 0, 0)):
        self.name = name
        self.origin = Vector(origin)
        self.bm = bmesh.new()
        lay = self.bm.loops.layers
        self.col = lay.float_color.new("Col")
        self.uv = lay.uv.new("UV")
        self.uv2 = lay.uv.new("UV2")
        self.nrm = lay.float_vector.new("nrm")
        self.prim = self.bm.faces.layers.int.new("prim")   # which box, tube or hull a face belongs to, see Core.trim
        self.col, self.uv, self.uv2 = lay.float_color["Col"], lay.uv["UV"], lay.uv["UV2"]


def piece(fn):
    """All faces made inside one call of a primitive belong to one piece: trim() keeps or drops a piece as a whole."""
    def run(self, *a, **k):
        if self._depth == 0:
            self.prim_id += 1
        self._depth += 1
        try:
            return fn(self, *a, **k)
        finally:
            self._depth -= 1
    run.__name__, run.__doc__ = fn.__name__, fn.__doc__
    return run


class Core:
    prim_id = 0
    _depth = 0

    def __init__(self, name, ao_ground=True, ao=True):
        self.name = name
        self.parts = {}
        self.ao_ground = ao_ground
        self.ao = ao
        self.rnd = random.Random(name)
        self.seed = 0.5
        self.part("body")
        self.xf = Matrix.Identity(4)
        self.solids = []  # simple shapes the game uses for collisions
        self.notes = []  # what the game has to know: work places, conveyor lines, crane runs

    # -- structure -----------------------------------------------------------
    def part(self, name, origin=(0, 0, 0)):
        if name not in self.parts:
            self.parts[name] = Part(name, origin)
        self.cur = self.parts[name]
        return self

    def note(self, kind, x=0, y=0, z=0, rz=0, **more):
        """Remembers a place in game coordinates (y up, -z ahead)."""
        p = self.xf @ Vector((x, y, z))
        a = self.xf.to_euler().z + math.radians(rz)
        self.notes.append({"k": kind, "p": [round(p.x, 2), round(p.z, 2), round(-p.y, 2)], "a": round(a, 3), **more})
        return self

    def _solid(self, pts):
        """Remembers the box around some points of the current local frame, or their hull when it is not a box."""
        if self.cur.name not in ("body", "shell", "inside", "plate"):
            return
        pts = [Vector(p) for p in pts]
        lo = Vector([min(p[i] for p in pts) for i in range(3)])
        hi = Vector([max(p[i] for p in pts) for i in range(3)])
        d = hi - lo
        wide = max(d.x, d.y)
        if wide < 0.22 or d.x * d.y * d.z < 0.02 or (lo.z > 2.6 and wide < 5):
            return
        c = self.xf @ ((lo + hi) / 2)
        a = self.xf.to_euler().z
        slant = len(pts) <= 16 and wide > 1.2 and any(min(p.x - lo.x, hi.x - p.x) + min(p.y - lo.y, hi.y - p.y) + min(p.z - lo.z, hi.z - p.z) > 0.12 for p in pts)
        e = {"b": [round(v, 2) for v in (c.x, c.z, -c.y, d.x, d.z, d.y)] + [round(a, 3)]}
        if slant:
            e["h"] = [round(v, 2) for p in pts for q in (self.xf @ p,) for v in (q.x, q.z, -q.y)]
        if self.cur.name == "shell":   # walls above the doors and the roof: nothing that stands in the way on the floor
            e["s"] = 1
        self.solids.append(e)

    def spinning(self, y, z):
        """Faces made from now on turn around an axle along x at y, z. spinning(None, 0) ends it."""
        self.seed = 0.5 if y is None else round((y + 10) * 50) * 256 + round(z * 100)
        return self

    def at(self, x=0, y=0, z=0, rz=0):
        self.xf = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
        return self

    def push(self, x, y, z=0, rz=0):
        """Local frame for a sub-object. Returns the old frame, give it back with pop()."""
        old = self.xf
        self.xf = old @ Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, "Z")
        return old

    def pop(self, old):
        self.xf = old
        return self

    def _face(self, pts, c, mat="body", layer=None, nrm=None, uv=None, glass=None):
        """One polygon. nrm: normals per corner, uv: own mapping in metres, glass: columns * 16 + rows."""
        hexv, lay = C[c] if c in C else (c, "plain")
        lay = L[layer or lay]
        p = [self.xf @ Vector(q) for q in pts]
        n = Vector((0, 0, 0))
        for a, b in zip(p[1:], p[2:]):
            n += (a - p[0]).cross(b - p[0])
        if n.length < 1e-9:
            return self
        n.normalize()
        f = self.cur.bm.faces.new([self.cur.bm.verts.new(q) for q in p])
        f.material_index = MATS.index(mat)
        if self._depth == 0:
            self.prim_id += 1
        f[self.cur.prim] = self.prim_id
        t = Vector((1, 0, 0)) if abs(n.z) > 0.98 else UP.cross(n).normalized()
        b = n.cross(t)
        col = (*rgb(hexv), 1)
        rot = self.xf.to_3x3()
        for i, lp in enumerate(f.loops):
            lp[self.cur.col] = col
            if glass is not None:
                lp[self.cur.uv].uv = ((0, 0), (1, 0), (1, 1), (0, 1))[i] if len(p) == 4 else (0.5, 0.5)
                lp[self.cur.uv2].uv = (glass, self.seed)
            else:
                lp[self.cur.uv].uv = uv[i] if uv else (p[i].dot(t), p[i].dot(b))
                lp[self.cur.uv2].uv = (lay, self.seed)
            lp[self.cur.nrm] = (rot @ nrm[i]).normalized() if nrm else n
        return self

    @piece
    def quad(self, a, b, c_, d, col, mat="body", step=2.6, panes=None):
        """Quad from the lower left corner counter-clockwise, subdivided so that occlusion has somewhere to live."""
        a, b, c_, d = map(Vector, (a, b, c_, d))
        w, h = max((b - a).length, (c_ - d).length), max((d - a).length, (c_ - b).length)
        if mat == "glass":
            if panes is None:
                panes = max(1, min(15, round(w / 1.1))) * 16 + max(1, min(15, round(h / 1.1)))
            self._face([a, b, c_, d], col, mat, glass=panes)
            return self
        nu, nv = max(1, min(10, math.ceil(w / step))), max(1, min(10, math.ceil(h / step)))

        def p(u, v):
            return a.lerp(b, u).lerp(d.lerp(c_, u), v)
        for i in range(nu):
            for j in range(nv):
                self._face([p(i / nu, j / nv), p((i + 1) / nu, j / nv),
                            p((i + 1) / nu, (j + 1) / nv), p(i / nu, (j + 1) / nv)], col, mat)
        return self

    # -- primitives ----------------------------------------------------------
    @piece
    def box(self, x, y, z, sx, sy, sz, c, mat="body", top=None, bottom=False, step=2.6):
        """Box centred on x,y with its base at z."""
        x0, x1, y0, y1, z0, z1 = x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2, z, z + sz
        self._solid([(x0, y0, z0), (x1, y1, z1)])

        def q(a, b, c_, d, col):
            self.quad(a, b, c_, d, col, mat, step)
        r = min(0.07, min(sx, sy) * 0.18) if BUILDING[0] and mat != "glass" and min(sx, sy) >= 0.14 and sz >= 0.25 else 0
        if r > 0.004:   # the upright edges are rounded: they catch the light like real corners do
            q((x0 + r, y0, z0), (x1 - r, y0, z0), (x1 - r, y0, z1), (x0 + r, y0, z1), c)
            q((x1 - r, y1, z0), (x0 + r, y1, z0), (x0 + r, y1, z1), (x1 - r, y1, z1), c)
            q((x0, y1 - r, z0), (x0, y0 + r, z0), (x0, y0 + r, z1), (x0, y1 - r, z1), c)
            q((x1, y0 + r, z0), (x1, y1 - r, z0), (x1, y1 - r, z1), (x1, y0 + r, z1), c)
            X_, Y_ = Vector((1, 0, 0)), Vector((0, 1, 0))
            for (pa, na), (pb, nb) in ((((x0, y0 + r), -X_), ((x0 + r, y0), -Y_)), (((x1 - r, y0), -Y_), ((x1, y0 + r), X_)),
                                       (((x1, y1 - r), X_), ((x1 - r, y1), Y_)), (((x0 + r, y1), Y_), ((x0, y1 - r), -X_))):
                k = max(1, min(10, math.ceil(sz / step)))
                for i in range(k):
                    za, zb = z0 + sz * i / k, z0 + sz * (i + 1) / k
                    self._face([(*pa, za), (*pb, za), (*pb, zb), (*pa, zb)], c, mat, nrm=[na, nb, nb, na])
            t = top or c
            q((x0 + r, y0, z1), (x1 - r, y0, z1), (x1 - r, y1, z1), (x0 + r, y1, z1), t)
            self._face([(x0, y0 + r, z1), (x0 + r, y0, z1), (x0 + r, y1, z1), (x0, y1 - r, z1)], t, mat)
            self._face([(x1 - r, y0, z1), (x1, y0 + r, z1), (x1, y1 - r, z1), (x1 - r, y1, z1)], t, mat)
            if bottom:
                q((x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0), c)
            return self
        q((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), c)
        q((x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1), c)
        q((x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1), c)
        q((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1), c)
        q((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), top or c)
        if bottom:
            q((x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0), c)
        return self

    @piece
    def hull(self, pts, c, mat="body", bev=None):
        """Convex hull of a point cloud with softened edges: armour, ship sections, rocks."""
        self._solid(pts)
        if bev is None:
            bev = 0.03 if mat == "paint" else 0.0
        bm = bmesh.new()
        for p in pts:
            bm.verts.new(p)
        bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.dissolve_limit(bm, angle_limit=0.02, verts=bm.verts, edges=bm.edges)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.normal_update()
        if bev <= 0:
            for f in bm.faces:
                self._face([v.co.copy() for v in f.verts], c, mat)
            bm.free()
            return self
        big = [f.normal.copy() for f in bm.faces]
        sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.12]
        bmesh.ops.bevel(bm, geom=sharp, offset=bev, offset_type="OFFSET", segments=1, profile=0.5,
                        affect="EDGES", clamp_overlap=True)
        bm.normal_update()
        flat = {f for f in bm.faces if any(f.normal.dot(n) > 0.9995 for n in big)}
        for f in bm.faces:
            nr = None
            if f not in flat:
                # bevel faces borrow the normal of the large neighbour, which shades them like a round edge
                nr = []
                for v in f.verts:
                    near = [g for g in v.link_faces if g in flat]
                    nr.append(max(near, key=lambda g: g.calc_area()).normal.copy() if near else f.normal.copy())
            self._face([v.co.copy() for v in f.verts], c, mat, nrm=nr)
        bm.free()
        return self

    def cbox(self, x, y, z, sx, sy, sz, c, ch=0.1, mat="body"):
        """Box with bevelled edges."""
        hx, hy = sx / 2, sy / 2
        return self.hull([(x + a * hx, y + b * hy, z + k * sz) for a in (-1, 1) for b in (-1, 1) for k in (0, 1)], c, mat, ch)

    @piece
    def tube(self, p0, p1, r, c, r2=None, seg=12, mat="body", caps=True, smooth=True, layer=None):
        """Cylinder / cone between two points."""
        p0, p1 = Vector(p0), Vector(p1)
        r2 = r if r2 is None else r2
        ln = (p1 - p0).length
        if ln < 1e-6:
            return self
        if r > 0.3 and seg >= 10:
            seg = max(seg, min(32, int(10 + r * 8)))
        d = (p1 - p0) / ln
        if abs(d.z) < 0.1 or abs(d.z) > 0.97:
            e = Vector([math.sqrt(max(0.0, 1 - q * q)) * max(r, r2) * (0.9 if abs(d.z) > 0.97 else 1) for q in d])
            self._solid([(min(p0[i], p1[i]) - e[i], max(p0[i], p1[i]) + e[i])[k] for i in range(3)] for k in (0, 1))
        u = Vector((1, 0, 0)) if abs(d.z) > 0.99 else d.orthogonal().normalized()
        v = d.cross(u)
        ang = [2 * math.pi * i / seg for i in range(seg + 1)]
        dirs = [u * math.cos(t) + v * math.sin(t) for t in ang]
        nrm = [(q + d * ((r - r2) / ln)).normalized() for q in dirs]
        lay = layer or (C[c][1] if c in C else "plain")
        if lay == "sheet":
            lay = "plain"
        rows = max(1, min(6, math.ceil(ln / 3)))
        stand = abs(d.z) > 0.5
        rm = max(r, r2)
        for j in range(rows):
            k0, k1 = j / rows, (j + 1) / rows
            a0, a1 = p0.lerp(p1, k0), p0.lerp(p1, k1)
            q0, q1 = r + (r2 - r) * k0, r + (r2 - r) * k1
            for i in range(seg):
                co = [a0 + dirs[i] * q0, a0 + dirs[i + 1] * q0, a1 + dirs[i + 1] * q1, a1 + dirs[i] * q1]
                uv = [(ang[i] * rm, k0 * ln), (ang[i + 1] * rm, k0 * ln), (ang[i + 1] * rm, k1 * ln), (ang[i] * rm, k1 * ln)]
                if not stand:
                    uv = [(b, a) for a, b in uv]
                nn = [nrm[i], nrm[i + 1], nrm[i + 1], nrm[i]] if smooth else None
                if q1 < 1e-4:
                    co, uv, nn = co[:3], uv[:3], nn[:3] if nn else None
                self._face(co, c, mat, lay, nn, uv)
        if caps:
            self._face([p0 + q * r for q in reversed(dirs[:-1])], c, mat, layer=lay)
            if r2 > 1e-4:
                self._face([p1 + q * r2 for q in dirs[:-1]], c, mat, layer=lay)
        return self

    def cyl(self, x, y, z, r, h, c, r2=None, seg=14, mat="body", layer=None):
        return self.tube((x, y, z), (x, y, z + h), r, c, r2, seg, mat, layer=layer)

    @piece
    def pipe(self, pts, r, c, seg=8, flange=0.0):
        for a, b in zip(pts, pts[1:]):
            self.tube(a, b, r, c, seg=seg, caps=False)
            if flange:
                a, b = Vector(a), Vector(b)
                n = max(1, int((b - a).length / flange))
                d = (b - a).normalized() * 0.05
                for i in range(n + 1):
                    p = a.lerp(b, i / n)
                    self.tube(p - d, p + d, r * 1.35, c, seg=seg)
        for p in pts[1:-1]:
            self.ball(p[0], p[1], p[2], r * 1.02, c, seg, 6)
        return self

    @piece
    def ball(self, x, y, z, r, c, seg=12, rings=8, sz=1.0, mat="body", half=False, layer="plain"):
        cen = Vector((x, y, z))
        rows = []
        for j in range(0 if half else -rings // 2, rings // 2 + 1):
            a = math.pi * j / rings
            row = []
            for i in range(seg + 1):
                t = 2 * math.pi * i / seg
                q = Vector((math.cos(a) * math.cos(t), math.cos(a) * math.sin(t), math.sin(a)))
                row.append((cen + Vector((q.x * r, q.y * r, q.z * r * sz)),
                            Vector((q.x, q.y, q.z / max(sz, 0.1))).normalized(), (t * r, a * r)))
            rows.append(row)
        for r0, r1 in zip(rows, rows[1:]):
            for i in range(seg):
                q = [r0[i], r0[i + 1], r1[i + 1], r1[i]]
                if (q[2][0] - q[3][0]).length < 1e-6:
                    q = q[:3]
                elif (q[0][0] - q[1][0]).length < 1e-6:
                    q = q[1:]
                self._face([k[0] for k in q], c, mat, layer, [k[1] for k in q], [k[2] for k in q])
        return self

    # -- finish --------------------------------------------------------------
    def unstack(self):
        """Faces that lie in the same plane on top of each other flicker in stripes. The one that was made later comes
        forward by a few millimetres. Every face has its own corners, so nothing else moves."""
        groups = {}
        k = 0
        for p in self.parts.values():
            moves = "moves" if p.name not in ("body", "inside", "shell", "plate") else "still"
            for f in p.bm.faces:
                f.normal_update()
                n = f.normal
                k += 1
                if n.length > 0.5:
                    groups.setdefault((p.name if moves == "moves" else "", round(n.x, 2) + 0.0, round(n.y, 2) + 0.0, round(n.z, 2) + 0.0), []).append((k, f))
        for key, faces in groups.items():
            n = Vector(key[1:]).normalized()
            t = Vector((1, 0, 0)) if abs(n.z) > 0.98 else UP.cross(n).normalized()
            b = n.cross(t)
            bins = {}
            level = {}
            for k, f in sorted(faces, key=lambda q: q[0]):
                pts = [(v.co.dot(t), v.co.dot(b)) for v in f.verts]
                d = sum(v.co.dot(n) for v in f.verts) / len(pts)
                x0, x1 = min(q[0] for q in pts), max(q[0] for q in pts)
                y0, y1 = min(q[1] for q in pts), max(q[1] for q in pts)
                up = 0
                around = [(i, j) for i in range(int(x0 // 2.5), int(x1 // 2.5) + 1) for j in range(int(y0 // 2.5), int(y1 // 2.5) + 1)]
                seen = set()
                for c in around:
                    for o in bins.get(c, ()):
                        if o[0] in seen or abs(o[1] - d) > 0.0035 or o[3] < x0 + 0.004 or o[2] > x1 - 0.004 or o[5] < y0 + 0.004 or o[4] > y1 - 0.004:
                            continue
                        seen.add(o[0])
                        if o[7] >= up and _overlap(pts, o[6]) > 0.0008:
                            up = o[7] + 1
                for c in around:
                    bins.setdefault(c, []).append((k, d, x0, x1, y0, y1, pts, up))
                if up:
                    level[f] = min(up, 4)
            for f, up in level.items():
                for v in f.verts:
                    v.co += n * 0.005 * up

    def bake_ao(self, rays=26, dist=6.0, floor=0.36):
        if "shell" in self.parts:  # the inside of a hall is seen without its roof
            everything = self.parts
            for group in (("shell",), [k for k in everything if k != "shell"]):
                self.parts = {k: everything[k] for k in group}
                self._bake(rays, dist, floor)
            self.parts = everything
        else:
            self._bake(rays, dist, floor)

    def _bake(self, rays, dist, floor):
        verts, polys = [], []
        for p in self.parts.values():
            base = len(verts)
            p.bm.verts.index_update()
            verts += [v.co.copy() for v in p.bm.verts]
            polys += [[base + v.index for v in f.verts] for f in p.bm.faces]
        ext = max(v.length for v in verts)
        if self.ao_ground:
            b = len(verts)
            verts += [Vector(q) for q in ((-150, -150, 0), (150, -150, 0), (150, 150, 0), (-150, 150, 0))]
            polys.append([b, b + 1, b + 2, b + 3])
        tree = BVHTree.FromPolygons(verts, polys)
        dirs = []
        for i in range(rays):
            z = (i + 0.5) / rays
            r = math.sqrt(1 - z * z)
            dirs.append(Vector((r * math.cos(i * 2.39996), r * math.sin(i * 2.39996), z)))
        dist = min(dist, ext * 0.7)
        cache = {}
        total = sum(d.z for d in dirs)
        for p in self.parts.values():
            for f in p.bm.faces:
                n = f.loops[0][p.nrm].copy() if len(f.verts) < 3 else f.normal.copy()
                if n.length < 0.5:
                    f.normal_update()
                    n = f.normal.copy()
                if n.length < 0.5 or f.material_index in (2, 4):
                    continue
                q = UP.rotation_difference(n)
                cen = f.calc_center_median()
                for lp in f.loops:
                    co = lp.vert.co
                    key = (round(co.x, 2), round(co.y, 2), round(co.z, 2), round(n.x, 1), round(n.y, 1), round(n.z, 1))
                    ao = cache.get(key)
                    if ao is None:
                        o = co.lerp(cen, 0.06) + n * 0.03
                        occ = 0.0
                        for d in dirs:
                            hit = tree.ray_cast(o, q @ d, dist)
                            if hit[0] is not None:
                                occ += d.z * (1 - hit[3] / dist) ** 0.7
                        ao = cache[key] = max(floor, 1 - occ / total * 0.95) ** 0.5  # the game squares it again with the gamma
                    col = lp[p.col]
                    lp[p.col] = (col[0] * ao, col[1] * ao, col[2] * ao, 1)

    def trim(self, x, y, w, d, grow=0.7):
        """Keeps only what lies on the house at x, y (w wide, d deep, plus grow) and moves it to the middle of the model."""
        x0, x1, y0, y1 = x - w / 2 - grow, x + w / 2 + grow, y - d / 2 - grow, y + d / 2 + grow
        inside = lambda px, py: x0 <= px <= x1 and y0 <= py <= y1
        # a box or tube that reaches out goes as a whole: half of one would hang in the air (user, 2026-12-17)
        bad = {f[p.prim] for p in self.parts.values() for f in p.bm.faces if not all(inside(v.co.x, v.co.y) for v in f.verts)}
        if bad and os.environ.get("TRIM_REPORT"):
            box = {}
            for p in self.parts.values():
                for f in p.bm.faces:
                    if f[p.prim] in bad:
                        for v in f.verts:
                            q = box.setdefault(f[p.prim], [9e9, 9e9, 9e9, -9e9, -9e9, -9e9])
                            for i in range(3):
                                q[i], q[i + 3] = min(q[i], v.co[i]), max(q[i + 3], v.co[i])
            big = [q for q in box.values() if q[5] - q[2] > 2.0 or max(q[3] - q[0], q[4] - q[1]) > 2.5]
            print("TRIM", self.name, len(bad), "cut,", len(big), "big:", " ".join("(%.1f,%.1f %.1fx%.1fx%.1f)" % ((q[0] + q[3]) / 2, (q[1] + q[4]) / 2, q[3] - q[0], q[4] - q[1], q[5] - q[2]) for q in big[:8]))
        for p in self.parts.values():
            o = p.origin
            gone = [f for f in p.bm.faces if f[p.prim] in bad]
            bmesh.ops.delete(p.bm, geom=gone, context="FACES")
            bmesh.ops.translate(p.bm, verts=p.bm.verts, vec=Vector((-x, -y, 0)))
            p.origin = Vector((o.x - x, o.y - y, o.z))
        front = -(y - d / 2)
        keep = []
        for e in self.notes:
            q = e["p"]
            if not inside(q[0], -q[2]) or (e["k"] == "door" and abs(q[2] - front) > 0.8):
                continue
            q[0], q[2] = round(q[0] - x, 2), round(q[2] + y, 2)
            xz = lambda v: [round(v[0] - x, 2), round(v[1] + y, 2)]
            xyz = lambda v: [round(v[0] - x, 2), v[1], round(v[2] + y, 2)]
            if "to" in e and e["k"] == "walk":
                e["to"] = xz(e["to"])
            if e["k"] == "flow" and "pts" in e:
                e["pts"] = [xyz(v) for v in e["pts"]]
            if e["k"] == "hoist":
                e["run"] = [round(v - x, 2) for v in e["run"]]
                if "mid" in e:
                    e["mid"] = round(e["mid"] + y, 2)
                if "stops" in e:
                    e["stops"] = [xyz(v) for v in e["stops"]]
            if e["k"] == "assembly":
                e["at"] = [round(v - x, 2) for v in e["at"]]
                e["line"] = round(e["line"] + y, 2)
                if "out" in e:
                    e["out"] = round(e["out"] - x, 2)
                for k in ("engine", "turret"):
                    if k in e:
                        e[k]["from"], e[k]["to"] = xz(e[k]["from"]), xz(e[k]["to"])
            keep.append(e)
        self.notes = keep
        solids = []
        for e in self.solids:
            b = e["b"]
            if not inside(b[0], -b[2]):
                continue
            b[0], b[2] = round(b[0] - x, 2), round(b[2] + y, 2)
            if "h" in e:
                e["h"] = [round(v - (x if i % 3 == 0 else (-y if i % 3 == 2 else 0)), 2) for i, v in enumerate(e["h"])]
            solids.append(e)
        self.solids = solids
        self.trimmed = True
        return self

    def finish(self):
        for p in self.parts.values():
            p.bm.normal_update()
        self.unstack()
        if self.ao:
            self.bake_ao()
        root = bpy.data.objects.new(self.name, None)
        bpy.context.scene.collection.objects.link(root)
        tris = 0
        for p in self.parts.values():
            if not p.bm.faces:
                continue
            if p.origin.length > 0:
                bmesh.ops.translate(p.bm, verts=p.bm.verts, vec=-p.origin)
            me = bpy.data.meshes.new(p.name)
            nrm = [tuple(lp[p.nrm]) for f in p.bm.faces for lp in f.loops]
            p.bm.loops.layers.float_vector.remove(p.nrm)
            p.bm.faces.layers.int.remove(p.prim)
            p.bm.to_mesh(me)
            me.shade_smooth()
            me.normals_split_custom_set(nrm)
            tris += sum(len(f.vertices) - 2 for f in me.polygons)
            me.color_attributes.active_color_name = "Col"
            me.color_attributes.render_color_index = 0
            used = sorted({f.material_index for f in me.polygons})
            remap = {m: i for i, m in enumerate(used)}
            for m in used:
                me.materials.append(material(MATS[m]))
            for f in me.polygons:
                f.material_index = remap[f.material_index]
            ob = bpy.data.objects.new(p.name, me)
            ob.location = p.origin
            ob.parent = root
            bpy.context.scene.collection.objects.link(ob)
            p.bm.free()
        return root, tris


def material(name):
    """Export material. Only its name matters, the game puts its own shader there."""
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        if m.node_tree is None:
            m.use_nodes = True
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        attr = nt.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        nt.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(root, path):
    bpy.ops.object.select_all(action="DESELECT")
    root.select_set(True)
    for c in root.children:
        c.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_yup=True, export_apply=False,
        export_animations=False, export_vertex_color="ACTIVE", export_tangents=False, export_materials="EXPORT")


def delete(root):
    for c in list(root.children):
        me = c.data
        bpy.data.objects.remove(c)
        if me:
            bpy.data.meshes.remove(me)
    bpy.data.objects.remove(root)
