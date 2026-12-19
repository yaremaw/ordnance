"""Makes assets/models/site_office.glb from a Tripo model the user made: source/tripo/office_cartoon.glb (2026-12-19), a
two-floor plaster and brick office of about 19,000 triangles with 2K textures. The sources are not in git. The first,
main_office.glb (2026-12-18), was a log house of 5 million triangles; a model that heavy is still cut down and baked.

    D:\\blender.exe -b --factory-startup -P tools/blender/tripo_office.py [-- --again]

What it does: scales it to the 13 m footprint and turns faces that look inwards round. A light model keeps its own
unwrap and textures, copied to assets/textures/baked/site_office_c.png, _n.png and _rm.png (shaders/baked.gdshader).
Tripo painted windows only on the front: the back and both ends get openings with copies of a front window, and holes
in those walls are covered with plain wall from beside them. A heavy model is welded, cut to 20,000 triangles,
unwrapped again and baked from the original at 4K, shrunk to 2K. A copy without texture is its shadow.
Before the windows: the cornice is straightened, the main roof is taken away and built again clean (slopes, seams,
hip and ridge caps, an eave board; its picture is a strip added below Tripo's, so the pictures are 2048 x 2816), faces
lying on others are taken out and dark lines are baked along the edges into the picture, as the log house has them. The chimneys, the door and the collision
box are measured on the model and go to halls.json and solids.json.
build_models.py leaves site_office alone. Godot takes the new files only after --headless --import.
"""
import json
import math
import os
import sys
import time

import bpy
import bmesh
import numpy as np
from mathutils import Vector, interpolate
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SRC = os.path.join(ROOT, "source", "tripo", "office_cartoon.glb")   # main_office.glb was the first, a log house
NAME = "site_office"
LONG = 13.0          # metres along x, the footprint in Defs is 13 x 9.8
TRIS = 20000
BIG, RES = 4096, 2048
TEX = os.path.join(ROOT, "assets", "textures", "baked")
t0 = time.time()


def log(*a):
    print("TRIPO %5.0fs" % (time.time() - t0), *a, flush=True)


def evaluated(obj, kind, **kw):
    m = obj.modifiers.new("m", kind)
    for k, v in kw.items():
        setattr(m, k, v)
    me = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    obj.modifiers.remove(m)
    return me


def only(o):
    for x in bpy.context.selected_objects:
        x.select_set(False)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)


