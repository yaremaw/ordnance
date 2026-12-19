class_name ClutterField
extends Node3D
## What lies around: stones and logs in the country, stacks, scrap and barrels beside the walls of the works. Only to look
## at, nothing can run into it. There are forty kinds and few of each, so many small MultiMeshes would cost more draw calls
## than they save: everything in a square is baked into one mesh with the material of all models. A square is baked when
## it comes near for the first time, and again only when building has changed what lies in it.
## Every point knows the foot of its thing; the shader lets things shrink into the ground where they are a few points high.

const SIDE := 80.0
const STEP := 4.0       ## metres the camera moves before the squares are looked at again
const SHADE := 75.0     ## metres up to which a square casts shadows

class Thing:
	var kind: String
	var at: Transform3D
	var p: Vector2
	var wide: float        ## metres around it that have to be free
	var rank: float        ## which of them a lower setting leaves out
	var tone: float
	var ours := false      ## on the building land: goes when something is built there

class Square:
	var things: Array[Thing] = []   ## from nature
	var yard: Array[Thing] = []     ## beside the buildings
	var node: MeshInstance3D
	var key := 0                    ## of what was baked
	var old := true
	var box: AABB
	var reach := 0.0
	var count := 0

var land: Landscape
var mat: ShaderMaterial
var _q: Dictionary = ClutterRules.QUALITY[2]
var _parts := {}        ## kind -> {v, n, c, uv, uv2, i, wide}
var _squares := {}
var _eye := Vector3.INF
var _busy := false      ## something in reach still has to be baked
var _mask: Image
var _job: Job
var _yards: Yards
var _again: Sim         ## the ground has changed while the yards were being arranged


func _init(l: Landscape) -> void:
	land = l
	name = "Clutter"


func _ready() -> void:
	mat = Models.body.duplicate()
	var s := Shader.new()
	s.code = Models.body.shader.code.replace("//LIMBS", """vec3 foot = CUSTOM0.xyz;
	lp.y -= foot.y;
	float ends = floor(CUSTOM0.w) * far_scale;
	VERTEX = mix(VERTEX, foot, smoothstep(0.75, 1.0, distance(foot, CAMERA_POSITION_WORLD) / ends));
	COLOR.rgb *= 0.8 + 0.3 * fract(CUSTOM0.w);
	TANGENT = abs(NORMAL.y) > 0.98 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), NORMAL));
	BINORMAL = cross(NORMAL, TANGENT);""").replace("uniform float dirt = 1.0;", "uniform float dirt = 1.0;\nuniform float far_scale = 1.0;")
	mat.shader = s
	_read_parts()
	_nature()


func _read_parts() -> void:
	var n := Models.scene("clutter").instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var a := mi.mesh.surface_get_arrays(0)
		var box := mi.mesh.get_aabb()
		_parts[String(mi.name)] = {"v": a[Mesh.ARRAY_VERTEX], "n": a[Mesh.ARRAY_NORMAL], "c": a[Mesh.ARRAY_COLOR], "uv": a[Mesh.ARRAY_TEX_UV], "uv2": a[Mesh.ARRAY_TEX_UV2],
			"i": a[Mesh.ARRAY_INDEX], "size": box.size, "wide": maxf(box.size.x, box.size.z) * 0.5}
	n.free()


static func _reach(kind: String) -> int:
	for k: String in ClutterRules.REACH:
		if kind.begins_with(k):
			return ClutterRules.REACH[k]
	return ClutterRules.REACH_ELSE


static func _pick(often: Dictionary, x: float) -> String:
	var all := 0.0
	for v: float in often.values():
		all += v
	x *= all
	for id: String in often:
		x -= often[id]
		if x < 0.0:
			return id
	return often.keys()[0]


func _square(p: Vector2) -> Square:
	return _squares.get_or_add(Vector2i((p / SIDE).floor()), Square.new())


func _thing(kind: String, p: Vector2, yaw: float, scale_: float, r: RandomNumberGenerator) -> Thing:
	var t := Thing.new()
	t.kind = kind
	t.p = p
	t.wide = float(_parts[kind].wide) * scale_
	t.rank = r.randf()
	t.tone = r.randf() * 0.99
	var g := land.ground_at(p)
	var up := Vector3(-g.y, 1.0, -g.z).normalized()
	var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	t.at = Transform3D(b.scaled_local(Vector3.ONE * scale_), Vector3(p.x, g.x - 0.02, p.y))
	return t


