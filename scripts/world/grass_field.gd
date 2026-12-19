class_name GrassField
extends Node3D
## Grass on the land: squares of 32 m, worked out on other threads, the ones near the camera first, and kept afterwards.
## A square is one MultiMesh, plus one for the heads of flowers near the camera. Nothing happens for a single clump while
## playing: the shader bends and thins them, and only when the camera has moved a few metres this script looks which squares
## to show, with how many blades and how many of their clumps. What grows where is in GrassRules.

const SIDE := 32.0
const STEP := 3.0           ## metres the camera moves before the squares are looked at again
const PAUSE := 120          ## milliseconds from one square out of sight to the next, so that the game keeps its processor
const AHEAD := 380.0   ## metres around the camera in which the grass is worked out in advance
const JOBS := 2             ## squares in work at the same time
const ROW := 16             ## numbers of an instance: transform 12, colour 4
const CELL := 1.28          ## metres between the places where a square looks at the ground first
const CELLS := 26


class Square:
	var key: Vector2i
	var buf: PackedFloat32Array
	var flowers: PackedFloat32Array
	var box: AABB
	var node: MultiMeshInstance3D   ## only while it is in sight
	var heads: MultiMeshInstance3D
	var old := false        ## the ground has changed since
	var split: Split        ## the same clumps in quarters, once the camera has been close
	var parts: Array[MultiMeshInstance3D] = []


## The clumps of a square in four lists, worked out on another thread when the camera comes near. The finest mesh has
## five times the triangles of the next one, and with whole squares most of them would be too far away to be seen.
class Split:
	var task := -1
	var from: PackedFloat32Array
	var bufs: Array[PackedFloat32Array] = []

	func run() -> void:
		var a := PackedFloat32Array()
		var b := PackedFloat32Array()
		var c := PackedFloat32Array()
		var d := PackedFloat32Array()
		for i in range(0, from.size(), ROW):
			var row := from.slice(i, i + ROW)
			if row[3] < SIDE * 0.5:
				if row[11] < SIDE * 0.5:
					a.append_array(row)
				else:
					b.append_array(row)
			elif row[11] < SIDE * 0.5:
				c.append_array(row)
			else:
				d.append_array(row)
		bufs = [a, b, c, d]