# ---------------------------------------------------------------- faces the right way --
# What one sees first from outside must face outwards. Rays from above and from all sides vote; a face that more of
# them meet from behind is turned round. The openness test above leaves some on the roof the wrong way, dark pointed
# patches in the game (2026-12-18).
def outward(obj):
    m = obj.data
    bm = bmesh.new()
    bm.from_mesh(m)
    bm.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm)
    lo_, hi_ = Vector(np.min([v.co for v in bm.verts], 0)), Vector(np.max([v.co for v in bm.verts], 0))
    mid, size = (lo_ + hi_) / 2, (hi_ - lo_).length
    votes = np.zeros((len(bm.faces), 2), np.int32)   # met from the front, from behind
    looks = [Vector((0, 0, -1))]
    for el in (0.0, 0.5, 1.0):
        for k in range(8):
            a = k * math.pi / 4 + el
            looks.append(Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), -math.sin(el))))
    step = 0.08
    for d in looks:
        d = d.normalized()
        u = d.orthogonal().normalized()
        v = d.cross(u)
        n = int(size / step)
        for i in range(-n // 2, n // 2 + 1):
            for j in range(-n // 2, n // 2 + 1):
                o = mid - d * size + u * (i * step) + v * (j * step)
                hit = tree.ray_cast(o, d, size * 3)
                if hit[2] is not None:
                    votes[hit[2], int(bm.faces[hit[2]].normal.dot(d) > 0)] += 1
    turn = [f for f in bm.faces if votes[f.index, 1] > votes[f.index, 0] and votes[f.index, 1] >= 2]
    bmesh.ops.reverse_faces(bm, faces=turn)
    bm.to_mesh(m)
    bm.free()
    m.update()
    log("faces turned to the outside", len(turn))


def plain(obj):
    """No custom normals: the cut down copy keeps those of the original, and they do not turn with a face that is turned
    round, so it stays dark in the sun (2026-12-18). Normals then come from the faces, sharp where they meet at an angle."""
    if obj.data.has_custom_normals:
        only(obj)
        bpy.ops.mesh.customdata_custom_splitnormals_clear()


# ---------------------------------------------------------------- windows where Tripo left none --
def walls(tree, co):
    """Planes of the four walls: the middle of where level rays meet them, at the height of both floors."""
    mn, mx = co.min(0), co.max(0)
    out = {}
    for key, ax, sign in (("front", 1, -1), ("back", 1, 1), ("left", 0, -1), ("right", 0, 1)):
        hits = []
        other = 1 - ax
        for z in np.linspace(0.8, 5.0, 12):
            for u in np.linspace(mn[other] + 1.0, mx[other] - 1.0, 24):
                o = Vector((0, 0, z))
                o[other] = u
                o[ax] = (mx[ax] if sign > 0 else mn[ax]) + sign * 1.0
                d = Vector((0, 0, 0))
                d[ax] = -sign
                h = tree.ray_cast(o, d, 30.0)[0]
                if h is not None:
                    hits.append(h[ax])
        out[key] = float(np.median(hits))
    return out


def front_windows(tree, wall, co):
    """Openings in the front wall: where level rays go on more than 8 cm behind its plane. [x0, x1, z0, z1]"""
    st = 0.04
    xs = np.arange(wall["left"] + 0.2, wall["right"] - 0.2, st)
    zs = np.arange(0.3, 6.5, st)
    deep = np.zeros((len(zs), len(xs)), bool)
    for j, z in enumerate(zs):
        for i, x in enumerate(xs):
            h = tree.ray_cast(Vector((x, wall["front"] - 1.0, z)), Vector((0, 1, 0)), 3.0)[0]
            deep[j, i] = h is not None and 0.08 < h.y - wall["front"] < 0.6
    seen = np.zeros_like(deep)
    found = []
    for j in range(len(zs)):
        for i in range(len(xs)):
            if not deep[j, i] or seen[j, i]:
                continue
            stack, cells = [(j, i)], []
            seen[j, i] = True
            while stack:
                a, b = stack.pop()
                cells.append((a, b))
                for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    p, q = a + da, b + db
                    if 0 <= p < len(zs) and 0 <= q < len(xs) and deep[p, q] and not seen[p, q]:
                        seen[p, q] = True
                        stack.append((p, q))
            c = np.array(cells)
            r = [xs[c[:, 1].min()], xs[c[:, 1].max()] + st, zs[c[:, 0].min()], zs[c[:, 0].max()] + st]
            if 0.5 < r[1] - r[0] < 1.4 and 0.9 < r[3] - r[2] < 1.9 and len(cells) > 0.6 * (r[1] - r[0]) * (r[3] - r[2]) / st / st:
                found.append([float(v) for v in r])
    return sorted(found, key=lambda r: (r[2], r[0]))


def windows(obj):
    """Tripo painted windows only on the front; the back and both ends were bare walls (2026-12-19). Openings are cut
    into them and a real front window, frame, sill and all, goes into each: the same faces with the same picture."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    tree = BVHTree.FromBMesh(bm)
    co = np.array([v.co[:] for v in bm.verts])
    wall = walls(tree, co)
    found = front_windows(tree, wall, co)
    floors = [[r for r in found if r[2] < 3.0], [r for r in found if r[2] >= 3.0]]
    log("walls", {k: round(v, 2) for k, v in wall.items()}, "front windows", [len(f) for f in floors])
    rows = []
    for f in floors:
        f.sort(key=lambda r: r[0])
        src = f[len(f) // 2] if len(f) % 2 else f[len(f) // 2 - 1]   # one of the wings, away from the corners
        rows.append((src, sorted({round((r[0] + r[1]) / 2, 2) for r in floors[1] + floors[0]})))
    patched = patch_holes(bm, wall)   # first: a patch laid after the windows covered half of one (user, 2026-12-19)
    deep = wall["back"] - wall["front"]
    mid_y = (wall["back"] + wall["front"]) / 2
    added = 0
    for src, xs in rows:
        x0, x1, z0, z1 = src
        cx = (x0 + x1) / 2
        rim = [x0 - 0.3, x1 + 0.3, z0 - 0.38, z1 + 0.42]   # frame, sill and lintel
        hole = [x0 + 0.02, x1 - 0.02, z0 + 0.02, z1 - 0.02]   # inside the reveal of the copy, so no slit shows
        piece = [f for f in bm.faces if all(rim[0] <= v.co.x <= rim[1] and rim[2] <= v.co.z <= rim[3]
                                             and -0.3 <= v.co.y - wall["front"] <= 0.6 for v in f.verts)]   # the sill stands out
        # (side, along the wall, outwards): where each copy goes
        spots = [("back", x) for x in xs] + [(s_, y) for s_ in ("left", "right") for y in (mid_y - deep * 0.24, mid_y + deep * 0.24)]
        for side, at in spots:
            if side == "back":
                out, ax, place = Vector((0, 1, 0)), 0, lambda dx, dy: Vector((at - dx, wall["back"] - dy, 0))
            elif side == "right":
                out, ax, place = Vector((1, 0, 0)), 1, lambda dx, dy: Vector((wall["right"] - dy, at + dx, 0))
            else:
                out, ax, place = Vector((-1, 0, 0)), 1, lambda dx, dy: Vector((wall["left"] + dy, at - dx, 0))
            plane = wall[side]
            hw = (hole[1] - hole[0]) / 2
            lo_, hi_ = at - hw, at + hw
            # the opening: cut the wall faces along its four edges and take out what lies within
            near = [f for f in bm.faces if f.normal.dot(out) > 0.9 and all(abs(v.co[1 - ax] - plane) < 0.05 for v in f.verts)
                    and min(v.co[ax] for v in f.verts) < hi_ + 0.5 and max(v.co[ax] for v in f.verts) > lo_ - 0.5
                    and min(v.co.z for v in f.verts) < hole[3] + 0.5 and max(v.co.z for v in f.verts) > hole[2] - 0.5]
            for co_, no in ((lo_, Vector((1, 0, 0)) if ax == 0 else Vector((0, 1, 0))), (hi_, Vector((1, 0, 0)) if ax == 0 else Vector((0, 1, 0))),
                            (hole[2], Vector((0, 0, 1))), (hole[3], Vector((0, 0, 1)))):
                pc = Vector((0, 0, 0))
                if no.z:
                    pc.z = co_
                else:
                    pc[ax] = co_
                geom = list({e for f in near for e in f.edges}) + near + list({v for f in near for v in f.verts})
                res = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=pc, plane_no=no)
                near = [g for g in res["geom"] if isinstance(g, bmesh.types.BMFace) and g.is_valid and g.normal.dot(out) > 0.9]
            gone = [f for f in near if f.is_valid and lo_ < f.calc_center_median()[ax] < hi_ and hole[2] < f.calc_center_median().z < hole[3]]
            bmesh.ops.delete(bm, geom=gone, context="FACES")
            # the window: the front faces, turned to this wall
            new = bmesh.ops.duplicate(bm, geom=piece)["geom"]
            for v in [g for g in new if isinstance(g, bmesh.types.BMVert)]:
                dx, dy = v.co.x - cx, v.co.y - wall["front"]
                p = place(dx, dy - 0.012)   # its wall rim 12 mm out, over the wall and the 3 mm patches: they never flicker
                v.co = Vector((p.x, p.y, v.co.z))
            added += 1
    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    log("windows added", added, "holes patched", patched)


def patch_holes(bm, wall):
    """Tripo left holes in the bare walls, one in the right end near the ground through to the inside (2026-12-19).
    Each gets a piece of plain wall from beside it at the same height, laid 3 mm over it."""
    tree = BVHTree.FromBMesh(bm)
    st = 0.05
    done = 0
    for side, ax, sign in (("back", 0, 1), ("left", 1, -1), ("right", 1, 1)):
        plane = wall[side]
        n = 1 - ax   # the axis out of this wall
        lo_, hi_ = (wall["left"], wall["right"]) if ax == 0 else (wall["front"], wall["back"])
        us = np.arange(lo_ + 0.15, hi_ - 0.15, st)
        zs = np.arange(0.3, 5.0, st)

        def depth(u, z):
            o = Vector((0, 0, z))
            o[ax] = u
            o[n] = plane + sign * 1.0
            d = Vector((0, 0, 0))
            d[n] = -sign
            h = tree.ray_cast(o, d, 30.0)[0]
            return 99.0 if h is None else (plane - h[n]) * sign

        D = np.array([[depth(u, z) for u in us] for z in zs])
        hole = D > 0.35
        seen = np.zeros_like(hole)
        for j in range(len(zs)):
            for i in range(len(us)):
                if not hole[j, i] or seen[j, i]:
                    continue
                stack, cells = [(j, i)], []
                seen[j, i] = True
                while stack:
                    a, b = stack.pop()
                    cells.append((a, b))
                    for da, db in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        p, q = a + da, b + db
                        if 0 <= p < len(zs) and 0 <= q < len(us) and hole[p, q] and not seen[p, q]:
                            seen[p, q] = True
                            stack.append((p, q))
                c = np.array(cells)
                box = [us[c[:, 1].min()] - 0.15, us[c[:, 1].max()] + 0.15, zs[c[:, 0].min()] - 0.15, zs[c[:, 0].max()] + 0.15]
                if box[1] - box[0] > 2.0 or box[3] - box[2] > 2.0:
                    log("hole too big to patch", side, [round(v, 2) for v in box])
                    continue
                w = box[1] - box[0]
                shift = None
                for k in range(1, 40):
                    for sh in (k * 0.1, -k * 0.1):
                        if box[0] + sh < lo_ + 0.2 or box[1] + sh > hi_ - 0.2:
                            continue
                        flat = all(abs(depth(u + sh, z)) < 0.12 for u in np.linspace(box[0], box[1], 8)
                                   for z in np.linspace(box[2], box[3], 8))
                        if flat:
                            shift = sh
                            break
                    if shift is not None:
                        break
                if shift is None:
                    log("no plain wall to patch from", side, [round(v, 2) for v in box])
                    continue
                src = [f for f in bm.faces if f.normal[n] * sign > 0.9
                       and all(abs(v.co[n] - plane) < 0.05 for v in f.verts)
                       and max(v.co[ax] for v in f.verts) > box[0] + shift and min(v.co[ax] for v in f.verts) < box[1] + shift
                       and max(v.co.z for v in f.verts) > box[2] and min(v.co.z for v in f.verts) < box[3]]
                geom = bmesh.ops.duplicate(bm, geom=src)["geom"]
                for v in [g for g in geom if isinstance(g, bmesh.types.BMVert)]:
                    v.co[ax] -= shift
                    v.co[n] += sign * 0.003
                for co_, no in ((box[0], -1), (box[1], 1), (box[2], -1), (box[3], 1)):
                    pc, pn = Vector((0, 0, 0)), Vector((0, 0, 0))
                    k_ = 2 if co_ in (box[2], box[3]) else ax
                    pc[k_], pn[k_] = co_, no
                    geom = [g for g in geom if g.is_valid]
                    r = bmesh.ops.bisect_plane(bm, geom=geom, plane_co=pc, plane_no=pn, clear_outer=True)
                    geom = list(dict.fromkeys([g for g in geom if g.is_valid] + [g for g in r["geom"] if g.is_valid]))
                done += 1
                log("hole patched", side, [round(v, 2) for v in box], "from", round(shift, 2), "along")
    return done


# ---------------------------------------------------------------- a straight edge to the roof --
def fit_roof(obj):
    """The planes of the four roof slopes, fitted 0.9 to 2 m in from the eave where Tripo's roof is plain, and the eave
    ring they are measured from. Returns the roof's height over a point, the height of the ring and how far a point lies
    in from the ring (less than 0 outside it)."""
    me = obj.data
    co = np.array([v.co[:] for v in me.vertices])
    top = co[:, 2].max()
    # the eave: the lowest ring of the roof, found as the outermost points a little above the cornice
    z_rim = float(np.percentile(co[co[:, 2] > top - 3.0][:, 2], 2))
    ring = co[(co[:, 2] > z_rim - 0.03) & (co[:, 2] < z_rim + 0.08)]
    edge = {"left": ring[:, 0].min(), "right": ring[:, 0].max(), "front": ring[:, 1].min(), "back": ring[:, 1].max()}
    inward = {"left": (0, 1), "right": (0, -1), "front": (1, 1), "back": (1, -1)}

    def d(side, p):
        ax, sg = inward[side]
        return (p[..., ax] - edge[side]) * sg

    planes = {}
    for side in edge:
        dd = d(side, co)
        others = np.min([d(o, co) for o in edge if o != side], axis=0)
        pick = (dd > 0.9) & (dd < 2.0) & (others > dd + 0.3) & (co[:, 2] > z_rim)
        x, z = dd[pick], co[pick, 2]
        k = np.polyfit(x, z, 1)
        for _ in range(3):   # vents and chimneys stand above it
            keep = np.abs(np.polyval(k, x) - z) < 0.04
            k = np.polyfit(x[keep], z[keep], 1)
        planes[side] = k
    log("eave ring", {k: round(float(v), 2) for k, v in edge.items()}, "at", round(z_rim, 2), "slopes",
        {k: round(float(v[0]), 2) for k, v in planes.items()})
    return {"roof": lambda p: min(np.polyval(planes[s_], d(s_, p)) for s_ in edge), "z_rim": z_rim,
            "near": lambda p: min(d(s_, p) for s_ in edge), "planes": planes, "edge": edge, "d": d}


def new_roof(obj, fit, im, px):
    """Tripo's roof was ragged all over: wavy eaves, ribs that wander and stop, a crumpled hip at every corner; patched
    at the eaves it still showed seams and notches (user, 2026-12-19). The main roof is taken away and built again:
    four slopes on the fitted pitches from one straight eave 30 cm beyond the walls, standing seams at one spacing, caps
    along the hips and the ridge, a dark board along the eave and an underside back to the walls. It gets its own strip
    of the picture, added below Tripo's, painted the roof's green; the outlines are baked onto it with the rest. The
    gable bay over the door, the chimney and the vent stay Tripo's."""
    me = obj.data
    planes = fit["planes"]
    co = np.array([v.co[:] for v in me.vertices])
    tree = BVHTree.FromPolygons([v.co[:] for v in me.vertices], [p.vertices[:] for p in me.polygons])
    wall = walls(tree, co)
    OV, BOARD = 0.30, 0.09
    RIB_W, RIB_H, CAP_W, CAP_H = 0.04, 0.035, 0.10, 0.06
    out_ = {"left": -1, "right": 1, "front": -1, "back": 1}
    # the gable bay in the middle of the front: where the wall stands well out at the height of the upper windows
    bay = []
    for x in np.arange(wall["left"], wall["right"], 0.05):
        h = tree.ray_cast(Vector((x, wall["front"] - 2.0, 4.6)), Vector((0, 1, 0)), 5.0)[0]
        if h is not None and wall["front"] - h.y > 0.1:
            bay.append(x)
    runs = []
    for x in bay:
        if runs and x - runs[-1][1] < 1.4:   # its middle window lies deeper than the wall
            runs[-1][1] = x
        else:
            runs.append([x, x])
    runs = [r for r in runs if r[1] - r[0] > 1.0]   # the corner piers are narrow
    bay = (runs[0][0] - 0.12, runs[0][1] + 0.12) if runs else None   # 30 cm out left an old wedge in the valley (2026-12-19)
    # in front of the wall line the bay keeps all Tripo made; behind it the new slope runs on under the bay's roof. Kept
    # 1.25 m further back, Tripo's pieces there ended raggedly against the new roof and left holes (2026-12-19)
    yk = wall["front"] + 0.05
    log("gable bay", None if bay is None else [round(v, 2) for v in bay])

    # the new slopes: each through the one eave line at its own fitted pitch
    eave = {"left": wall["left"] - OV, "right": wall["right"] + OV, "front": wall["front"] - OV, "back": wall["back"] + OV}
    X0, X1, Y0, Y1 = eave["left"], eave["right"], eave["front"], eave["back"]
    k = {s: float(planes[s][0]) for s in planes}
    inward = {"left": (0, 1), "right": (0, -1), "front": (1, 1), "back": (1, -1)}
    z_e = float(np.mean([np.polyval(planes[s], (eave[s] - fit["edge"][s]) * inward[s][1]) for s in planes]))

    def d(s, p):
        ax, sg = inward[s]
        return (p[ax] - eave[s]) * sg

    def P(s, p):
        return z_e + k[s] * d(s, p)

    def hip(p):
        return min(P(s, p) for s in eave)

    def normal(s):
        ax, sg = inward[s]
        g = [0.0, 0.0]
        g[ax] = k[s] * sg
        return Vector((-g[0], -g[1], 1.0)).normalized()

    def old_top(x, y):
        h = tree.ray_cast(Vector((x, y, 30.0)), Vector((0, 0, -1)), 60.0)[0]
        return None if h is None else h.z

    in_box = lambda x: bay is not None and bay[0] < x < bay[1]
    for s in eave:   # how far the new slopes lie from Tripo's
        devs = []
        for t in np.linspace(0.25, 0.75, 30):
            for dd in (1.0, 1.6, 2.2):
                p = [0.0, 0.0]
                ax, sg = inward[s]
                p[ax] = eave[s] + sg * dd
                lo_, hi_ = (X0, X1) if ax == 1 else (Y0, Y1)
                p[1 - ax] = lo_ + (hi_ - lo_) * t
                if hip(p) < P(s, p) - 1e-6 or (s == "front" and in_box(p[0])):
                    continue
                z_ = old_top(*p)
                if z_ is not None and abs(z_ - P(s, p)) < 0.15:
                    devs.append(z_ - P(s, p))
        log("roof", s, "pitch %.2f, Tripo's lies %+.3f (90%% within %.3f)" % (k[s], np.median(devs), np.percentile(np.abs(devs), 90)))

    # the ridge and the ends of the hips
    y_r = (k["front"] * Y0 + k["back"] * Y1) / (k["front"] + k["back"])
    z_r = P("front", (0.0, y_r))
    xL = X0 + (z_r - z_e) / k["left"]
    xR = X1 - (z_r - z_e) / k["right"]
    log("eave at %.2f, ridge at %.2f from x %.2f to %.2f, y %.2f" % (z_e, z_r, xL, xR, y_r))

    # the roof's picture: its green and its roughness, from Tripo's roof well in from the eaves
    w_, h_ = im.size
    me.calc_loop_triangles()
    lts = me.loop_triangles
    ltree = BVHTree.FromPolygons([v.co[:] for v in me.vertices], [lt.vertices[:] for lt in lts])
    uvs = me.uv_layers.active.data
    pics = {key: bpy.data.images["%s_%s" % (NAME, key)] for key in ("c", "rm", "n")}
    arr = {}
    for key, img in pics.items():
        a = np.empty(w_ * h_ * 4, np.float32)
        img.pixels.foreach_get(a)
        arr[key] = a.reshape(h_, w_, 4)
    arr["c"] = px.reshape(h_, w_, 4)
    samples = {"c": [], "rm": []}
    for x in np.linspace(X0 + 2.0, X1 - 2.0, 40):
        for y in np.linspace(Y0 + 1.0, Y1 - 1.0, 12):
            if in_box(x) or abs(y - y_r) < 0.4:
                continue
            hh = ltree.ray_cast(Vector((x, y, 30.0)), Vector((0, 0, -1)), 60.0)
            if hh[0] is None or abs(hh[0].z - hip((x, y))) > 0.06:
                continue
            lt = lts[hh[2]]
            wts = interpolate.poly_3d_calc([me.vertices[i].co for i in lt.vertices], hh[0])
            uv = sum((uvs[l].uv * wts[j] for j, l in enumerate(lt.loops)), Vector((0, 0)))
            r_, c_ = int(uv[1] * h_) % h_, int(uv[0] * w_) % w_
            for key in samples:
                samples[key].append(arr[key][r_, c_])
    green = np.median(samples["c"], axis=0)
    rough = np.median(samples["rm"], axis=0)
    log("roof green", np.round(green[:3], 3), "from", len(samples["c"]), "points")

    # where the chimney and the vent stand: kept, and the seams stop short of them
    G = 0.1
    gx = np.arange(X0, X1 + G, G)
    gy = np.arange(Y0, Y1 + G, G)
    foot = np.zeros((len(gx), len(gy)), bool)
    for i, x in enumerate(gx):
        if in_box(x):
            continue
        for j, y in enumerate(gy):
            z_ = old_top(x, y)
            foot[i, j] = z_ is not None and z_ - hip((x, y)) > 0.2
    for _ in range(2):
        f2 = foot.copy()
        f2[1:] |= foot[:-1]
        f2[:-1] |= foot[1:]
        f2[:, 1:] |= foot[:, :-1]
        f2[:, :-1] |= foot[:, 1:]
        foot = f2

    def fp(x, y):
        i, j = int(round((x - X0) / G)), int(round((y - Y0) / G))
        return 0 <= i < len(gx) and 0 <= j < len(gy) and foot[i, j]
    log("chimney and vent cover %.1f m2" % (foot.sum() * G * G))

    # Tripo's picture moves up; the new roof's own strip goes below it
    R = h_ // 8 * 3
    H2 = h_ + R
    for l in uvs:
        l.uv = (l.uv[0], (R + l.uv[1] * h_) / H2)

    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    n_front = normal("front")
    gone = []
    for f in bm.faces:
        c = f.calc_center_median()
        if not (X0 - 0.25 < c.x < X1 + 0.25 and Y0 - 0.25 < c.y < Y1 + 0.25):
            continue
        hh = c.z - hip(c)
        steep = abs(f.normal.z) < 0.45
        if in_box(c.x):
            if c.y < yk:
                continue
            if -0.15 < hh < 0.06 and (steep or f.normal.dot(n_front) > 0.93):
                gone.append(f)
        elif fp(c.x, c.y):
            if -0.15 < hh < 0.06 and not steep:
                gone.append(f)
        elif -BOARD - 0.04 < hh < 0.25:
            gone.append(f)
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    left_tree = BVHTree.FromBMesh(bm)

    def covered(x, y, s):
        if fp(x, y):
            return True
        h = left_tree.ray_cast(Vector((x, y, z_r + 3.0)), Vector((0, 0, -1)), 30.0)[0]
        return h is not None and h.z > P(s, (x, y)) + 0.03

    made = []   # (face, kind)

    def face(vs, kind, centre=None):
        f = bm.faces.new([bm.verts.new(v) for v in vs])
        f.smooth = False
        f.normal_update()
        if centre is not None and f.normal.dot(f.calc_center_median() - centre) < 0:
            f.normal_flip()
        made.append((f, kind))
        return f

    def clip(poly, s):   # the part of a flat polygon where slope s is the roof
        for o in eave:
            if o == s:
                continue
            out = []
            for i in range(len(poly)):
                a, b = poly[i], poly[(i + 1) % len(poly)]
                fa, fb = P(s, a) - P(o, a), P(s, b) - P(o, b)
                if fa <= 1e-9:
                    out.append(a)
                if (fa < -1e-9 < fb) or (fb < -1e-9 < fa):
                    t = fa / (fa - fb)
                    out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            poly = out
            if len(poly) < 3:
                return []
        return poly

    def box(a, b, side, up, w, h, kind_top, kind_side, sink):
        corners = []
        for p in (a, b):
            corners.append([p - side * w / 2 - up * sink, p - side * w / 2 + up * h, p + side * w / 2 + up * h,
                            p + side * w / 2 - up * sink])
        centre = (a + b) / 2 + up * (h - sink) / 2
        (a0, a1, a2, a3), (b0, b1, b2, b3) = corners
        face((a0, a1, b1, b0), kind_side, centre)
        face((a1, a2, b2, b1), kind_top, centre)
        face((a2, a3, b3, b2), kind_side, centre)
        face((a0, a1, a2, a3), kind_side, centre)
        face((b0, b1, b2, b3), kind_side, centre)

    # the seams: Tripo's spacing, from the ribs standing out of its back slope
    S = 0.55
    xs = np.arange(X0 + 2.0, X1 - 2.0, 0.01)
    hs = []
    for x in xs:
        z_ = old_top(x, Y1 - 1.5)
        hs.append(z_ - P("back", (x, Y1 - 1.5)) if z_ is not None else np.nan)
    hs = np.array(hs)
    if not np.isnan(hs).all():
        hs = np.where(np.isnan(hs), np.nanmedian(hs), hs)
        base = np.array([np.median(hs[max(0, i - 20):i + 21]) for i in range(len(hs))])
        up_ = hs - base > 0.012
        mids = []
        i = 0
        while i < len(xs):
            if up_[i]:
                j = i
                while j + 1 < len(xs) and up_[j + 1]:
                    j += 1
                mids.append((xs[i] + xs[j]) / 2)
                i = j + 1
            else:
                i += 1
        gaps = np.diff(mids)
        gaps = gaps[(gaps > 0.3) & (gaps < 1.0)]
        if len(gaps) > 3:
            S = float(np.median(gaps))
    log("seams every %.2f m" % S)

    ribs_n = 0
    for s in eave:
        ax, sg = inward[s]
        along = 1 - ax   # front and back seams run along y, so they stand at an x
        lo_, hi_ = (X0, X1) if along == 0 else (Y0, Y1)
        mid = (lo_ + hi_) / 2
        pos = [mid + S * i for i in range(-60, 61) if lo_ + 0.08 < mid + S * i < hi_ - 0.08]
        cuts = sorted(set([lo_, hi_] + pos + ([bay[0], bay[1]] if s == "front" and bay else [])))
        far = eave[{"left": "right", "right": "left", "front": "back", "back": "front"}[s]]
        n_s = normal(s)
        side_v = Vector((1, 0, 0)) if along == 0 else Vector((0, 1, 0))
        side_v = (side_v - n_s * side_v.dot(n_s)).normalized()

        def pt2(u, t):   # u along the eave, t across the slope
            p = [0.0, 0.0]
            p[along], p[ax] = u, t
            return tuple(p)

        def pt3(u, t):
            p = pt2(u, t)
            return Vector((p[0], p[1], P(s, p)))

        for a, b in zip(cuts[:-1], cuts[1:]):
            t0 = eave[s]
            if s == "front" and bay and bay[0] - 1e-6 <= a and b <= bay[1] + 1e-6:
                t0 = yk
            poly = clip([pt2(a, t0), pt2(b, t0), pt2(b, far), pt2(a, far)], s)
            if poly:
                face([Vector((p[0], p[1], P(s, p))) for p in poly], "panel", Vector((0, 0, -100)))
        for u in pos:
            t0 = yk if (s == "front" and in_box(u)) else eave[s]
            seg = clip([pt2(u - 1e-4, t0), pt2(u + 1e-4, t0), pt2(u + 1e-4, far), pt2(u - 1e-4, far)], s)
            if not seg:
                continue
            ts = [p[ax] for p in seg]
            t_a, t_b = (min(ts), max(ts)) if sg > 0 else (max(ts), min(ts))
            # in pieces where nothing of Tripo's stands over it
            steps = np.linspace(t_a, t_b, max(2, int(abs(t_b - t_a) / 0.05) + 1))
            vis = [not covered(*pt2(u, t), s) for t in steps]
            i = 0
            while i < len(steps):
                if not vis[i]:
                    i += 1
                    continue
                j = i
                while j + 1 < len(steps) and vis[j + 1]:
                    j += 1
                if abs(steps[j] - steps[i]) > 0.3:   # no stubs between the bay roof and the main one
                    box(pt3(u, steps[i]), pt3(u, steps[j]), side_v, n_s, RIB_W, RIB_H, "rib_top", "rib_side", 0.01)
                    ribs_n += 1
                i = j + 1

    # caps along the four hips and the ridge
    corners = {("front", "left"): (X0, Y0), ("front", "right"): (X1, Y0), ("back", "left"): (X0, Y1), ("back", "right"): (X1, Y1)}
    for (s1, s2), (cx, cy) in corners.items():
        a = Vector((cx, cy, z_e))
        b = Vector((xL if s2 == "left" else xR, y_r, z_r))
        dir_ = (b - a).normalized()
        up = (normal(s1) + normal(s2)).normalized()
        up = (up - dir_ * up.dot(dir_)).normalized()
        box(a, b, dir_.cross(up).normalized(), up, CAP_W, CAP_H, "cap", "cap_side", 0.04)
    a, b = Vector((xL, y_r, z_r)), Vector((xR, y_r, z_r))
    box(a - Vector((CAP_W / 2, 0, 0)), b + Vector((CAP_W / 2, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)), CAP_W * 1.2, CAP_H, "cap",
        "cap_side", 0.04)

    # the board along the eave and the underside back to the walls; at the bay each ends in a cap
    z_b = z_e - BOARD
    z_w = z_b + float(np.mean(list(k.values()))) * OV
    wl, wr, wf, wb = wall["left"], wall["right"], wall["front"], wall["back"]
    inside = Vector(((wl + wr) / 2, (wf + wb) / 2, z_b))
    runs = {"front": [((X0, Y0), (X1, Y0), (wl, wf), (wr, wf))], "back": [((X1, Y1), (X0, Y1), (wr, wb), (wl, wb))],
            "left": [((X0, Y1), (X0, Y0), (wl, wb), (wl, wf))], "right": [((X1, Y0), (X1, Y1), (wr, wf), (wr, wb))]}
    if bay:
        runs["front"] = [((X0, Y0), (bay[0], Y0), (wl, wf), (bay[0], wf)), ((bay[1], Y0), (X1, Y0), (bay[1], wf), (wr, wf))]
    for s, pieces in runs.items():
        for (oa, ob, ia, ib) in pieces:
            L = math.dist(oa, ob)
            n = max(1, int(L / 3.0 + 0.999))
            for i in range(n):
                t0_, t1_ = i / n, (i + 1) / n
                pa = [oa[j] + (ob[j] - oa[j]) * t0_ for j in (0, 1)]
                pb = [oa[j] + (ob[j] - oa[j]) * t1_ for j in (0, 1)]
                face((Vector((*pa, z_e)), Vector((*pb, z_e)), Vector((*pb, z_b)), Vector((*pa, z_b))), "board", inside)
            face((Vector((*oa, z_b)), Vector((*ob, z_b)), Vector((*ib, z_w)), Vector((*ia, z_w))), "under",
                 Vector(((wl + wr) / 2, (wf + wb) / 2, z_e + 5)))
    if bay:
        for x, sg in ((bay[0], 1), (bay[1], -1)):
            face((Vector((x, Y0, z_e)), Vector((x, Y0, z_b)), Vector((x, wf, z_w)), Vector((x, wf, P("front", (x, wf))))), "board",
                 Vector((x - sg, wf, z_b)))
    log("new roof: %d of Tripo's faces out, %d new, %d seams" % (len(gone), len(made), ribs_n))

    # each new face its own place in the new strip of the picture, packed on shelves
    shapes = []
    for f, kind in made:
        vs = [v.co.copy() for v in f.verts]
        e = max(((vs[(i + 1) % len(vs)] - vs[i]) for i in range(len(vs))), key=lambda v: v.length).normalized()
        e2 = f.normal.cross(e).normalized()
        uv2 = [(v.dot(e), v.dot(e2)) for v in vs]
        mn = (min(q[0] for q in uv2), min(q[1] for q in uv2))
        uv2 = [(q[0] - mn[0], q[1] - mn[1]) for q in uv2]
        shapes.append((f, kind, uv2, max(q[0] for q in uv2), max(q[1] for q in uv2)))
    GAP = 6
    dens = 160.0
    while True:
        place, x_, y_, row = [], 0, 0, 0
        ok = True
        for idx in sorted(range(len(shapes)), key=lambda i: -max(4, shapes[i][4] * dens)):
            f, kind, uv2, wm, hm = shapes[idx]
            pw, ph = max(4, int(math.ceil(wm * dens))), max(4, int(math.ceil(hm * dens)))
            if x_ + pw + GAP > w_:
                x_, y_ = 0, y_ + row + GAP
                row = 0
            if pw + GAP > w_ or y_ + ph + GAP > R:
                ok = False
                break
            place.append((idx, x_ + GAP // 2, y_ + GAP // 2, pw, ph))
            x_ += pw + GAP
            row = max(row, ph)
        if ok:
            break
        dens *= 0.93
    log("new roof's picture: %d px a metre, %d of %d rows" % (dens, y_ + row + GAP, R))
    uv_l = bm.loops.layers.uv.active
    shade = {"panel": 1.0, "rib_top": 1.1, "rib_side": 0.9, "cap": 1.06, "cap_side": 0.92, "board": 0.42, "under": 0.7}
    strip = {key: np.zeros((R, w_, 4), np.float32) for key in arr}
    strip["c"][:] = np.append(green[:3] * 0.42, 1.0)
    strip["rm"][:] = rough
    strip["n"][:] = (0.5, 0.5, 1.0, 1.0)
    rng = np.random.default_rng(7)
    for idx, x0, y0, pw, ph in place:
        f, kind, uv2, wm, hm = shapes[idx]
        su, sv = pw / max(wm, 1e-6), ph / max(hm, 1e-6)
        for l, q in zip(f.loops, uv2):
            l[uv_l].uv = ((x0 + q[0] * su) / w_, (y0 + q[1] * sv) / H2)
        tint = shade[kind] * (1 + (rng.uniform(-0.035, 0.035) if kind == "panel" else 0.0))
        strip["c"][max(0, y0 - GAP // 2):y0 + ph + GAP // 2, max(0, x0 - GAP // 2):x0 + pw + GAP // 2, :3] = np.clip(green[:3] * tint, 0, 1)
    bm.to_mesh(me)
    bm.free()
    me.update()
    for key, img in pics.items():
        full = np.concatenate([strip[key], arr[key]], axis=0)
        img.scale(w_, H2)
        img.pixels.foreach_set(full.ravel())
        img.save()
        if key == "c":
            px2 = full.ravel().copy()
    return im, px2


def clean_cornice(obj, roof, z_rim, near):
    """The cornice under the eaves came in three or four ragged steps that wander along the wall, with a thin lip of roof
    hanging below the eave: a crumpled line round the top of the house (user, 2026-12-19). Along each wall, how far a
    point under the roof stands out goes by its height alone, the middle of what Tripo made there and never less higher
    up: straight mouldings and a sloping soffit up to the eave. The front stays as Tripo made it: its gable bay and the piers
    at its corners stand out of the wall, and a height alone cannot tell them from the cornice (2026-12-19)."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    tree = BVHTree.FromBMesh(bm)
    co = np.array([v.co[:] for v in me.vertices])
    wall = walls(tree, co)
    bm.free()
    z0, z1 = z_rim - 0.45, z_rim + 0.4
    moved = 0
    for side, ax, sg in (("back", 1, 1), ("left", 0, -1), ("right", 0, 1)):
        o = (co[:, ax] - wall[side]) * sg
        under = np.array([p[2] < roof(p) - 0.03 for p in co])
        pick = (co[:, 2] > z0) & (co[:, 2] < z1) & (o > -0.03) & (o < 0.5) & under
        zs = np.arange(z0, z1 + 0.02, 0.02)
        prof = np.full(len(zs), np.nan)
        for i, z in enumerate(zs):
            m = pick & (np.abs(co[:, 2] - z) < 0.02)
            if m.sum() >= 4:
                prof[i] = np.median(o[m])
        ok = ~np.isnan(prof)
        if ok.sum() < 3:
            continue
        prof = np.interp(zs, zs[ok], prof[ok])
        prof = np.maximum.accumulate(np.maximum(prof, 0.0))   # never less higher up
        for i in np.nonzero(pick)[0]:
            co[i, ax] = wall[side] + sg * np.interp(co[i, 2], zs, prof)
            moved += 1
        log("cornice", side, "stands out", " ".join("%.2f" % v for v in prof[::4]))
    me.vertices.foreach_set("co", co.ravel())
    me.update()
    log("cornice points set", moved)


def drop_doubles(obj):
    """Faces that lie on another face fight over which is seen and flicker (2026-12-19): Tripo left some on the roof. A face
    goes when all of it but a corner lies within 8 mm of a face beside it that runs the same way, one of each pair."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.faces.ensure_lookup_table()
    bm.normal_update()
    tree = BVHTree.FromBMesh(bm)
    gone = set()

    def covered(f, p):
        vs = set(f.verts)
        for (_, _, i, _) in tree.find_nearest_range(p, 0.008):
            g = bm.faces[i]
            if g is not f and g.index not in gone and not (vs & set(g.verts)) and abs(g.normal.dot(f.normal)) > 0.97:
                return True
        return False

    for f in bm.faces:
        c = f.calc_center_median()
        if f.calc_area() < 1e-8 or not covered(f, c):
            continue
        vs = [v.co for v in f.verts]
        pts = [v.lerp(c, 0.1) for v in vs] + [vs[i - 1].lerp(vs[i], 0.5).lerp(c, 0.1) for i in range(len(vs))]
        if sum(covered(f, p) for p in pts) >= len(pts) - 1:   # all but a sliver: a gap that small does not show
            gone.add(f.index)
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in gone], context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    log("faces lying on others taken out", len(gone))


def outlines(obj, im, px):
    """The log house has dark lines painted along every edge, frame and board; this one had none and looked soft beside it
    (user, 2026-12-19). Its own edges and hollows are baked onto its unwrap, then darken its picture px into im."""
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 8
    sc.render.bake.margin = 6
    sc.render.bake.use_selected_to_active = False
    w_, h_ = im.size
    mask = bpy.data.images.new("edges", w_, h_, alpha=False, float_buffer=True)
    mask.colorspace_settings.name = "Non-Color"
    mask.pixels.foreach_set(np.tile(np.array([1, 1, 0, 1], np.float32), w_ * h_))
    m = bpy.data.materials.new("edges")
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    bev = nt.nodes.new("ShaderNodeBevel")
    bev.samples = 8
    bev.inputs["Radius"].default_value = 0.045
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.only_local = True
    ao.samples = 12
    ao.inputs["Distance"].default_value = 0.25
    cc = nt.nodes.new("ShaderNodeCombineColor")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = mask
    nt.links.new(bev.outputs["Normal"], dot.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[1])
    nt.links.new(dot.outputs["Value"], cc.inputs[0])
    nt.links.new(ao.outputs["AO"], cc.inputs[1])
    cc.inputs[2].default_value = 1.0   # baked here: the bake leaves the rest black, and Tripo's colour between the pieces must stay
    nt.links.new(cc.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    nt.nodes.active = tex
    keep = list(obj.data.materials)
    for i in range(len(obj.data.materials)):
        obj.data.materials[i] = m
    only(obj)
    bpy.ops.object.bake(type="EMIT")
    for i, k in enumerate(keep):
        obj.data.materials[i] = k
    mk = np.empty(w_ * h_ * 4, np.float32)
    mask.pixels.foreach_get(mk)
    mk = mk.reshape(-1, 4)
    edge = np.clip((1 - mk[:, 0] - 0.025) / 0.1, 0, 1)
    hollow = np.clip((0.8 - mk[:, 1]) / 0.5, 0, 1)
    dark = np.maximum(edge, 0.55 * hollow) * (mk[:, 2] > 0.5)
    c = px.reshape(-1, 4).copy()
    c[:, :3] *= (1 - 0.78 * dark)[:, None]
    im.pixels.foreach_set(c.ravel())
    im.save()
    return c
    log("outlines: edges %.1f%%, hollows %.1f%% of the picture" % (100 * (edge > 0.5).mean(), 100 * (hollow > 0.5).mean()))


AGAIN = "--again" in sys.argv   # from the saved .blend: the shadow, the notes and the export again, without baking
BLEND = os.path.join(ROOT, "source", "tripo", NAME + ".blend")
if AGAIN:
    bpy.ops.wm.open_mainfile(filepath=BLEND)
    lo = bpy.data.objects["office"]
    me = lo.data
    mat = me.materials[0]
    sc = bpy.context.scene
    for o in [o for o in bpy.data.objects if o is not lo]:
        bpy.data.objects.remove(o)
    lo.parent = None
    log("from", BLEND)
    plain(lo)
    outward(lo)
else:
    # ---------------------------------------------------------------- original --
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC)
    hi = next(o for o in bpy.data.objects if o.type == "MESH")
    hi.name = "original"
    s = LONG / hi.dimensions.x
    hi.scale = (s, s, s)
    only(hi)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    old = hi.data
    hi.data = evaluated(hi, "WELD", merge_threshold=0.0005)
    bpy.data.meshes.remove(old)
    log("original", tuple(round(d, 2) for d in hi.dimensions), len(hi.data.polygons), "tris")

    if len(hi.data.polygons) <= TRIS * 2:
        # ---------------------------------------------------------------- already light --
        # Tripo's own export of about 20,000 triangles: its unwrap uses the texture well enough, so its pictures stay.
        lo = hi
        sc = bpy.context.scene
        lo.name = "office"
        me = lo.data
        me.name = "office"
        mat = lo.active_material
        os.makedirs(TEX, exist_ok=True)
        for key, part in (("c", "basecolor"), ("rm", "_rm"), ("n", "normal")):
            node = next(n for n in mat.node_tree.nodes if n.type == "TEX_IMAGE" and part in n.image.name)
            src_im = node.image
            w_, h_ = src_im.size
            px = np.empty(w_ * h_ * 4, np.float32)
            src_im.pixels.foreach_get(px)
            im = bpy.data.images.new("%s_%s" % (NAME, key), w_, h_)   # a true PNG: a copy saved keeps Tripo's JPEG bytes
            im.colorspace_settings.name = src_im.colorspace_settings.name
            im.pixels.foreach_set(px)
            im.filepath_raw = os.path.join(TEX, "%s_%s.png" % (NAME, key))
            im.file_format = "PNG"
            im.save()
            if key == "c":
                colour = (im, px)
        plain(lo)
        only(lo)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))
        outward(lo)
        fit = fit_roof(lo)
        clean_cornice(lo, fit["roof"], fit["z_rim"], fit["near"])
        colour = new_roof(lo, fit, *colour)
        drop_doubles(lo)
        outlines(lo, *colour)   # before the windows and patches: their copies share the picture of what they copy
        windows(lo)
    else:
        # ---------------------------------------------------------------- light one --
        me = evaluated(hi, "DECIMATE", decimate_type="COLLAPSE", ratio=TRIS / len(hi.data.polygons), use_collapse_triangulate=True)
        me.name = "office"
        lo = bpy.data.objects.new("office", me)
        bpy.context.scene.collection.objects.link(lo)
        me.materials.clear()
        while me.uv_layers:
            me.uv_layers.remove(me.uv_layers[0])
        me.uv_layers.new(name="UVMap")

        # how open each side of a face is to the sky and the sides (nobody looks from below the ground)
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        tree = BVHTree.FromBMesh(bm)
        g = (1 + 5 ** 0.5) / 2
        dirs = []
        for i in range(96):
            z = 1 - 2 * (i + 0.5) / 96
            r = math.sqrt(1 - z * z)
            a = 2 * math.pi * i / g
            if z > -0.12:
                dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))


        def openness(c, n):
            tot = hit = 0
            for dv in dirs:
                if dv.dot(n) < 0.1:
                    continue
                tot += 1
                if tree.ray_cast(c + n * 0.02, dv, 80.0)[0] is None:
                    hit += 1
            return hit / tot if tot else 0.0


        vis = np.zeros(len(bm.faces))
        flip = []
        for f in bm.faces:
            c = f.calc_center_median()
            a, b = openness(c, f.normal), openness(c, -f.normal)
            vis[f.index] = max(a, b)
            if b > a + 0.15:
                flip.append(f)
        bmesh.ops.reverse_faces(bm, faces=flip)
        bm.to_mesh(me)
        bm.free()
        log("faces turned outwards", len(flip), "hidden", int((vis < 0.03).sum()))
        plain(lo)
        outward(lo)

        only(lo)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.0)
        bpy.ops.object.mode_set(mode="OBJECT")
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))

        # islands nobody sees get almost no texture, undersides little
        bm = bmesh.new()
        bm.from_mesh(me)
        uv = bm.loops.layers.uv.active
        par = list(range(len(bm.faces)))


        def find(i):
            while par[i] != i:
                par[i] = par[par[i]]
                i = par[i]
            return i


        for e in bm.edges:
            if len(e.link_faces) != 2:
                continue
            f1, f2 = e.link_faces
            a = {l.vert.index: l[uv].uv.copy().freeze() for l in f1.loops if l.vert in e.verts}
            b = {l.vert.index: l[uv].uv.copy().freeze() for l in f2.loops if l.vert in e.verts}
            if all((a[k] - b[k]).length < 1e-6 for k in a):
                par[find(f1.index)] = find(f2.index)
        isl = {}
        for f in bm.faces:
            isl.setdefault(find(f.index), []).append(f)
        for fs in isl.values():
            area = max(sum(f.calc_area() for f in fs), 1e-9)
            seen = sum(vis[f.index] * f.calc_area() for f in fs) / area
            nz = sum(f.normal.z * f.calc_area() for f in fs) / area
            k = 0.12 if seen < 0.03 else 0.45 if nz < -0.6 else 1.0
            if k < 1.0:
                ls = [l for f in fs for l in f.loops]
                c = sum((l[uv].uv for l in ls), Vector((0, 0))) / len(ls)
                for l in ls:
                    l[uv].uv = c + (l[uv].uv - c) * k
        bm.to_mesh(me)
        bm.free()
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method="FRACTION", margin=0.0015, shape_method="CONCAVE")
        bpy.ops.object.mode_set(mode="OBJECT")
        log("unwrapped", len(isl), "islands")

        # ---------------------------------------------------------------- baking --
        sc = bpy.context.scene
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 1
        bk = sc.render.bake
        bk.use_selected_to_active = True
        bk.cage_extrusion = 0.05
        bk.max_ray_distance = 0.3
        bk.margin = 16
        hnt = hi.active_material.node_tree
        out = next(n for n in hnt.nodes if n.type == "OUTPUT_MATERIAL")
        pr = next(n for n in hnt.nodes if n.type == "BSDF_PRINCIPLED")
        tex = [n for n in hnt.nodes if n.type == "TEX_IMAGE"]
        t_base = next(n for n in tex if "basecolor" in n.image.name)
        t_rm = next(n for n in tex if n.image.name.endswith("_rm"))
        em = hnt.nodes.new("ShaderNodeEmission")
        mat = bpy.data.materials.new("baked_look")
        mat.use_nodes = True
        nt = mat.node_tree
        p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        me.materials.append(mat)
        img = {}
        for key, cs in (("c", "sRGB"), ("rm", "Non-Color"), ("n", "Non-Color")):
            im = bpy.data.images.new("%s_%s" % (NAME, key), BIG, BIG, alpha=False)
            im.colorspace_settings.name = cs
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = im
            img[key] = n
        only(lo)
        hi.select_set(True)
        for key, t in (("c", t_base), ("rm", t_rm)):
            hnt.links.new(t.outputs["Color"], em.inputs["Color"])
            hnt.links.new(em.outputs["Emission"], out.inputs["Surface"])
            nt.nodes.active = img[key]
            bpy.ops.object.bake(type="EMIT")
            log("baked", key)
        hnt.links.new(pr.outputs["BSDF"], out.inputs["Surface"])
        nt.nodes.active = img["n"]
        bpy.ops.object.bake(type="NORMAL", normal_space="TANGENT")
        log("baked n")
        # Where the light model is far from the original, rays hit the wrong surface and the normal points sideways or back:
        # pointed dark patches in the sun on the roof by the chimneys (2026-12-18). Such normals go back towards flat.
        px = np.empty(BIG * BIG * 4, np.float32)
        img["n"].image.pixels.foreach_get(px)
        px = px.reshape(-1, 4)
        v = px[:, :3] * 2 - 1
        k = np.clip((v[:, 2] - 0.15) / 0.3, 0, 1)[:, None]
        k = k * k * (3 - 2 * k)
        v = v * k + np.array([0, 0, 1], np.float32) * (1 - k)
        px[:, :3] = v / np.linalg.norm(v, axis=1, keepdims=True) * 0.5 + 0.5
        img["n"].image.pixels.foreach_set(px.ravel())
        log("normals put right", int((k < 1).sum()))
        os.makedirs(TEX, exist_ok=True)
        for key, n in img.items():
            n.image.scale(RES, RES)
            n.image.filepath_raw = os.path.join(TEX, n.image.name + ".png")
            n.image.file_format = "PNG"
            n.image.save()
        nt.links.new(img["c"].outputs["Color"], p.inputs["Base Color"])
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(img["rm"].outputs["Color"], sep.inputs[0])
        nt.links.new(sep.outputs[1], p.inputs["Roughness"])
        nt.links.new(sep.outputs[2], p.inputs["Metallic"])
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(img["n"].outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], p.inputs["Normal"])
        bpy.data.objects.remove(hi)


