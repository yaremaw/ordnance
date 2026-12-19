class_name FleetView
extends Node3D
## Draws everything on wheels inside the plant: forklifts, telehandlers, tugger trains, trucks, lorries and armour.
## Every part of every type is one MultiMesh for the whole map, so fifty vehicles cost no more draw calls than five.
## YardView uses the same parts for cranes and waiting pallets.

const MODEL := {"house": "fork_house", "electric": "fork_electric", "diesel": "fork_diesel", "telehandler": "telehandler", "heavy": "fork_heavy",
	"tugger": "tugger", "truck": "yard_truck", "lorry": "lorry"}
## Steered wheels: half the track, radius. Radius of the wheels that only roll.
const WHEELS := {"house": [0.28, 0.17, 0.22], "electric": [0.42, 0.21, 0.27], "diesel": [0.6, 0.34, 0.42], "telehandler": [0.94, 0.56, 0.56], "heavy": [0.94, 0.55, 0.62],
	"tugger": [0.44, 0.24, 0.27], "truck": [0.98, 0.5, 0.5], "lorry": [0.98, 0.52, 0.52]}
## From the fixed axle forwards to the middle of the pallet on the forks.
const LORRY_MID := 2.1       ## its model has the origin in the middle
const BED := 1.08            ## height of the truck's bed
const TRAILER := 0.46
const ROWS := [2.35, 1.1, -0.15, -1.4]   ## pallets on the bed of a truck, from its fixed axle
const GUN := -1.1            ## a gun on the bed, trails and barrel to the front
const TABLE := 0.6           ## height of the roller tables that forklifts work at
const PALLET := 0.13
const TILT := 0.07           ## a loaded mast leans back
const JOINT := Vector2(1.95, 1.72)   ## of the telehandler's boom: behind the axle, height
const TIP := 3.6             ## from the joint to the forks
const NO_SHADE := ["steer", "hook", "forks", "rail"]   ## too small for a shadow that anybody sees
const DISTANT := 190.0       ## metres of the camera from where no wheels are steered and every third picture is enough

var sim: Sim
var world: World
var _kit := {}               ## model -> {part: {mm, node, n, at}}
var _own := {}               ## rig -> {odo, s, trip, node}
var _turned := {}            ## tugger trains that are loaded from their end
var _high := {}              ## goods -> height of the load
var _guns := {}              ## paint -> [nodes]
var _gun_n := {}
var _roll_mat := {}
var _mid := Vector2.ZERO     ## what the camera looks at
var _far := 300.0
var _fine := true
var _planes: Array[Plane] = []   ## edges of the picture, empty when everything near enough is drawn
var _on := {}                ## connection -> its vehicles, for this picture
var _goods := {}             ## goods -> [is it a gun, its model]
var cull := true             ## leave out what is beside the picture
var _skip := 0
enum {EVERYTHING, HALLS, BAYS}
var _turn := HALLS
var _marks := {}
var warm := false            ## draws one of everything, behind the cover while the game starts
static var _shader: Shader


func attach(w: World) -> void:
	world = w
	sim = w.sim
	sim.transport.rig_removed.connect(_forget)


func _forget(id: int) -> void:
	_turned.erase(id)
	if _own.has(id):
		if _own[id].node:
			_own[id].node.queue_free()
		_own.erase(id)


# =================================================================== parts ==
## Materials whose wheels turn by the first number an instance carries.
func _rolling(m: Material) -> Material:
	var src := m as ShaderMaterial
	if src == null or src.shader != Models.body.shader:
		return m
	if _shader == null:
		_shader = Shader.new()
		_shader.code = Models.body.shader.code.replace("const float roll = 0.0;", "#define roll INSTANCE_CUSTOM.x\n")
	if not _roll_mat.has(src):
		var r: ShaderMaterial = src.duplicate()
		r.shader = _shader
		_roll_mat[src] = r
	return _roll_mat[src]


