"""Generates every GLB model and UI thumbnail for Ordnance.

    D:\\blender.exe -b --factory-startup -P tools/blender/build_models.py -- [name ...] [--no-thumbs]

"name+" builds that model and all that follow.

Conventions: 1 unit = 1 m. Building fronts face -Y (south in game),
vehicles and ships face +Y (Godot -Z). Models live in buildings.py, halls.py (with interior.py), vehicles.py, fleet.py, tank.py and props.py,
the halls in works.py (with stroy.py). PREVIEW=1 only draws the picture, REFITS=1 with everything that can be added.
"""
import json
import math
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
import buildings
import kit_core  # noqa: E402
import clutter  # noqa: E402
import field  # noqa: E402
import fleet  # noqa: E402
import halls  # noqa: E402
import props  # noqa: E402
import railway  # noqa: E402
import chassis  # noqa: E402, F401  adds itself to vehicles.REG
import tank  # noqa: E402, F401  adds itself to vehicles.REG
import soviet_spg  # noqa: E402, F401  adds itself to vehicles.REG
import soviet_ifv  # noqa: E402, F401  adds itself to vehicles.REG
import soviet_apc  # noqa: E402, F401  adds itself to vehicles.REG
import soviet_gun  # noqa: E402, F401  adds itself to vehicles.REG
import soviet_truck  # noqa: E402, F401  adds itself to vehicles.REG
import vehicles  # noqa: E402
import works  # noqa: E402
import works_arms  # noqa: E402, F401  adds itself to works.REG
import works_big  # noqa: E402, F401  adds itself to works.REG
import works_people  # noqa: E402, F401  adds itself to works.REG
import works_small  # noqa: E402, F401  adds itself to works.REG
import works_modules  # noqa: E402, F401  adds itself to works.REG
import works_homes  # noqa: E402, F401  adds itself to works.REG
from kit_core import LAYERS, SIZES, delete, export, reset  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models")
THUMB = os.environ.get("THUMB_DIR") or os.path.join(ROOT, "assets", "thumbs")   # THUMB_DIR: look at models without touching the game icons
TEX = os.path.join(ROOT, "assets", "textures")
REG = {**buildings.REG, **halls.REG, **works.REG, **field.REG, **vehicles.REG, **fleet.REG, **props.REG, **clutter.REG, **railway.REG}
THUMBS = {  # name -> size in px
    **{n: 256 for n in ("hq raw_yard machine_shop chem_plant small_arms munitions foundry artillery_plant engine_works "
                        "vehicle_assembly warehouse truck_depot rail_station rail_warehouse rail_crane loco_shed power_plant housing canteen design_bureau "
                        "boiler_house repair_shop motor_pool open_store substation water_tower parking "
                        "site_office diesel_generator supply_shed gun_hangar lathe_shop store_shed dispatch_garage crew_huts field_kitchen "
                        "cartridge_shop powder_hut grenade_shop forge tool_room boiler_hut transformer_kiosk diesel_station drawing_office dormitory "
                        "rifle_works machine_hall shell_shop small_foundry motor_workshop garage_row "
                        "firing_line target_row blast_pit arty_pad bunker_target hulk_target obstacle_course telemetry").split()},
    **{n: 256 for n in "rifle ammo grenade shell howitzer apc tank spg ifv truck trooper tank_b tank_p spg_m ifv_p apc_k truck_k "
                        "fork_house fork_electric fork_diesel telehandler fork_heavy tugger yard_truck".split()},
    **{n: 128 for n in "item_steel item_chemicals item_electronics item_parts item_explosives item_castings item_engine".split()},
}


def setup_render():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 32
    sc.cycles.use_denoising = True
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    sc.world = w
    if w.node_tree is None:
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
    return cam


def image(name):
    im = bpy.data.images.load(os.path.join(TEX, name), check_existing=True)
    im.alpha_mode = "CHANNEL_PACKED"
    if not name.endswith("_c.png"):
        im.colorspace_settings.name = "Non-Color"
    return im