# ---------------------------------------------------------------- shadow --
# The whole model: a cut down copy bridges hollows such as roof valleys and porches with big faces that stand up to 0.4 m
# out of the walls and roof, and their shadows lay pointed dark patches on the house (2026-12-18).
sm = me.copy()
sm.name = "shadow"
while sm.uv_layers:
    sm.uv_layers.remove(sm.uv_layers[0])
sh = bpy.data.objects.new("shadow", sm)
bpy.context.scene.collection.objects.link(sh)
sm.materials.clear()
sm.materials.append(bpy.data.materials.new("shadow"))
log("shadow", len(sm.polygons), "tris")

# ---------------------------------------------------------------- measured on the model --
co = np.empty(len(me.vertices) * 3, np.float32)
me.vertices.foreach_get("co", co)
co = co.reshape(-1, 3)
top = float(co[:, 2].max())
band = co[(co[:, 2] > 0.45 * top) & (co[:, 2] < 0.58 * top)]   # the upper floor walls, above the porch roof
x0, x1, y0, y1 = (float(v) for v in (band[:, 0].min(), band[:, 0].max(), band[:, 1].min(), band[:, 1].max()))
porch = co[co[:, 1] < y0 - 0.3]
eaves = 0.62 * top
# chimneys: points of the roof higher than everything 0.8 to 1.2 m round them
tree = BVHTree.FromObject(lo, bpy.context.evaluated_depsgraph_get())
step = 0.2
xs = np.arange(co[:, 0].min(), co[:, 0].max(), step)
ys = np.arange(co[:, 1].min(), co[:, 1].max(), step)
H = np.zeros((len(xs), len(ys)))
for i, x in enumerate(xs):
    for j, y in enumerate(ys):
        h = tree.ray_cast(Vector((x, y, top + 5)), Vector((0, 0, -1)), 50.0)[0]
        H[i, j] = h.z if h else 0.0