# ================================================================== nature ==
func _nature() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 23
	var noise := Geo.noise()
	for i in ClutterRules.SITES:
		var p := Geo.LAND.position - Vector2.ONE * 70.0 + (Geo.LAND.size + Vector2.ONE * 140.0) * Vector2(r.randf(), r.randf())
		var out := Geo.outside(p)
		if Geo.road_distance(p) < Geo.HIGHWAY_W + 5.0 or Geo.rail_distance(p) < Geo.RAIL_W + 3.0 or Geo.shore(p) < 16.0 or absf(out) < 3.0:
			continue
		var above := _above(p)
		var wood := above > 0.35
		if r.randf() > (ClutterRules.WOODS_SHARE if wood else ClutterRules.OPEN_SHARE + 0.25 * smoothstep(0.1, 0.4, noise.get_noise_2d(p.x * 5.0, p.y * 5.0 + 300))):
			continue
		var t := _thing(_pick(ClutterRules.WOODS if wood else ClutterRules.OPEN, r.randf()), p, r.randf() * TAU, r.randf_range(0.7, 1.35), r)
		t.ours = out < 0.0
		_square(p).things.append(t)
	# beside the tracks and the road
	var x := Geo.LAND.position.x - 120.0
	while x < Geo.LAND.end.x + 60.0:
		x += r.randf_range(22.0, 60.0)
		var d := Geo.rail_dir(x)
		var side := 1.0 if r.randf() < 0.5 else -1.0
		_beside(Vector2(x, Geo.rail_z(x)), d, side * r.randf_range(Geo.RAIL_W + 2.6, Geo.RAIL_W + 4.2), ClutterRules.RAILWAY, r)
	var u := 22.0
	while u < RoadNet.AWAY + 60.0:
		u += r.randf_range(12.0, 40.0)
		_beside(Geo.road_point(u), Geo.road_dir(u), (1.0 if r.randf() < 0.5 else -1.0) * r.randf_range(Geo.HIGHWAY_W + 1.5, Geo.HIGHWAY_W + 4.0), ClutterRules.HIGHWAY, r)
	# felled trunks and stumps round the clearing
	for i in 46:
		var p := FloraField._by_site(r, 24.0, 54.0)
		if Geo.road_distance(p) < 8.0 or Geo.glade(p) < 0.05:
			continue
		var t := _thing(_pick(ClutterRules.CLEARED, r.randf()), p, r.randf() * TAU, r.randf_range(0.8, 1.15), r)
		if not _square(p).things.any(func(o: Thing) -> bool: return o.p.distance_to(p) < (o.wide + t.wide) * 0.8):
			t.ours = true
			_square(p).things.append(t)


func _beside(p: Vector2, along: Vector2, off: float, often: Dictionary, r: RandomNumberGenerator, loose := 0.25) -> void:
	p += Vector2(-along.y, along.x) * off
	var out := Geo.outside(p)
	if absf(out) < 3.5 or Geo.shore(p) < 16.0:
		return
	var t := _thing(_pick(often, r.randf()), p, -along.angle() + r.randf_range(-loose, loose), 1.0, r)
	if Geo.road_distance(p) < Geo.HIGHWAY_W + 1.0 + (t.wide if loose > 0.0 else 0.0) or Geo.rail_distance(p) < Geo.RAIL_W + 0.8 + minf(t.wide, 1.4):
		return
	t.ours = out < 0.0
	_square(p).things.append(t)


func _above(p: Vector2) -> float:
	var c := Vector2i((p - FloraField.CANOPY.position) / FloraField.CANOPY_TEXEL)
	var img := land.flora.canopy
	return img.get_pixelv(c).r if Rect2i(Vector2i.ZERO, img.get_size()).has_point(c) else 0.0


# ==================================================================== yards ==
## Called when the mask of the ground has been made: puts things beside the walls where there is room, and takes away
## what nature had left where something has been built. Works on another thread; what lay there before stays until then.
func arrange(sim: Sim) -> void:
	_mask = land._wear
	if _yards:
		_again = sim
		return
	_again = null
	_yards = Yards.new()
	_yards.field = self
	_yards.mask = _mask
	_yards.buildings = sim.buildings.values()
	_yards.roads = sim.roads.values().map(func(q: Dictionary) -> Array: return [Geo.bounds(q.pts, 14.0), q.pts.duplicate()])
	_yards.pylons = sim.pylons.values().map(func(q: Dictionary) -> Vector2: return q.pos)
	_yards.task = WorkerThreadPool.add_task(_yards.run, true, "yards")