def studio_material(kind, tint=(0.5, 0.5, 0.5)):
    """Cycles version of the game shaders, only used for the thumbnails. Needs the corner attributes layer and size."""
    m = bpy.data.materials.new("studio_" + kind)
    if m.node_tree is None:
        m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if kind == "hot":
        bsdf.inputs["Emission Color"].default_value = (1, 0.3, 0.05, 1)
        bsdf.inputs["Emission Strength"].default_value = 3
        return m
    if kind == "glass":
        bsdf.inputs["Base Color"].default_value = (0.035, 0.06, 0.08, 1)
        bsdf.inputs["Roughness"].default_value = 0.08
        return m

    def node(t, **kw):
        n = nt.nodes.new(t)
        for k, v in kw.items():
            setattr(n, k, v)
        return n

    def math_(op, a, b):
        n = node("ShaderNodeMath", operation=op)
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                nt.links.new(v, n.inputs[i])
        return n.outputs[0]

    def mix(op, a, b):
        n = node("ShaderNodeMix", data_type="RGBA", blend_type=op)
        n.inputs["Factor"].default_value = 1
        for s, v in ((6, a), (7, b)):
            if isinstance(v, tuple):
                n.inputs[s].default_value = (*v, 1)
            else:
                nt.links.new(v, n.inputs[s])
        return n.outputs[2]
    uv = node("ShaderNodeSeparateXYZ")
    nt.links.new(node("ShaderNodeUVMap", uv_map="UV").outputs[0], uv.inputs[0])
    layer = node("ShaderNodeAttribute", attribute_name="layer").outputs["Fac"]
    size = node("ShaderNodeAttribute", attribute_name="size").outputs["Fac"]
    fv = math_("FRACT", math_("DIVIDE", uv.outputs[1], size), 0)
    v = math_("DIVIDE", math_("ADD", math_("SUBTRACT", len(LAYERS) - 1, layer), fv), len(LAYERS))
    vec = node("ShaderNodeCombineXYZ")
    nt.links.new(math_("DIVIDE", uv.outputs[0], size), vec.inputs[0])
    nt.links.new(v, vec.inputs[1])
    tex = node("ShaderNodeTexImage", image=image("surf_c.png"))
    nrm = node("ShaderNodeTexImage", image=image("surf_n.png"))
    for t in (tex, nrm):
        nt.links.new(vec.outputs[0], t.inputs[0])
    g = node("ShaderNodeGamma")
    g.inputs[1].default_value = 2.2
    nt.links.new(node("ShaderNodeVertexColor", layer_name="Col").outputs[0], g.inputs[0])
    col = mix("MULTIPLY", mix("MULTIPLY", g.outputs[0], tex.outputs[0]), (2, 2, 2))
    if kind == "paint":
        col = mix("MULTIPLY", col, tint)
    nt.links.new(col, bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs[1], bsdf.inputs["Roughness"])
    nm = node("ShaderNodeNormalMap", uv_map="UV")
    nm.inputs["Strength"].default_value = 0.8
    rgb = node("ShaderNodeSeparateColor")
    nt.links.new(nrm.outputs[0], rgb.inputs[0])
    comb = node("ShaderNodeCombineColor")
    nt.links.new(rgb.outputs[0], comb.inputs[0])
    nt.links.new(rgb.outputs[1], comb.inputs[1])
    comb.inputs[2].default_value = 1
    nt.links.new(comb.outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    return m


def studio(root, name):
    """Swaps the export materials for the studio ones."""
    tint = (0.21, 0.23, 0.125)
    cache = {}
    for ob in root.children:
        me = ob.data
        uv2 = me.uv_layers["UV2"].uv
        la = me.attributes.new("layer", "FLOAT", "CORNER")
        sz = me.attributes.new("size", "FLOAT", "CORNER")
        for i in range(len(uv2)):
            k = int(uv2[i].vector[0] + 0.5)
            la.data[i].value = k
            sz.data[i].value = SIZES[min(k, len(SIZES) - 1)]
        for i, mat in enumerate(me.materials):
            k = mat.name.split(".")[0]
            if k not in cache:
                cache[k] = studio_material(k, tint)
            me.materials[i] = cache[k]
    return list(cache.values())


# steered wheels are parts of their own and lie in the middle: half the track, height, place along the vehicle
STEERED = {"fork_house": (0.28, 0.17, -0.8), "fork_electric": (0.42, 0.21, -1.35), "fork_diesel": (0.6, 0.34, -2.1), "telehandler": (0.94, 0.56, -1.4), "fork_heavy": (0.94, 0.55, -3.2),
           "tugger": (0.44, 0.24, 1.15), "yard_truck": (0.98, 0.5, 4.3)}


def thumbnail(root, name, cam, px):
    sc = bpy.context.scene
    if name in STEERED:
        x, z, y = STEERED[name]
        w = next(o for o in root.children if o.name.split(".")[0] == "steer")
        twin = bpy.data.objects.new("steer2", w.data.copy())
        sc.collection.objects.link(twin)
        twin.parent = root
        w.location = (x, y, z)
        twin.location = (-x, y, z)
    mats = studio(root, name)
    bpy.context.view_layer.update()
    if os.environ.get("OPEN"):  # look inside
        for o in root.children:
            o.hide_render = o.name.startswith("shell")
    if not os.environ.get("REFITS"):
        for o in root.children:
            o.hide_render = o.hide_render or o.name.startswith(("refit_", "lv"))
    else:
        for o in root.children:
            o.hide_render = o.hide_render or o.name.startswith("bare_")
    pts = [o.matrix_world @ v.co for o in root.children for v in o.data.vertices]
    cen = (Vector([min(p[i] for p in pts) for i in range(3)]) + Vector([max(p[i] for p in pts) for i in range(3)])) / 2
    d = Vector((0.75, -1, 0.72))
    if name in ("howitzer", "apc", "tank", "spg", "truck", "trooper", "ifv", "tank_b", "tank_p", "spg_m", "ifv_p", "apc_k", "truck_k") + tuple(STEERED):
        d = Vector((0.95, 0.8, 0.5))
    if name == "rifle":
        d = Vector((0.12, -1, 0.1))
    if os.environ.get("BACK"):
        d.x, d.y = -d.x, -d.y
    d.normalize()
    cam.location = cen + d * 200
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    q = [inv @ p for p in pts]
    x0, x1, y0, y1 = min(p.x for p in q), max(p.x for p in q), min(p.y for p in q), max(p.y for p in q)
    cam.location += cam.matrix_world.to_3x3() @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0))
    cam.data.ortho_scale = max(x1 - x0, y1 - y0) * 1.06
    sc.render.resolution_x = sc.render.resolution_y = px
    sc.render.filepath = os.path.join(os.environ.get("THUMB_DIR", THUMB), name + ".png")
    bpy.ops.render.render(write_still=True)
    for m in mats:
        bpy.data.materials.remove(m)