ring = [(i, j) for i in range(-6, 7) for j in range(-6, 7) if 4.0 <= math.hypot(i, j) <= 6.0]
peaks = []
for i in range(6, len(xs) - 6):
    for j in range(6, len(ys) - 6):
        if H[i, j] > eaves and H[i, j] - max(H[i + a, j + b] for a, b in ring) > 0.35:
            peaks.append((float(xs[i]), float(ys[j]), float(H[i, j])))
chim = []
for x, y, h in sorted(peaks, key=lambda q: -q[2]):
    if all(math.hypot(x - c[0], y - c[1]) > 1.0 for c in chim):
        chim.append([x, y, h])
log("walls x %.2f..%.2f y %.2f..%.2f, eaves %.2f, top %.2f, chimneys %s" % (x0, x1, y0, y1, eaves, top, [[round(v, 2) for v in c] for c in chim]))


def g(x, y, z):   # Blender to Godot: fronts face -y here, +z there
    return [round(float(x), 2), round(float(z), 2), round(float(-y), 2)]


notes = [{"k": "door", "p": g(porch[:, 0].mean() if len(porch) else 0.0, porch[:, 1].min() if len(porch) else y0, 0.0), "a": 0.0, "w": 1.0}]
notes += [{"k": "smoke", "p": g(c[0], c[1], c[2] + 0.15), "a": 0.0, "r": 0.5} for c in chim]
notes += [{"k": "plant", "p": g(x1 - 1.6, y0 - 0.9, 0.1), "a": 0.0, "id": "scrub", "s": 0.4},
          {"k": "plant", "p": g(x1 + 0.8, y1 - 1.8, 0.1), "a": 0.0, "id": "scrub", "s": 0.5}]
