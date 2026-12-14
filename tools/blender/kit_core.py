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

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

LAYERS = ["plain", "sheet", "brick", "conc", "seam", "metal", "bitumen", "wood", "army", "track", "rust",
          "yard", "roller", "louver", "tiles", "canvas"]
SIZES = [2, 2, 2, 4, 4, 2, 4, 2, 2, 2, 2, 4, 2, 1, 2, 2]
L = {n: i for i, n in enumerate(LAYERS)}
MATS = ["body", "paint", "glass", "hot", "leaf"]
UP = Vector((0, 0, 1))

# name -> (hex, surface layer)
C = {
    "conc": ("a5a298", "conc"), "concd": ("7e7d77", "conc"), "concl": ("bab7ad", "conc"),
    "slab": ("b3b0a5", "yard"), "slabl": ("c2beb2", "yard"), "slabd": ("9c9a93", "yard"),
    "white": ("c3c5c1", "sheet"), "siding": ("9fa8aa", "sheet"), "blue": ("57707f", "sheet"),
    "green": ("66766b", "sheet"), "sand": ("ada189", "sheet"), "red": ("7c4638", "sheet"), "dark": ("383d41", "plain"),
    "brick": ("8a5744", "brick"), "brickl": ("a5815f", "brick"), "brickd": ("6d4639", "brick"),
    "roof": ("50575c", "seam"), "roofl": ("848c90", "seam"), "roofr": ("74473b", "seam"), "tile": ("8a4f3b", "tiles"),
    "tiled": ("5b4d47", "tiles"), "felt": ("6a6966", "bitumen"), "feltl": ("8b8984", "bitumen"),
    "steel": ("6d7478", "metal"), "steell": ("989fa2", "metal"), "galv": ("a3a9ab", "metal"),
    "black": ("222426", "plain"), "rubber": ("232324", "plain"), "track": ("4a4641", "track"),
    "yellow": ("a98f34", "plain"), "orange": ("935a3a", "plain"), "wood": ("9c7b53", "wood"), "woodd": ("6d5540", "wood"),
    "olive": ("575d42", "army"), "sandbag": ("a3936f", "canvas"), "tarp": ("565b42", "canvas"), "dirt": ("7d6a50", "canvas"),
    "rust": ("7a4e36", "rust"), "plain": ("c9cbc7", "army"), "smooth": ("c4c5c1", "plain"), "grey": ("7c8285", "plain"),
    "ledge": ("b5b5ae", "plain"), "frame": ("d6d6cf", "plain"), "framed": ("3f4548", "plain"),
    "signal": ("38587f", "plain"), "warn": ("8a3c31", "plain"), "roller": ("8d9598", "roller"), "rollerd": ("4f575b", "roller"),
    "rollerg": ("566a5c", "roller"), "rollerb": ("4d6577", "roller"), "grille": ("6d7376", "louver"), "grilled": ("33373a", "louver"),
    "leaf": ("4d6130", "canvas"), "leaf2": ("5b7038", "canvas"), "trunk": ("5b4a39", "wood"), "rock": ("7f7b72", "conc"),
    "skin": ("b98d6c", "plain"), "hivis": ("d0a526", "canvas"), "denim": ("3a4656", "canvas"),
    "uniform": ("525a3f", "canvas"), "navy": ("77848b", "army"), "deck": ("51585d", "army"),
    "hullred": ("6f372f", "army"), "copper": ("a0653f", "metal"), "brass": ("b4904a", "metal"),
    "pcb": ("2d6b4a", "plain"), "cream": ("cfc7b0", "plain"), "grass": ("5f6c3c", "canvas"),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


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
        self.col, self.uv, self.uv2 = lay.float_color["Col"], lay.uv["UV"], lay.uv["UV2"]


class Core:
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
    def box(self, x, y, z, sx, sy, sz, c, mat="body", top=None, bottom=False, step=2.6):
        """Box centred on x,y with its base at z."""
        x0, x1, y0, y1, z0, z1 = x - sx / 2, x + sx / 2, y - sy / 2, y + sy / 2, z, z + sz
        self._solid([(x0, y0, z0), (x1, y1, z1)])

        def q(a, b, c_, d, col):
            self.quad(a, b, c_, d, col, mat, step)
        q((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), c)
        q((x1, y1, z0), (x0, y1, z0), (x0, y1, z1), (x1, y1, z1), c)
        q((x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1), c)
        q((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1), c)
        q((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), top or c)
        if bottom:
            q((x0, y1, z0), (x1, y1, z0), (x1, y0, z0), (x0, y0, z0), c)
        return self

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

    def finish(self):
        for p in self.parts.values():
            p.bm.normal_update()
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