func _parts(id: String) -> Dictionary:
	if _kit.has(id):
		return _kit[id]
	var out := {}
	var n := Models.scene(id).instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = mi.mesh.duplicate()
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, _rolling(mesh.surface_get_material(i)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		_room(mm, 8)
		mm.visible_instance_count = 0
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.custom_aabb = AABB(Vector3(-420, -2, -420), Vector3(840, 40, 840))
		node.visible = false
		var plain := String(mi.name) in NO_SHADE or id == "empty_pallet"
		if plain:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		out[String(mi.name)] = {"mm": mm, "node": node, "n": 0, "at": mi.transform, "plain": plain, "shown": 0, "shade": true, "said": [], "rolls": []}
	n.free()
	_kit[id] = out
	return out


## Room for so many of a part. The renderer multiplies the paint by a colour of every instance as soon as it carries
## a number for its wheels, and that colour starts black: it has to be set to white every time.
static func _room(mm: MultiMesh, count: int) -> void:
	mm.instance_count = count
	for i in count:
		mm.set_instance_color(i, Color.WHITE)
	mm.set_meta("white", count)   # for the tests, without a window the renderer keeps no colours


## Puts one part into this picture. roll: metres its wheels have turned.
func put(id: String, part: String, xf: Transform3D, roll := 0.0) -> void:
	var p: Dictionary = _parts(id)[part]
	var mm: MultiMesh = p.mm
	if Models.keep:
		p.get_or_add("xfs", {})[p.n] = xf
	var i: int = p.n
	if i < mm.instance_count:   # most things stand still: what the renderer knows already is not said again
		var at: Array = p.said
		var rolls: Array = p.rolls
		if i >= at.size():
			at.append(xf)
			rolls.append(roll)
			mm.set_instance_transform(i, xf)
			mm.set_instance_custom_data(i, Color(roll, 0, 0, 0))
		else:
			if at[i] != xf:
				at[i] = xf
				mm.set_instance_transform(i, xf)
			if rolls[i] != roll:
				rolls[i] = roll
				mm.set_instance_custom_data(i, Color(roll, 0, 0, 0))
	p.n = i + 1


## Height of the load on a pallet, with the pallet.
func height(key: String) -> float:
	var base := Defs.base_of(key)
	if not _high.has(base):
		_high[base] = Models.mesh("item_" + base).get_aabb().end.y + PALLET
	return _high[base]


## A pallet of goods, or a gun. xf: middle of its underside, -z is the front of the vehicle that carries it.
func goods(key: String, xf: Transform3D) -> void:
	if not _goods.has(key):
		_goods[key] = [Fleet.is_gun(key), "item_" + Defs.base_of(key)]
	var g: Array = _goods[key]
	if g[0]:
		_gun(key, xf)
		return
	put("empty_pallet", "body", xf)
	put(g[1], "body", xf.translated_local(Vector3(0, PALLET, 0)))


## Guns are few and painted, so each one is a node. They travel with the barrel over the trails.
func _gun(key: String, xf: Transform3D) -> void:
	var spec := Defs.spec_of(key)
	var list: Array = _guns.get_or_add(spec, [])
	var i := int(_gun_n.get(spec, 0))
	_gun_n[spec] = i + 1
	if i >= list.size():
		var n := Models.make("howitzer", spec)
		(n.find_child("body") as Node3D).rotation.y = PI
		add_child(n)
		list.append(n)
	list[i].transform = xf
	list[i].visible = true


## Pallets on the forks of a vehicle, or on the table where the forks take them.
func stack(type: String, keys: Array, xf: Transform3D, h: float) -> void:
	var up := {}
	for i in keys.size():
		var x := (0.58 if i < 2 else -0.58) if type == "heavy" and keys.size() > 2 else 0.0
		var y: float = up.get(x, 0.0)
		goods(keys[i], xf.translated_local(Vector3(x, h + y, -float(HallFloor.REACH[type]))))
		up[x] = y + height(keys[i])


## Place of a pallet on the bed of a truck, seen from its fixed axle.
static func bed(i: int, key := "") -> Vector3:
	if Fleet.is_gun(key):
		return Vector3(0, BED, -GUN)
	return Vector3(0.6 if i % 2 else -0.6, BED, -float(ROWS[i / 2]))


## Place of a pallet on a trailer.
static func deck(i: int) -> Vector3:
	return Vector3(0, TRAILER, -0.66 if i % 2 == 0 else 0.66)


## Which place on the trailers a pallet takes. A train that came from the other side is loaded from its end, so that
## the pallets on the tables go straight over to it.
func place(v: Rig, i: int) -> int:
	return 3 - i if _turned.get(v.id, false) else i


static func frame(p: Vector3, y := 0.06) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -p.z - PI / 2), Vector3(p.x, y, p.y))