## One square in work on another thread. Reads only what it was given.
class Job:
	var key: Vector2i
	var task := -1
	var old := false
	var land: Landscape
	var q: Dictionary
	var roads: Dictionary         ## RoadView._near
	var mask: PackedByteArray
	var size: Vector2i
	var noise: PackedByteArray
	var canopy: PackedByteArray   ## FloraField.canopy
	var canopy_wide := 1
	var trees: FastNoiseLite
	var buf := PackedFloat32Array()
	var flowers := PackedFloat32Array()
	var low := 0.0
	var high := 0.0
	var took := 0           ## microseconds
	var _chance := PackedFloat32Array()
	var _what := PackedInt32Array()
	var _tones := PackedColorArray()

	func _worn(p: Vector2, c: int) -> float:
		var x := (p.x - Geo.LAND.position.x) / Landscape.TEXEL - 0.5
		var y := (p.y - Geo.LAND.position.y) / Landscape.TEXEL - 0.5
		var i := int(floorf(x))
		var j := int(floorf(y))
		if i < 0 or j < 0 or i > size.x - 2 or j > size.y - 2:
			return 0.0
		var a := (j * size.x + i) * 4 + c
		var b := a + size.x * 4
		return lerpf(lerpf(mask[a], mask[a + 4], x - i), lerpf(mask[b], mask[b + 4], x - i), y - j) / 255.0

	func _above(p: Vector2) -> float:
		var c := Vector2i((p - FloraField.CANOPY.position) / FloraField.CANOPY_TEXEL)
		if c.x < 0 or c.y < 0 or c.x >= canopy_wide or c.y * canopy_wide + c.x >= canopy.size():
			return 0.0
		return canopy[c.y * canopy_wide + c.x] / 255.0

	## Offset of a point of the noise picture; the four channels follow.
	static func _n(x: float, y: float) -> int:
		return (int(fposmod(y, 1.0) * 512.0) % 512 * 512 + int(fposmod(x, 1.0) * 512.0) % 512) * 4

	func run() -> void:
		var a := Time.get_ticks_usec()
		work()
		took = Time.get_ticks_usec() - a

	## First a coarse look at what grows where, then every clump only has to look that up.
	func work() -> void:
		var o := Vector2(key) * SIDE
		var mid := o + Vector2.ONE * SIDE * 0.5
		var near := SIDE * 0.75 + CELL
		var hw := Geo.road_distance(mid) < near + 10.0 + GrassRules.VERGE
		var rw := Geo.rail_distance(mid) < near + 10.0 + GrassRules.VERGE
		var coast := Geo.shore(mid) < near + 32.0
		var profiles: Array = GrassRules.PROFILES.values()
		var names: Array = GrassRules.PROFILES.keys()
		_chance.resize(CELLS * CELLS)
		_what.resize(CELLS * CELLS)
		_tones.resize(CELLS * CELLS)
		var any := false
		var edges := false   # something in this square stops the grass: look exactly
		for y in range(floori(o.y / 16.0), floori((o.y + SIDE) / 16.0) + 1):
			for x in range(floori(o.x / 16.0), floori((o.x + SIDE) / 16.0) + 1):
				edges = edges or roads.has(Vector2i(x, y))
		for y in CELLS:
			for x in CELLS:
				var c := _cell(o + Vector2(x, y) * CELL, y * CELLS + x, hw, rw, coast, names)
				any = any or _chance[y * CELLS + x] > 0.0
				edges = edges or c
		if not any:
			return
		var r := RandomNumberGenerator.new()
		r.seed = hash(key)
		var flat := Geo.is_level(mid, near + 11.0)
		var n := int(SIDE * SIDE * float(q.density))
		var start := Vector2(r.randf(), r.randf())
		for i in n:
			var own := r.randf()
			var which := r.randf()
			# a row of numbers that covers the square evenly wherever it is cut off: no holes, near or far
			var at := Vector2(fposmod(start.x + i * 0.7548776662, 1.0), fposmod(start.y + i * 0.5698402910, 1.0)) * SIDE + Vector2(own - 0.5, which - 0.5) * 0.35
			var loose := fposmod(own * 91.7, 1.0)
			var hit := fposmod(which * 77.3, 1.0)
			var c := clampi(int(at.y / CELL + loose), 0, CELLS - 1) * CELLS + clampi(int(at.x / CELL + hit), 0, CELLS - 1)
			var chance := _chance[c]
			if r.randf() >= chance:
				continue
			var p := at + o
			var apart := _edge(p, hw, rw) if edges else 9.0
			if apart < 0.0:
				continue
			var f: Dictionary = profiles[_what[c]]
			var rank := float(i) / n
			var g := Vector3.ZERO
			if not flat:
				g = land.ground_at(p)
				low = minf(low, g.x)
				high = maxf(high, g.x)
			var s := 0.8 + 0.5 * own
			var h: float = float(f.tall) * (0.62 + 0.6 * loose) * (0.72 + 0.45 * chance) * (0.42 + 0.58 * smoothstep(0.0, GrassRules.SHORT, apart))
			var turn := hit * TAU
			var cx := cos(turn) * s
			var sx := sin(turn) * s
			var t := _tones[c]
			var tone := t.lerp(GrassRules.STRAW, float(f.dry) * hit) * (0.88 + 0.24 * loose)
			var kind := _kind(f.kinds, fposmod(which * 13.1 + own * 5.3, 1.0))
			if kind == 4 and noise[_n(p.x * 0.011 + 0.4, p.y * 0.011) + 1] + loose * 50.0 < 140.0:
				kind = 0   # flowers stand together, with green in between
			var row := PackedFloat32Array([
				cx, -g.y * h * 0.5, sx, at.x,
				cx * g.y - sx * g.z, h, sx * g.y + cx * g.z, g.x - 0.03,
				-sx, -g.z * h * 0.5, cx, at.y,
				tone.r, tone.g * (0.96 + 0.1 * own), tone.b, kind + rank * 0.998])
			buf.append_array(row)
			if kind == 4:
				flowers.append_array(row)

	## Metres to the edge of everything built, the tracks and the land, as far as it matters; below 0 nothing grows.
	func _edge(p: Vector2, hw: bool, rw: bool) -> float:
		var out := 9.0
		if Geo.outside(p) < 0.0:
			var worn := _worn(p, 0)
			var keep := _worn(p, 2)
			if keep > 0.3 or worn > GrassRules.WEEDS or (worn > GrassRules.WORN and _worn(p, 3) < 0.9):
				return -1.0
			out = (0.3 - keep) * 4.0 if keep > 0.01 else 9.0
			var l: PackedVector2Array = roads.get(Vector2i(floori(p.x / 16.0), floori(p.y / 16.0)), PackedVector2Array())
			for i in range(0, l.size(), 2):   # the mask is too coarse for grass that grows right up to a road
				out = minf(out, Geometry2D.get_closest_point_to_segment(p, l[i], l[i + 1]).distance_to(p) - GrassRules.ROAD)
		if hw:
			out = minf(out, Geo.road_distance(p) - GrassRules.HIGHWAY)
		if rw:
			out = minf(out, Geo.rail_distance(p) - GrassRules.RAILWAY)
		return out

	## What grows around here, how thick and in what colour. Returns whether something built is near.
	func _cell(p: Vector2, i: int, hw: bool, rw: bool, coast: bool, names: Array) -> bool:
		var out := Geo.outside(p)
		_tones[i] = Color.BLACK
		if out > GrassRules.AROUND:
			return false
		var a := _n(p.x * 0.0037, p.y * 0.0037)       # both as in ground.gdshader, so that grass stands on the green
		var b := _n(p.x * 0.0231 + 0.37, p.y * 0.0231 + 0.37)
		var n1r := noise[a] / 255.0
		var n1b := noise[a + 2] / 255.0
		var n2r := noise[b] / 255.0
		var n2g := noise[b + 1] / 255.0
		var n2b := noise[b + 2] / 255.0
		var n2a := noise[b + 3] / 255.0
		var dry := smoothstep(0.38, 0.72, n1r * 0.5 + n2g * 0.5)
		var green := GrassRules.LUSH.lerp(GrassRules.WARM, clampf(noise[a + 1] / 255.0 * 1.6 - 0.35 + dry * 0.4, 0.0, 1.0))
		_tones[i] = green.lerp(GrassRules.STRAW, dry * dry * 0.3) * (0.78 + 0.44 * n2r) * (1.0 - 0.42 * _above(p))
		var reeds := false
		if coast:
			var s := Geo.shore(p)
			if s + (n2a - 0.5) * 5.0 + (n2g - 0.5) * 9.0 < GrassRules.SHORE:
				reeds = s > -6.5 and s < 3.0 and noise[_n(p.x * 0.0083 + 0.2, p.y * 0.0083 + 0.6) + 1] > 136
				if not reeds:
					return false
		var worn := 0.0 if out > 0.0 else _worn(p, 0)
		var verge := INF
		if hw:
			verge = Geo.road_distance(p) - GrassRules.HIGHWAY
		if rw:
			verge = minf(verge, Geo.rail_distance(p) - GrassRules.RAILWAY)
		var id := "meadow"
		if out <= 0.0 and _worn(p, 3) > 0.5:
			id = "works"
		elif verge < GrassRules.VERGE or worn > 0.02:
			id = "roadside"
		elif Geo.bog(p) > 0.25:
			id = "sedge"
		elif _above(p) > 0.12:
			id = "woods"
		elif noise[_n(p.x * 0.0021 + 0.71, p.y * 0.0021 + 0.13) + 3] > 148:
			id = "neglected"
		elif dry > 0.55:
			id = "dry"
		if reeds:
			id = "reeds"
		var weeds := id == "works" and worn > GrassRules.WORN
		if weeds:
			id = "weeds"
		var f: Dictionary = GrassRules.PROFILES[id]
		var c := _n(p.x * 0.0117 + 0.6, p.y * 0.0117 + 0.2)
		var e := _n(p.x * 0.043 + 0.15, p.y * 0.043 + 0.5)
		var patch := noise[c + 1] / 510.0 + noise[e + 2] / 510.0
		var chance: float = float(f.density) * (0.78 + 0.22 * smoothstep(f.patch.x, f.patch.y, patch))
		if out < 20.0:   # bare earth
			chance *= 1.0 - smoothstep(0.71, 0.86, n2b * 0.55 + n1b * 0.5) * 0.9
		chance *= 1.0 - GrassRules.SHADE * _above(p)
		if weeds:
			chance = float(f.density) * smoothstep(f.patch.x, f.patch.y, patch)
		elif worn > 0.0:
			chance *= 1.0 - smoothstep(0.3, 0.6, worn + ((n2b - 0.5) * 0.9 + (n2a - 0.5) * 0.5) * smoothstep(0.0, 0.2, worn))
		if out <= 0.0:
			chance *= 1.0 - _worn(p, 1) * (1.0 - smoothstep(0.36, 0.72, n2g)) * GrassRules.PROVING   # the same patches as in ground.gdshader
		_chance[i] = chance
		_what[i] = names.find(id)
		return worn > 0.0 or verge < CELL * 2.0 or (out <= 0.0 and _worn(p, 2) > 0.0)

	func _kind(often: Array, x: float) -> int:
		var all := 0
		for k in int(q.kinds):
			all += int(often[k])
		x *= all
		for k in int(q.kinds):
			x -= int(often[k])
			if x < 0.0:
				return k
		return 0