func _use_yards() -> void:
	WorkerThreadPool.wait_for_task_completion(_yards.task)
	for k: Vector2i in _yards.out:
		_squares.get_or_add(k, Square.new())
	for k: Vector2i in _squares:
		_squares[k].yard.assign(_yards.out.get(k, []))
		_squares[k].old = true
	_yards = null
	_busy = true
	_eye = Vector3.INF
	if _again:
		arrange(_again)


class Yards:
	var field: ClutterField
	var task := -1
	var mask: Image
	var buildings: Array
	var roads: Array       ## [box around it with room for a thing, line]
	var pylons: Array
	var out := {}          ## square -> Array of Thing

	func run() -> void:
		if not ClutterRules.YARD_SHARE:   # nothing lies round the houses any more
			return
		for b: Building in buildings:
			if b.def.cat in ["production", "logistics", "power", "support"] and not b.role in ["parking", "water_tower"]:
				_yard(b)

	func _yard(b: Building) -> void:
		var r := RandomNumberGenerator.new()
		r.seed = hash(Vector3i(b.id, roundi(b.pos.x), roundi(b.pos.y)))
		var often: Dictionary = ClutterRules.YARDS.get(b.def_id, ClutterRules.YARDS.get(b.role, ClutterRules.YARD))
		if b.role in ["hq", "housing", "canteen"]:
			return
		for side in 4:
			var l := Lanes.width(b, side) * 0.5 - 2.0
			var x := -l
			while x < l:
				x += ClutterRules.YARD_STEP * r.randf_range(0.6, 1.3)
				if r.randf() > ClutterRules.YARD_SHARE or x > l:
					continue
				var w := Lanes.wall(b, side, x)
				var n: Vector2 = w[1]
				if _gap(w[0] + n * 2.0) < 9.0:   # there they drive in and out
					continue
				var kind := ClutterField._pick(often, r.randf())
				for k in (2 if r.randf() < 0.35 else 1):   # often two of a kind side by side
					var size: Vector3 = field._parts[kind].size
					var p: Vector2 = w[0] + n * (0.7 + size.z * 0.5 + r.randf() * 0.5) + Vector2(-n.y, n.x) * k * (size.x + 0.5)
					var t := field._thing(kind, p, atan2(n.x, n.y) + r.randf_range(-0.12, 0.12) + (PI if r.randf() < 0.5 else 0.0), r.randf_range(0.95, 1.05), r)
					if _has_room(t):
						out.get_or_add(Vector2i((p / SIDE).floor()), []).append(t)

	## Metres to the next road, as far as that matters here.
	func _gap(p: Vector2) -> float:
		var d := Geo.road_distance(p) - Geo.HIGHWAY_W
		for q: Array in roads:
			if q[0].has_point(p):
				d = minf(d, Geo.distance_to_line(p, q[1]) - Geo.ROAD_W)
		return d

	func _has_room(t: Thing) -> bool:
		if not Geo.inside(t.p, t.wide + 1.0) or Geo.shore(t.p) < 12.0 or Geo.rail_distance(t.p) < Geo.RAIL_W + 1.0 + t.wide or _gap(t.p) < 3.5 + t.wide:
			return false
		if not ClutterField._is_free(mask, t, true):
			return false
		for o: Building in buildings:
			if o.distance(t.p) < minf(t.wide, 1.0) * 0.7:
				return false
		for q: Vector2 in pylons:
			if q.distance_to(t.p) < 1.5 + t.wide:
				return false
		return not out.get(Vector2i((t.p / SIDE).floor()), []).any(func(o: Thing) -> bool: return o.p.distance_to(t.p) < (o.wide + t.wide) * 0.85)


## Does the mask of the ground leave room for it?
static func _is_free(mask: Image, t: Thing, yard: bool) -> bool:
	var n := ceili(t.wide / Landscape.TEXEL)
	var c := Vector2i((t.p - Geo.LAND.position) / Landscape.TEXEL)
	for y in range(c.y - n, c.y + n + 1):
		for x in range(c.x - n, c.x + n + 1):
			if x < 0 or y < 0 or x >= mask.get_width() or y >= mask.get_height():
				if yard:
					return false
				continue
			var q := mask.get_pixel(x, y)
			if q.b > 0.2 or (not yard and (q.r > 0.25 or q.g > 0.2)):
				return false
	return true