## The same on the ground that is there: up on a road, down in a yard, on the slope between them.
func stand(p: Vector3, y := 0.06) -> Transform3D:
	var at := Vector2(p.x, p.y)
	var back := world.roads.lift(at)
	var front := world.roads.lift(at + Vector2.from_angle(p.z) * 2.6)
	var out := frame(p, y + back)
	if absf(front - back) > 0.004:
		out.basis = out.basis * Basis(Vector3.RIGHT, atan((front - back) / 2.6))
	return out


static func keys_of(load: Array) -> Array:
	return load.map(func(p: Array) -> String: return p[0])


# ================================================================= picture ==
## Is a place near enough to what the camera shows?
func sees(p: Vector2, more := 0.0) -> bool:
	if p.distance_squared_to(_mid) > (_far + more) * (_far + more):
		return false
	for e in _planes:
		if e.normal.x * p.x + e.normal.y + e.normal.z * p.y - e.d > more:
			return false
	return true


## Is this picture one to draw the vehicles again? From far away they move less than a point of the screen in three.
func due() -> bool:
	_skip += 1
	if not warm and world.field == null and world.camera.dist > DISTANT and _skip < (3 if Game.time_scale() <= 1.0 else 2):
		return false
	_skip = 0
	return true


## What is worked out in this picture: EVERYTHING, or from a little farther away in turns the halls and the bays.
## What goes on there moves less than a point of the screen in two pictures. Vehicles on the road move in every one.
func turn() -> int:
	if warm or world.field or world.camera.dist < 60.0 or world.camera.dist > DISTANT or _marks.size() < 3:
		return EVERYTHING
	_turn = BAYS if _turn == HALLS else HALLS
	return _turn


## Remembers how many of every part there are after a step (0 vehicles, 1 halls, 2 bays). Is it as many as last time?
## Then everything that comes after them still has its place and may stay as it is.
func mark(step: int) -> bool:
	var now := [_gun_n.duplicate()]
	for id: String in _kit:
		for part: String in _kit[id]:
			now.append(_kit[id][part].n)
	var same: bool = _marks.get(step) == now
	_marks[step] = now
	return same


## Goes on after a step that stays as it was.
func jump(step: int) -> void:
	var to: Array = _marks[step]
	_gun_n = to[0].duplicate()
	var i := 1
	for id: String in _kit:
		for part: String in _kit[id]:
			_kit[id][part].n = to[i]
			i += 1


func forget_marks() -> void:
	_marks = {}


## The vehicles of a connection, the same for the whole picture.
func rigs_of(route: int) -> Array:
	return _on.get(route, [])


func begin() -> void:
	var cam := world.camera
	_on = {}
	for v: Rig in sim.transport.traffic.rigs.values():
		if v.route:
			if not _on.has(v.route):
				_on[v.route] = []
			_on[v.route].append(v)
	_planes = []
	var eye := get_viewport().get_camera_3d()
	if cull and not warm and eye and (world.field != null or cam.dist <= DISTANT):
		_planes = eye.get_frustum().slice(2)   # left, top, right, bottom
	_mid = Geo.v2(world.field._pos if world.field else cam.target)
	_far = 170.0 if world.field else cam.dist * 1.5 + 60.0
	_fine = world.field != null or cam.dist < DISTANT
	for id: String in _kit:
		for part: String in _kit[id]:
			_kit[id][part].n = 0
	_gun_n = {}