var land: Landscape
var roads := {}             ## pieces of roads in squares of 16 m, from RoadView
var mat: ShaderMaterial
var shown := 0              ## squares, for GrassDebug
var took := 0.0             ## milliseconds for a square on its thread, on average
var _q := {}
var _squares := {}
var _jobs: Array[Job] = []
var _want: Array[Vector2i] = []       ## in sight, nearest first
var _rest: Array[Vector2i] = []       ## everything else, one at a time
var _pause := 0
var _splitting: Array[Square] = []
var _near := {}                       ## keys in sight
var _free: Array[MultiMeshInstance3D] = []
var _mask := PackedByteArray()
var _mask_size := Vector2i.ONE
var _noise := PackedByteArray()
var _canopy := PackedByteArray()
var _eye := Vector3.INF
var _eye_rest := Vector3.INF      ## where it was when the squares ahead were listed


func _init(l: Landscape) -> void:
	land = l
	name = "Grass"
	mat = Models.shader("grass", ["noise"])


func _ready() -> void:
	var img := Models.noise().get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	_noise = img.get_data()
	_canopy = land.flora.canopy.get_data()
	for i in 150:   # so that none is made while playing
		_free.append(_node())


func _exit_tree() -> void:
	for s in _splitting:
		WorkerThreadPool.wait_for_task_completion(s.split.task)
	_splitting.clear()
	for j in _jobs:
		WorkerThreadPool.wait_for_task_completion(j.task)
	_jobs.clear()


