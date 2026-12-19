"""Draws what the scenario "dump" has written, without a window of the game.
blender -b --factory-startup -P look.py -- <folder> <name> <out.png> x y z dist yaw pitch   (place in the axes of the building, degrees)"""
import bpy, sys, struct, math
import numpy as np
from mathutils import Matrix, Vector
a = sys.argv[sys.argv.index("--") + 1:]
folder, name, out = a[:3]
px, py, pz, dist, yaw, pitch = map(float, a[3:9])
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
G = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
lines = open(f"{folder}/{name}.txt").read().split("\n")
cx, cy, cz, yb = map(float, lines[0].split())
base = Matrix.Translation((cx, cy, cz)) @ Matrix.Rotation(yb, 4, "Y")
inv = base.inverted()
cache = {}


def mesh(i):
    if i not in cache:
        b = open(f"{folder}/m{i}.bin", "rb").read()
        n, = struct.unpack_from("<I", b, 0); p = 4; V, C, F, off = [], [], [], 0
        for _ in range(n):
            nv, nc, ni = struct.unpack_from("<III", b, p); p += 12
            v = np.frombuffer(b, "<f4", nv * 3, p).reshape(-1, 3); p += nv * 12
            c = np.frombuffer(b, "<f4", nc * 4, p).reshape(-1, 4) if nc else np.full((nv, 4), 0.35, "f4"); p += nc * 16
            f = np.frombuffer(b, "<i4", ni, p).reshape(-1, 3); p += ni * 4
            V.append(v); C.append(c); F.append(f + off); off += nv
        if not nc:   # leaves and ground
            cache[i] = None
            return None
        V, C, F = map(np.concatenate, (V, C, F))
        m = bpy.data.meshes.new(str(i))
        m.from_pydata(V.tolist(), [], F[:, ::-1].tolist())
        col = m.color_attributes.new("c", "FLOAT_COLOR", "POINT")
        col.data.foreach_set("color", C.astype("f4").ravel())
        cache[i] = m
    return cache[i]


for l in lines[1:]:
    q = l.split()
    if len(q) != 13:
        continue
    v = list(map(float, q[1:]))
    if mesh(int(q[0])) is None:
        continue
    o = bpy.data.objects.new("o", mesh(int(q[0])))
    o.matrix_world = G @ inv @ Matrix((v[0:4], v[4:8], v[8:12], (0, 0, 0, 1)))
    bpy.context.scene.collection.objects.link(o)
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
s = sc.display.shading
s.light, s.color_type, s.show_cavity, s.show_shadows = "STUDIO", "VERTEX", True, True
s.cavity_type = "BOTH"
sc.view_settings.view_transform = "Standard"
sc.render.resolution_x, sc.render.resolution_y = 1500, 900
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.lens = 40; cam.data.clip_end = 2000
t = G @ Vector((px, py, pz))
y, p = math.radians(yaw), math.radians(pitch)
d = G.to_3x3() @ Vector((math.sin(y) * math.cos(p), math.sin(p), math.cos(y) * math.cos(p)))
cam.location = t + d * dist
cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("DREW", len(lines))