func finish() -> void:
	var shade := world.field != null or world.camera.dist < 170.0
	for id: String in _kit:
		for part: String in _kit[id]:
			var p: Dictionary = _kit[id][part]
			var mm: MultiMesh = p.mm
			var n := mini(p.n, mm.instance_count)
			if p.n > mm.instance_count:   # more room, the rest is drawn from the next picture on
				mm.visible_instance_count = 0
				_room(mm, p.n + 8)
				p.said = []
				p.rolls = []
				n = 0
				_skip = 9
			if n != p.shown:   # nothing is said twice, every word to the renderer costs time
				p.shown = n
				mm.visible_instance_count = n
				p.node.visible = n > 0
			if not p.plain and p.shade != shade:
				p.shade = shade
				p.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for spec: String in _guns:
		for i in _guns[spec].size():
			_guns[spec][i].visible = i < int(_gun_n.get(spec, 0))


## How far a vehicle has come on its line, between the last two ticks.
func along(v: Rig) -> float:
	return lerpf(v.was, v.s, clampf(sim.frac / Sim.TICK, 0.0, 1.0))


func update() -> void:
	if warm:
		var at := Transform3D(Basis.IDENTITY, world.camera.target + Vector3(0, 1, 0))
		for id: String in MODEL.values() + ["trailer", "yard_crane", "bay_rope", "gun_cart"]:
			for part: String in _parts(id):
				put(id, part, at)
		for key: String in Fleet.LOADS:
			goods(key, at)
	for v: Rig in sim.transport.traffic.rigs.values():
		if not _own.has(v.id):
			_own[v.id] = {"odo": 0.0, "s": 0.0, "trip": -1, "node": null, "meshes": []}
		var o: Dictionary = _own[v.id]
		if v.leg == null or v.state == "away":
			if o.node:
				o.node.visible = false
			continue
		var s := along(v)
		var i := v.leg.index(s)
		if o.trip != v.trip:
			o.trip = v.trip
			o.s = s
		o.odo += (s - float(o.s)) * v.leg.gear[i]
		o.s = s
		var p := v.leg.pose(s)
		var here := sees(Vector2(p.x, p.y), 12.0)
		if v.type == "armour":
			_armour(v, o, p, here)
		elif here:
			_draw_rig(v, o, s, i, stand(p))


## Tanks and guns on tracks are whole models with their own paint.
func _armour(v: Rig, o: Dictionary, p: Vector3, here: bool) -> void:
	if o.node == null:
		o.node = Models.make(Defs.model_of(v.key), Defs.paint_of(v.key))
		o.meshes = Models.rolling(o.node)
		add_child(o.node)
	o.node.visible = here
	if here:
		o.node.transform = stand(p, 0.08)
		for mi: MeshInstance3D in o.meshes:
			mi.set_instance_shader_parameter("roll", o.odo)