# ================================================================== picture ==
func apply_quality() -> void:
	var q: Dictionary = ClutterRules.QUALITY[clampi(Settings.v.grass, 0, ClutterRules.QUALITY.size() - 1)]
	if q == _q and _eye != Vector3.INF:
		return
	_q = q
	mat.set_shader_parameter("far_scale", q.reach)
	for s: Square in _squares.values():
		s.old = true
	_busy = true
	_eye = Vector3.INF


## Called for every picture with the place of the camera. One square is baked at a time.
func follow(eye: Vector3) -> void:
	if _mask == null or DisplayServer.get_name() == "headless":
		return
	if _yards and WorkerThreadPool.is_task_completed(_yards.task):
		_use_yards()
	if _job and WorkerThreadPool.is_task_completed(_job.task):
		_collect()
	var moved := eye.distance_squared_to(_eye) > STEP * STEP
	if not moved and not _busy:
		return
	_eye = eye
	_busy = false
	var best: Square
	var near := INF
	for key: Vector2i in _squares:
		var s: Square = _squares[key]
		var d := eye.distance_to(eye.clamp(s.box.position, s.box.end)) if s.node else \
			Vector3(maxf(absf(eye.x - (key.x + 0.5) * SIDE) - SIDE * 0.5, 0.0), eye.y, maxf(absf(eye.z - (key.y + 0.5) * SIDE) - SIDE * 0.5, 0.0)).length()
		var reach := (s.reach if s.node and not s.old else float(ClutterRules.REACH_ELSE)) * float(_q.reach)
		if s.node:
			s.node.visible = d < reach
			s.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < SHADE else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if s.old and d < reach + 30.0:
			_busy = true
			if d < near:
				near = d
				best = s
	if best and _job == null:
		_bake(best)


## The points of one square, put together on another thread.
class Job:
	var square: Square
	var things: Array[Thing]
	var parts: Dictionary
	var task := -1
	var arrays := []
	var reach := 0.0

	func run() -> void:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var foot := PackedColorArray()
		var ix := PackedInt32Array()
		for t in things:
			var a: Dictionary = parts[t.kind]
			var base := v.size()
			var far := ClutterField._reach(t.kind)
			reach = maxf(reach, far)
			v.append_array(t.at * (a.v as PackedVector3Array))
			n.append_array(Transform3D(t.at.basis.orthonormalized(), Vector3.ZERO) * (a.n as PackedVector3Array))
			c.append_array(a.c)
			uv.append_array(a.uv)
			uv2.append_array(a.uv2)
			var f := PackedColorArray()
			f.resize(a.v.size())
			f.fill(Color(t.at.origin.x, t.at.origin.y, t.at.origin.z, far + t.tone))
			foot.append_array(f)
			for i: int in a.i:
				ix.append(base + i)
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_CUSTOM0] = foot.to_byte_array().to_float32_array()
		arrays[Mesh.ARRAY_INDEX] = ix


func _bake(s: Square) -> void:
	s.old = false
	var l: Array[Thing] = []
	for t in s.things:
		if t.rank < float(_q.share) and (not t.ours or _is_free(_mask, t, false)):
			l.append(t)
	for t in s.yard:
		if t.rank < float(_q.share):
			l.append(t)
	var key := hash(l.map(func(t: Thing) -> Array: return [t.kind, t.p, t.rank]))
	if key == s.key and s.node:
		return
	s.key = key
	s.count = l.size()
	if l.is_empty():
		if s.node:
			s.node.mesh = null
		return
	_job = Job.new()
	_job.square = s
	_job.things = l
	_job.parts = _parts
	_job.task = WorkerThreadPool.add_task(_job.run, true, "clutter")


func _collect() -> void:
	WorkerThreadPool.wait_for_task_completion(_job.task)
	var s := _job.square
	if s.node == null:
		s.node = MeshInstance3D.new()
		s.node.material_override = mat
		add_child(s.node)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _job.arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	s.node.mesh = m
	s.box = m.get_aabb()
	s.reach = _job.reach
	_job = null
	_busy = true


func _exit_tree() -> void:
	if _job:
		WorkerThreadPool.wait_for_task_completion(_job.task)
	if _yards:
		WorkerThreadPool.wait_for_task_completion(_yards.task)


## For GrassDebug and the tests: squares shown and things in them.
func count() -> Vector2i:
	var out := Vector2i.ZERO
	for s: Square in _squares.values():
		if s.node and s.node.visible and s.node.mesh:
			out += Vector2i(1, s.count)
	return out