func _node() -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


# ================================================================ settings ==
func apply_quality() -> void:
	var q: Dictionary = GrassRules.QUALITY[clampi(Settings.v.grass, 0, GrassRules.QUALITY.size() - 1)]
	if DisplayServer.get_name() == "headless":
		q = {}
	if q == _q:
		return
	_q = q
	land.ground_mat.set_shader_parameter("grown", 0.0 if q.is_empty() else 1.0)
	for s: Square in _squares.values():
		_hide(s)
	_squares.clear()
	for j in _jobs:
		j.old = true
	_want.clear()
	_all()
	_eye = Vector3.INF
	if not q.is_empty():
		mat.set_shader_parameter("reach", q.reach)
		mat.set_shader_parameter("fine", q.fine)
		mat.set_shader_parameter("near", q.near)
		mat.set_shader_parameter("wind", q.wind)
		mat.set_shader_parameter("wind_end", q.wind_end)


## The worn ground has changed: only squares in which it looks different now are worked out again.
func set_mask(img: Image) -> void:
	var was := _mask
	_mask = img.get_data()
	_mask_size = img.get_size()
	for j in _jobs:
		j.old = j.old or _differs(was, j.key)
	for s: Square in _squares.values():
		if not s.old and _differs(was, s.key):
			s.old = true
	_all()
	_eye = Vector3.INF