path = os.path.join(ROOT, "assets", "halls.json")
data = json.load(open(path, encoding="utf8"))
data[NAME] = notes
text = "{\n" + ",\n".join(f'"{k}": {json.dumps(data[k])}' for k in sorted(data)) + "\n}\n"
with open(path, "w", encoding="utf8") as f:
    f.write(text)
path = os.path.join(ROOT, "assets", "solids.json")
data = json.load(open(path))
data[NAME] = [{"b": [round((x0 + x1) / 2, 2), round(eaves / 2, 2), round(-(y0 + y1) / 2, 2), round(x1 - x0, 2), round(eaves, 2), round(y1 - y0, 2), 0.0]}]
text = json.dumps(data, separators=(",", ":"))   # all of it first: a failure must not leave half a file
with open(path, "w") as f:
    f.write(text)
log("notes", notes)

# ---------------------------------------------------------------- export --
root = bpy.data.objects.new(NAME, None)
bpy.context.scene.collection.objects.link(root)
lo.parent = root
sh.parent = root
stand_in = bpy.data.materials.new("baked")   # the game puts shaders/baked.gdshader with the PNGs above on it
me.materials[0] = stand_in
bpy.ops.object.select_all(action="DESELECT")
for o in (root, lo, sh):
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "models", NAME + ".glb"), export_format="GLB", use_selection=True,
                          export_yup=True, export_apply=False, export_animations=False, export_tangents=True, export_materials="EXPORT")