def writing(path):
    """Opens a file to write. Another program, such as a virus scanner, may hold it for a moment."""
    for i in range(40):
        try:
            return open(path, "w")
        except OSError:
            time.sleep(0.25)
    return open(path, "w")


def solids(name, model):
    """Collision boxes and hulls of a building go to assets/solids.json, without those that sit inside another."""
    def inside(a, b):
        ca, sa = math.cos(a["b"][6]), math.sin(a["b"][6])
        cb, sb = math.cos(b["b"][6]), math.sin(b["b"][6])
        for i in (-0.5, 0.5):
            for j in (-0.5, 0.5):
                x, z = a["b"][3] * i, a["b"][5] * j
                x, z = a["b"][0] + x * ca + z * sa - b["b"][0], a["b"][2] - x * sa + z * ca - b["b"][2]
                if abs(x * cb - z * sb) > b["b"][3] / 2 + 0.12 or abs(x * sb + z * cb) > b["b"][5] / 2 + 0.12:
                    return False
        return a["b"][1] + a["b"][4] / 2 < b["b"][1] + b["b"][4] / 2 + 0.12 and a["b"][1] - a["b"][4] / 2 > b["b"][1] - b["b"][4] / 2 - 0.12
    todo = sorted(model.solids, key=lambda e: -e["b"][3] * e["b"][4] * e["b"][5])
    keep = []
    for e in todo:
        if not any("h" not in k and inside(e, k) for k in keep):
            keep.append(e)
    path = os.path.join(ROOT, "assets", "solids.json")
    data = json.load(open(path)) if os.path.exists(path) else {}
    data[name] = keep
    with writing(path) as f:
        json.dump(data, f, separators=(",", ":"))
    print("SOLIDS %s %d of %d" % (name, len(keep), len(todo)))
    walls(data)