func _all() -> void:
	_rest.clear()
	if not _eye_rest.is_finite():
		return
	var all := Geo.LAND.grow(GrassRules.AROUND).intersection(Rect2(Geo.v2(_eye_rest), Vector2.ZERO).grow(AHEAD))
	if all.size.x <= 0.0 or all.size.y <= 0.0:
		return
	var lo := Vector2i((all.position / SIDE).floor())
	var hi := Vector2i((all.end / SIDE).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			_rest.append(Vector2i(x, y))


## The land is too big to keep the grass of all of it: what is far behind is let go, what lies ahead is worked out.
func _move_on() -> void:
	_eye_rest = _eye
	for key: Vector2i in _squares.keys():
		var s: Square = _squares[key]
		if s.node == null and s.parts.is_empty() and s.heads == null and (s.split == null or s.split.task < 0) \
				and ((Vector2(key) + Vector2.ONE * 0.5) * SIDE).distance_to(Geo.v2(_eye)) > AHEAD * 1.6:
			_squares.erase(key)
	_all()


func _missing(key: Vector2i) -> bool:
	var s: Square = _squares.get(key)
	if s and not s.old:
		return false
	for j in _jobs:
		if j.key == key and not j.old:
			return false
	return true


func _differs(was: PackedByteArray, key: Vector2i) -> bool:
	if was.size() != _mask.size():
		return true
	var o := (Vector2(key) * SIDE - Geo.LAND.position) / Landscape.TEXEL
	var x0 := clampi(int(o.x) - 2, 0, _mask_size.x)
	var x1 := clampi(int(o.x + SIDE / Landscape.TEXEL) + 2, 0, _mask_size.x)
	for y in range(clampi(int(o.y) - 2, 0, _mask_size.y), clampi(int(o.y + SIDE / Landscape.TEXEL) + 2, 0, _mask_size.y)):
		var a := (y * _mask_size.x + x0) * 4
		var b := (y * _mask_size.x + x1) * 4
		if was.slice(a, b) != _mask.slice(a, b):
			return true
	return false


# ================================================================= picture ==
## Share of the clumps that is drawn at a distance, the same curve as in the shader.
func _part(d: float) -> float:
	var r: Vector4 = _q.reach
	if d < r.x:
		return 1.0
	if d < r.y:
		return lerpf(1.0, GrassRules.HALF, (d - r.x) / (r.y - r.x))
	if d < r.z:
		return lerpf(GrassRules.HALF, GrassRules.SPARSE, (d - r.y) / (r.z - r.y))
	return GrassRules.SPARSE * maxf(0.0, 1.0 - (d - r.z) / (r.w - r.z))


## Called for every picture with the place of the camera. Does something only after it has moved.
func follow(eye: Vector3) -> void:
	if not _jobs.is_empty():
		_collect()
	for i in range(_splitting.size() - 1, -1, -1):
		var s := _splitting[i]
		if WorkerThreadPool.is_task_completed(s.split.task):
			WorkerThreadPool.wait_for_task_completion(s.split.task)
			s.split.task = -1
			_splitting.remove_at(i)
			if s.node:
				_show(s, _distance(s))
	if _q.is_empty() or _mask.is_empty():
		return
	# from high up only the share of the clumps changes, and that slowly
	var step := maxf(STEP, minf((eye.y - float(_q.near)) * 0.12, 12.0))
	if eye.distance_squared_to(_eye) > step * step:
		_eye = eye
		_look()
		if not _eye_rest.is_finite() or Geo.v2(eye).distance_to(Geo.v2(_eye_rest)) > 64.0:
			_move_on()
	while _jobs.size() < JOBS and not _want.is_empty():
		_start(_want.pop_front())
	while _jobs.is_empty() and not _rest.is_empty() and Time.get_ticks_msec() > _pause:
		var key: Vector2i = _rest.pop_back()
		if _missing(key):
			_start(key)
			_pause = Time.get_ticks_msec() + PAUSE


## Everything in sight is there.
func is_settled() -> bool:
	return _q.is_empty() or (not _jobs.any(func(j: Job) -> bool: return _near.has(j.key)) and _want.is_empty() and _eye.is_finite())


func _look() -> void:
	shown = 0
	_near.clear()
	_want.clear()
	var far: float = _q.reach.w
	if _eye.y < far:
		var at := Geo.v2(_eye)
		var r := sqrt(far * far - _eye.y * _eye.y)
		var lo := Vector2i(((at - Vector2.ONE * r).max(Geo.LAND.position - Vector2.ONE * GrassRules.AROUND) / SIDE).floor())
		var hi := Vector2i(((at + Vector2.ONE * r).min(Geo.LAND.end + Vector2.ONE * GrassRules.AROUND) / SIDE).floor())
		var missing := []
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var key := Vector2i(x, y)
				var box := Rect2(Vector2(key) * SIDE, Vector2.ONE * SIDE)
				var d := Vector3(at.x, _eye.y, at.y).distance_to(Geo.v3(at.clamp(box.position, box.end)))
				if d >= far:
					continue
				_near[key] = true
				var s: Square = _squares.get(key)
				if s:   # on a hill the camera is closer than above the level ground
					_show(s, _distance(s))
					shown += 1
				if _missing(key):
					missing.append([d, key])
		missing.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for m: Array in missing:
			_want.append(m[1])
	for s: Square in _squares.values():
		if (s.node or not s.parts.is_empty()) and not _near.has(s.key):
			_hide(s)


func _distance(s: Square) -> float:
	var o := Vector3(s.key.x * SIDE, s.box.position.y, s.key.y * SIDE)
	return _eye.distance_to(_eye.clamp(o, o + Vector3(SIDE, s.box.size.y, SIDE)))


func _show(s: Square, d: float) -> void:
	if s.buf.is_empty():
		return
	if d < float(_q.fine) + STEP * 3.0 and s.split == null:
		s.split = Split.new()
		s.split.from = s.buf
		s.split.task = WorkerThreadPool.add_task(s.split.run, true, "grass")
		_splitting.append(s)
	if s.split and s.split.task < 0 and d < float(_q.fine) + STEP * 2.0:
		_show_parts(s)
		_show_heads(s, d)
		return
	for n in s.parts:
		_give(n)
	s.parts.clear()
	if s.node == null:
		s.node = _take(s, s.buf)
	_dose(s.node.multimesh, d)
	_show_heads(s, d)


## The clumps stand in the order of their rank, the last ones of the count are the first to shrink away. In steps of a
## thirtieth, because every change goes to the graphics card.
func _dose(mm: MultiMesh, d: float) -> void:
	var level := GrassMesh.clump(0 if d < _q.fine else 1 if d < _q.near else 2)
	if mm.mesh != level:
		mm.mesh = level
	var all := mm.instance_count
	var n := mini(ceili(_part(d) * 1.22 * 30.0) * all / 30 + 3, all)
	if mm.visible_instance_count != n:
		mm.visible_instance_count = n


func _show_heads(s: Square, d: float) -> void:
	if not s.flowers.is_empty() and (s.heads == null) == (d < _q.near * 2.7):
		if s.heads == null:
			s.heads = _take(s, s.flowers)
			s.heads.multimesh.mesh = GrassMesh.heads()
		else:
			_give(s.heads)
			s.heads = null


func _show_parts(s: Square) -> void:
	if s.parts.is_empty():
		for i in 4:
			var node := _take(s, s.split.bufs[i])
			var box := s.box
			box.position.x += SIDE * 0.5 * (i / 2)
			box.position.z += SIDE * 0.5 * (i % 2)
			box.size.x -= SIDE * 0.5
			box.size.z -= SIDE * 0.5
			node.multimesh.custom_aabb = box
			s.parts.append(node)
	if s.node:
		_give(s.node)
		s.node = null
	for i in 4:
		var o := Vector3((s.key.x + 0.5 * (i / 2)) * SIDE, s.box.position.y, (s.key.y + 0.5 * (i % 2)) * SIDE)
		var d := _eye.distance_to(_eye.clamp(o, o + Vector3(SIDE * 0.5, s.box.size.y, SIDE * 0.5)))
		_dose(s.parts[i].multimesh, d)


func _hide(s: Square) -> void:
	for n in s.parts:
		_give(n)
	s.parts.clear()
	if s.node:
		_give(s.node)
		s.node = null
	if s.heads:
		_give(s.heads)
		s.heads = null


func _take(s: Square, buf: PackedFloat32Array) -> MultiMeshInstance3D:
	var n: MultiMeshInstance3D = _free.pop_back() if not _free.is_empty() else _node()
	n.multimesh = _mesh(buf, s.box)
	n.position = Vector3(s.key.x * SIDE, 0, s.key.y * SIDE)
	n.visible = true
	return n


func _give(n: MultiMeshInstance3D) -> void:
	n.visible = false
	n.multimesh = null
	_free.append(n)


# =================================================================== work ==
func _start(key: Vector2i) -> void:
	var j := Job.new()
	j.key = key
	j.land = land
	j.q = _q
	j.roads = roads
	j.mask = _mask
	j.size = _mask_size
	j.noise = _noise
	j.canopy = _canopy
	j.canopy_wide = land.flora.canopy.get_width()
	j.trees = Geo.noise()
	# high priority: the others share one thread on small computers, and a FloorMap can hold that for seconds
	j.task = WorkerThreadPool.add_task(j.run, true, "grass")
	_jobs.append(j)


func _collect() -> void:
	for i in range(_jobs.size() - 1, -1, -1):
		var j := _jobs[i]
		if not WorkerThreadPool.is_task_completed(j.task):
			continue
		WorkerThreadPool.wait_for_task_completion(j.task)
		_jobs.remove_at(i)
		took = lerpf(took, j.took / 1000.0, 0.1)
		if j.old:
			_eye = Vector3.INF   # the ground has changed meanwhile
			continue
		var s := Square.new()
		s.key = j.key
		s.box = AABB(Vector3(-1.5, j.low - 0.5, -1.5), Vector3(SIDE + 3.0, j.high - j.low + 2.0, SIDE + 3.0))
		s.buf = j.buf
		s.flowers = j.flowers
		if _squares.has(j.key):
			_hide(_squares[j.key])
		_squares[j.key] = s
		var at := Geo.v2(_eye)
		var r := Rect2(Vector2(s.key) * SIDE, Vector2.ONE * SIDE)
		var d := _eye.distance_to(Geo.v3(at.clamp(r.position, r.end)))
		if _eye.is_finite() and d < _q.reach.w:
			_show(s, d)
			shown += 1


static func _mesh(buf: PackedFloat32Array, box: AABB) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.custom_aabb = box   # or the engine reads all the places back to work it out
	mm.instance_count = buf.size() / ROW
	mm.buffer = buf
	return mm


## Numbers for GrassDebug: squares in the picture, clumps drawn, clumps in memory, nodes at work.
func count(cam: Camera3D) -> Dictionary:
	var out := {"squares": 0, "drawn": 0, "kept": 0, "nodes": 0, "ms": snappedf(took, 0.1)}
	var planes := cam.get_frustum() if cam else []
	for s: Square in _squares.values():
		out.kept += s.buf.size() / ROW
		var l: Array = s.parts if not s.parts.is_empty() else [s.node]
		if l[0] == null:
			continue
		out.nodes += l.size() + (1 if s.heads else 0)
		var c := Vector3((s.key.x + 0.5) * SIDE, 0, (s.key.y + 0.5) * SIDE)
		if planes.any(func(e: Plane) -> bool: return e.distance_to(c) > SIDE * 0.72):
			continue
		out.squares += 1
		for n: MultiMeshInstance3D in l:
			out.drawn += n.multimesh.visible_instance_count
	return out