me.materials[0] = mat
log("exported")
bpy.ops.wm.save_as_mainfile(filepath=BLEND)   # for later polish without baking again: --again

# ---------------------------------------------------------------- thumbnail, as build_models.py takes them --
sh.hide_render = True
sc.cycles.samples = 32
sc.cycles.use_denoising = True
sc.render.film_transparent = True
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGBA"
sc.view_settings.view_transform = "Standard"
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.72, 0.82, 1, 1)
bg.inputs["Strength"].default_value = 0.8
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 4.2
sun.data.angle = 0.03
sun.data.color = (1, 0.94, 0.84)
sun.rotation_euler = (math.radians(48), math.radians(12), math.radians(-28))
sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.type = "ORTHO"
cam.data.clip_end = 1000
sc.collection.objects.link(cam)
sc.camera = cam
pts = [Vector(v) for v in co]
cen = (Vector(co.min(0)) + Vector(co.max(0))) / 2
d = Vector((0.75, -1, 0.72)).normalized()
cam.location = cen + d * 200
cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
bpy.context.view_layer.update()
inv = cam.matrix_world.inverted()
q = [inv @ pt for pt in pts]
qx0, qx1, qy0, qy1 = min(v.x for v in q), max(v.x for v in q), min(v.y for v in q), max(v.y for v in q)
cam.location += cam.matrix_world.to_3x3() @ Vector(((qx0 + qx1) / 2, (qy0 + qy1) / 2, 0))
cam.data.ortho_scale = max(qx1 - qx0, qy1 - qy0) * 1.06
sc.render.resolution_x = sc.render.resolution_y = 256
sc.render.filepath = os.path.join(ROOT, "assets", "thumbs", NAME + ".png")
bpy.ops.render.render(write_still=True)
log("DONE")