def walls(data):
    """The long walls of every building at the height of a door, for assets/walls.json: hatches reach back to them."""
    out = {}
    for name, boxes in data.items():
        out[name] = [[round(v, 2) for v in (b[0], b[2], b[3], b[5])] for b in (e["b"] for e in boxes if "h" not in e)
                     if abs(b[6]) < 0.01 and b[1] - b[4] / 2 < 1.6 < b[1] + b[4] / 2 - 1.2 and min(b[3], b[5]) < 0.6 and max(b[3], b[5]) > 3.5]
    with writing(os.path.join(ROOT, "assets", "walls.json")) as f:
        json.dump(out, f, separators=(",", ":"))


# halls that are one house without yard, annex or anything around it (user, 2026-12-17); the others are yards by nature
# or tied to the tracks
SINGLE = ("raw_yard artillery_plant machine_shop small_arms chem_plant munitions foundry engine_works warehouse truck_depot "
          "power_plant housing canteen design_bureau boiler_house repair_shop motor_pool hq vehicle_assembly").split()


def single(m, n):
    x, y, w, d = m.main
    m.part("body").at()
    a, b = w / 2 + 0.3, d / 2 + 0.3
    m.hull([(x + i * (a - k), y + j * (b - k), z) for i in (-1, 1) for j in (-1, 1) for k, z in ((0, 0), (0.12, 0.15))], "slabd", bev=0)
    m.trim(x, y, w, d)
    print(f"HOUSE {n} {w + 1.0:.1f} {d + 1.0:.1f}", flush=True)


def remember(name, notes):
    """Work places, conveyor lines and crane runs of the halls go to assets/halls.json."""
    if not notes:
        return
    path = os.path.join(ROOT, "assets", "halls.json")
    data = json.load(open(path, encoding="utf8")) if os.path.exists(path) else {}
    data[name] = notes
    with open(path, "w", encoding="utf8") as f:
        f.write("{\n" + ",\n".join(f'"{k}": {json.dumps(data[k])}' for k in sorted(data)) + "\n}\n")


# made from a Tripo model the user generated, by their own script: never built here
TRIPO = {"site_office": "tools/blender/tripo_office.py",
         "log_house": "tools/blender/tripo_office.py, the first Site Office of 2026-12-18 (its glb and textures, renamed)"}


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    thumbs = "--no-thumbs" not in args
    px = int(os.environ.get("THUMB_PX", 0))
    names = [a for a in args if not a.startswith("--")] or list(REG)
    if names[0].endswith("+"):  # name+ = this model and everything after it
        names = list(REG)[list(REG).index(names[0][:-1]):]
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(THUMB, exist_ok=True)
    reset()
    cam = setup_render()
    for n in names:
        if n in TRIPO:
            print(f"SKIP {n}: made by {TRIPO[n]}", flush=True)
            continue
        t = time.time()
        kit_core.BUILDING[0] = n in buildings.REG or n in halls.REG or n in works.REG or n in ("rail_station", "rail_warehouse", "loco_shed", "rail_platform", "rail_gantry")
        made = REG[n]()
        kit_core.BUILDING[0] = False
        if n in SINGLE and not getattr(made, "trimmed", False):
            single(made, n)
        preview = bool(os.environ.get("PREVIEW"))
        if not preview:
            remember(n, made.notes)
            if n in buildings.REG or n in halls.REG or n in works.REG or n in ("rail_station", "rail_warehouse", "rail_crane", "loco_shed"):
                solids(n, made)
        root, tris = made.finish()
        for again in range(0 if preview else 20):   # another program, such as a virus scanner, may hold the file for a moment
            try:
                export(root, os.path.join(OUT, n + ".glb"))
                break
            except (OSError, RuntimeError):
                time.sleep(0.5)
        if thumbs and (n in THUMBS or px):
            thumbnail(root, n, cam, px or THUMBS[n])
        delete(root)
        print(f"MODEL {n:18s} {tris:6d} tris {time.time() - t:5.1f}s", flush=True)


main()