func _draw_rig(v: Rig, o: Dictionary, s: float, i: int, xf: Transform3D) -> void:
	var id: String = MODEL[v.type]
	var spec := Fleet.spec(v.type)
	var w: Array = WHEELS[v.type]
	var body := xf.translated_local(Vector3(0, 0, -LORRY_MID)) if v.type == "lorry" else xf
	put(id, "body", body, fposmod(o.odo, TAU * w[2]))
	if _fine:
		# steering wheels point where their own part of the body goes
		var turn := atan(float(spec.axle) * v.leg.at(v.leg.bend, s) * v.leg.gear[i])
		var roll := fposmod(o.odo / w[1] * 0.2, TAU * 0.2)
		for side: float in [-1.0, 1.0]:
			put(id, "steer", xf * Transform3D(Basis(Vector3.UP, -turn), Vector3(w[0] * side, w[1], -float(spec.axle))), roll)
	if HallFloor.REACH.has(v.type):
		_draw_forks(v, id, s, xf)
	elif v.type == "truck":
		if v.state == "drive":
			for k in v.load.size():
				goods(v.load[k][0], xf.translated_local(bed(k, v.load[k][0])))
	elif v.type == "tugger":
		for k in v.leg.trail.size():
			var t := stand(v.leg.trailer(k, s))
			put("trailer", "body", t, fposmod(o.odo, TAU * 0.2))
			if v.state == "drive":
				for d in [k * 2, k * 2 + 1]:
					var j := place(v, d)
					if j < v.load.size():
						goods(v.load[j][0], t.translated_local(deck(d)))


# =================================================================== forks ==
## How far loading or unloading has come, 0 to 1.
func progress(v: Rig) -> float:
	return clampf(1.0 - (v.t - sim.frac) / maxf(v.fit, 0.1), 0.0, 1.0)


## Height of the forks: low on the road, at the table in the bay, a little higher with a load above it.
func lift(v: Rig, s: float) -> float:
	var spec := Fleet.spec(v.type)
	var loaded := not v.load.is_empty()
	match v.state:
		"load":
			return TABLE - 0.07 * (1.0 - smoothstep(0.1, 0.6, progress(v))) + 0.16 * smoothstep(0.62, 0.95, progress(v))
		"unload":
			return TABLE + 0.16 * (1.0 - smoothstep(0.05, 0.4, progress(v))) - 0.07 * smoothstep(0.42, 0.62, progress(v))
		"drive":
			var reach: float = spec.clear - spec.dock
			var near := minf(s, v.leg.length - s)
			return lerpf(TABLE + (0.16 if loaded else -0.07), 0.22 if loaded else 0.12, smoothstep(reach + 0.2, reach + 4.2, near))
	return TABLE - 0.07   # between the rollers, pallets roll over the forks


## Has the vehicle the pallets on its forks, or does the table still hold them?
func holds(v: Rig) -> bool:
	match v.state:
		"load":
			return progress(v) > 0.62
		"unload":
			return progress(v) < 0.4
	return v.state == "drive"


func _draw_forks(v: Rig, id: String, s: float, xf: Transform3D) -> void:
	var h := lift(v, s)
	var keys := keys_of(v.load) if holds(v) else []
	var parts := _parts(id)
	if v.type == "telehandler":
		# the boom turns and grows so that the forks go straight up
		var up := h - 0.1
		var out := sqrt(TIP * TIP + up * up)
		var tilt := Basis(Vector3.RIGHT, atan2(up, TIP))
		var joint := xf.translated_local(Vector3(0, JOINT.y, JOINT.x))
		put(id, "boom", joint * Transform3D(tilt, Vector3.ZERO))
		put(id, "arm", joint * Transform3D(tilt, tilt * Vector3(0, 0, TIP - out)))
		put(id, "forks", xf.translated_local(Vector3(0, up, 0)))
		stack(v.type, keys, xf, up + 0.1)
		return
	var lean := 0.0
	if not keys.is_empty():
		lean = TILT * (1.0 - smoothstep(0.25, TABLE, h)) if v.state == "drive" else 0.0
	var at: Transform3D = parts["rail"].at
	var pivot := xf * Transform3D(Basis(Vector3.RIGHT, lean), at.origin)
	put(id, "rail", pivot)
	var mast := pivot.translated_local(-at.origin)
	put(id, "mast", mast.translated_local(Vector3(0, maxf(0.0, h - 0.2) * 0.5, 0)))
	put(id, "forks", mast.translated_local(Vector3(0, h - 0.06, 0)))
	stack(v.type, keys, mast, h)
