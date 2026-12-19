class_name RoadView
extends Node3D
## Draws the highway and the player's roads: worn surfaces that end raggedly in the meadow, without kerbs or banks,
## faded lines on the asphalt, driveways and street lamps. Everything flat is one mesh, see shaders/road.gdshader.

enum { ASPHALT, PAINT, EARTH, CONCRETE, DASHES, SHORT, NONE, GRAVELLED, SLABS, LID, SPILL }
const Y := 0.07              ## paved ground of the yards
const RISE := 0.02           ## roads lie this much higher: level with the meadow, not on a bank
const TOP := Y + RISE
const CROWN := 0.05          ## the middle of a road is this much higher than its edges, so that rain runs off
const RAMP := 1.2            ## metres beside a road in which a driveway comes down
const TAR := Color("bcb7ad")
const CEMENT := Color("8f8d86")
const WHITE := Color("aeaa9c")
const YELLOW := Color("b89c58")
## How each kind of road is drawn, see Defs.ROADS.
const SURFACE := {"gravel": [GRAVELLED, Color("b3a894")], "asphalt": [ASPHALT, TAR], "slabs": [SLABS, Color("b4b1a6")]}
const LAMP_STEP := 27.0
const JOIN := 1.5          ## metres over which the surface of one road goes over into the next
const CORNER := 3.0        ## radius where paved ground meets a road

static var mat: ShaderMaterial
static var _fresh: ShaderMaterial

var world: World
var _flat: MeshInstance3D
var _lamps: Node3D
var _cleared := {}         ## road -> its line when trees were last cut
var _drives := []          ## [line, metres of it below the asphalt, half width]
var _ends := {}            ## [road, 0 start or 1 end] -> [arm, junction]
var _yards := []           ## paved ground between roads and buildings, see _pave
var _known := {}           ## the same by what it was worked out from
var _gaps := []            ## [from, to] along the next strip where COLOR.a is 0
var _kerbs := {}           ## road -> the mouths of the paved grounds that meet it, see _pave
var _near := {}            ## squares of 16 m -> the pieces of roads in them, two points each
var _heights := PackedFloat32Array()   ## of the ground that vehicles drive on, a point every metre, worked out when asked for
var _reach := Vector2(7, 7)   ## metres over which a strip fades in at its start and out at its end
var _tail := -Vector2.ONE  ## metres over which COLOR.r grows from 0 at the start and falls to it at the end, below 0: it is a colour
var _order := {}           ## road -> its place from the bottom to the top
var _phase := 0.0          ## metres added to the length that the shader sees
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _i := PackedInt32Array()


static func material() -> ShaderMaterial:
	if mat == null:
		mat = Models.shader("road", ["road_c", "road_n", "noise"])
		mat.set_shader_parameter("road_d", load("res://assets/textures/road_d.jpg"))
		mat.render_priority = -20   # on the ground, under everything else that is see-through
	return mat


## The light over a new piece. main.gd shows it once at the start, so the first road does not wait for it.
static func fresh() -> ShaderMaterial:
	if _fresh == null:
		_fresh = ShaderMaterial.new()
		_fresh.shader = load("res://shaders/fresh.gdshader")
	return _fresh


# =================================================================== parts ==
## Band along a line between two offsets, from height y0 to y1. fade: COLOR.a at the start and at the end, over _reach.
## cap: how far out it may reach at each point. rise: added to the heights at each point, foot: the share of it for y1.
func strip(l: PackedVector2Array, from: float, to: float, kind: int, half: float, col: Color, u0: float, u1: float, fade := Vector2.ONE,
		y0 := TOP, y1 := TOP, cap := PackedFloat32Array(), rise := PackedFloat32Array(), foot := 1.0) -> void:
	var n := l.size()
	if n < 2:
		return
	var side := Way.sides(l)
	var base := _v.size()
	var c := col.srgb_to_linear()
	var total := Geo.length(l)
	var s := 0.0
	var k := 1.0 if to > from else -1.0
	var up := Vector2(y0 - y1, to - from).normalized() * k
	var kind2 := Vector2(kind, half)
	for i in n:
		if i > 0:
			s += l[i].distance_to(l[i - 1])
		c.a = minf(lerpf(fade.x, 1.0, clampf(s / _reach.x, 0.0, 1.0)), lerpf(fade.y, 1.0, clampf((total - s) / _reach.y, 0.0, 1.0)))
		for g: Array in _gaps:
			c.a = minf(c.a, clampf(maxf(float(g[0]) + 1.2 - s, s - float(g[1]) + 1.2) / 0.6, 0.0, 1.0))
		if _tail.x >= 0.0:
			c.r = minf(1.0 if _tail.x == 0.0 else s / _tail.x, 1.0 if _tail.y == 0.0 else (total - s) / _tail.y)
		var f := from
		var t := to
		if i > 0 and i < n - 1:   # never past the middle of a bend, the band would fold over
			var u := l[i] - l[i - 1]
			var w := l[i + 1] - l[i]
			var turn := u.angle_to(w)
			if absf(turn) > 0.02 and signf(turn) == signf(f + t):
				var r := (u.length() + w.length()) * 0.45 / absf(turn)
				f = clampf(f, -r, r)
				t = clampf(t, -r, r)
		if not cap.is_empty():
			f = signf(f) * minf(absf(f), cap[i])
			t = signf(t) * minf(absf(t), cap[i])
		var h := 0.0 if rise.is_empty() else rise[i]
		var a := l[i] + side[i] * f
		var b := l[i] + side[i] * t
		_v.append(Vector3(a.x, y0 + h, a.y))
		_v.append(Vector3(b.x, y1 + h * foot, b.y))
		var up3 := Vector3(side[i].x * up.x, up.y, side[i].y * up.x)
		_n.append(up3)
		_n.append(up3)
		_c.append(c)
		_c.append(c)
		_uv.append(Vector2(u0, s + _phase))
		_uv.append(Vector2(u1, s + _phase))
		_uv2.append(kind2)
		_uv2.append(kind2)
		if i > 0:
			var q := base + i * 2
			_i.append_array([q - 2, q + 1, q - 1, q - 2, q, q + 1] if to > from else [q - 2, q - 1, q + 1, q - 2, q + 1, q])


## The same line with few points where it is straight and more where it bends, so edges look round up close.
static func smooth(l: PackedVector2Array) -> PackedVector2Array:
	var n := l.size()
	if n < 3:
		return l
	var out := PackedVector2Array([l[0]])
	for i in range(1, n):
		var a := l[maxi(i - 2, 0)]
		var d := l[mini(i + 1, n - 1)]
		var turn := absf((l[i - 1] - a).angle_to(l[i] - l[i - 1])) if i > 1 else 0.0
		var next := absf((l[i] - l[i - 1]).angle_to(d - l[i])) if i < n - 1 else 0.0
		if maxf(turn, next) > 0.07 and maxf(turn, next) < 0.6 and l[i].distance_to(l[i - 1]) > 1.2:
			if i == 1:
				a = l[0] * 2.0 - l[1]
			if i == n - 1:
				d = l[i] * 2.0 - l[i - 1]
			out.append(l[i - 1].cubic_interpolate(l[i], a, d, 0.5))
		if next > 0.012 or turn > 0.012 or i == n - 1 or out[-1].distance_to(l[mini(i + 1, n - 1)]) > 5.0:
			out.append(l[i])
	return out


## Thin line of paint at an offset.
func paint(l: PackedVector2Array, off: float, width: float, kind := PAINT, col := WHITE, wide := Geo.ROAD_W) -> void:
	var h := width * 0.5 + 0.12
	var y := TOP + CROWN * (1.0 - clampf(absf(off) / wide, 0.0, 1.0))
	strip(l, off - h, off + h, kind, width * 0.5, col, -h, h, Vector2.ONE, y, y)


## Filled area around a middle point, for the corners of junctions.
func fan(mid: Vector2, rim: PackedVector2Array, kind: int, half: float, col: Color) -> void:
	var base := _v.size()
	var c := col.srgb_to_linear()
	c.a = 0.0
	for p in PackedVector2Array([mid]) + rim:
		_v.append(Vector3(p.x, TOP, p.y))
		_n.append(Vector3.UP)
		_c.append(c)
		_uv.append(Vector2(0, 0))
		_uv2.append(Vector2(kind, half))
	for i in rim.size():
		var a := base + 1 + i
		var b := base + 1 + (i + 1) % rim.size()
		if (rim[i] - mid).cross(rim[(i + 1) % rim.size()] - mid) > 0.0:
			_i.append_array([base, a, b])
		else:
			_i.append_array([base, b, a])


func _commit() -> ArrayMesh:
	var m := ArrayMesh.new()
	if _v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_INDEX] = _i
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, material())
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_uv = PackedVector2Array()
	_uv2 = PackedVector2Array()
	_i = PackedInt32Array()
	return m


## Light and dust running along a new piece of road.
func flash(line: PackedVector2Array) -> void:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var side := Way.sides(line)
	var total := Geo.length(line)
	var s := 0.0
	for i in line.size():
		if i > 0:
			s += line[i].distance_to(line[i - 1])
		for e: float in [-1.0, 1.0]:
			v.append(Geo.v3(line[i] + side[i] * Geo.ROAD_W * e, TOP + 0.15))
			uv.append(Vector2(e, s / total))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow: ShaderMaterial = fresh().duplicate()
	mi.material_override = glow
	add_child(mi)
	var time := clampf(0.45 + total / 260.0, 0.5, 1.1)
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void: glow.set_shader_parameter("t", t), 0.0, 1.0, time)
	tw.tween_callback(mi.queue_free)
	var puffs := clampi(roundi(total / 16.0), 1, 6)
	for i in puffs:
		var at := (i + 0.5) / puffs
		get_tree().create_timer(at * time * 0.62).timeout.connect(func() -> void:
			if is_inside_tree():
				Fx.dust(self, Geo.v3(Way.at(line, total * at)), Geo.ROAD_W + 1.5))


# ================================================================ together ==
func build(w: World) -> void:
	world = w
	if _flat == null:
		_flat = MeshInstance3D.new()
		_flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_flat)
	var net := w.sim.net
	var roads := w.sim.roads
	_heights.clear()
	_map(roads)
	w.land.grass.roads = _near
	_mouths()
	var hw := PackedVector2Array()
	var u := 0.0
	while u <= 5200.0:   # until the haze has it
		hw.append(Geo.road_point(u))
		u += 4.0 if u < 500.0 else 12.0
	var half := Geo.HIGHWAY_W - 0.7
	var ends := {}
	for n in net.nodes:
		for a: Dictionary in n.arms:
			ends[[a.id, a.end]] = [a, n]
	var lines := {}   # road -> its middle line and the two free edges
	for id: int in roads:
		lines[id] = [smooth(roads[id].pts), smooth(_side(roads[id].pts, ends, id, -1.0)), smooth(_side(roads[id].pts, ends, id, 1.0))]
		for e in 2:   # where the road goes on in another piece the two overlap a little, or a bend would show a gap
			if _is_main(ends[[id, e]][0], ends[[id, e]][1]) and ends[[id, e]][1].arms.size() > 1:
				lines[id][0] = _longer(lines[id][0], e, 0.3)
				for k in 2:
					if ends[[id, e]][0].trim[k if e == 0 else 1 - k] < 0.05:
						lines[id][k + 1] = _longer(lines[id][k + 1], e, 0.14)
		if _cleared.get(id) != roads[id].pts:
			_cleared[id] = roads[id].pts
			w.land.clear_line(roads[id].pts, 5.0)
	_driveways()
	# surfaces: corners, side roads, main roads, highway
	for n in net.nodes:
		if n.arms.size() != 2 or n.main.is_empty():
			if n.arms.size() == 1 and _ends_on_road(n):
				continue
			var rim := PackedVector2Array()
			for c: Dictionary in n.corners:
				rim.append_array(c.run)
				var arm: Dictionary = n.arms[c.b]
				if arm.id and n.arms.size() > 1 and not _is_main(arm, n):   # it ends square across the road that comes in, a little below it
					var m := _joint(arm)
					for x: Array in [[m + 0.1, 0.6 - Geo.ROAD_W], [m + JOIN, 0.6 - Geo.ROAD_W], [m + JOIN, Geo.ROAD_W - 0.6], [m + 0.1, Geo.ROAD_W - 0.6]]:
						var d := Way.dir(arm.line, x[0])
						rim.append(Way.at(arm.line, x[0]) + Vector2(-d.y, d.x) * x[1])
			var look: Array = SURFACE[_weakest(n)]
			fan(n.pos, rim, look[0], 99.0, look[1])
			for c: Dictionary in n.corners:
				if Geo.length(c.run) > 0.3:
					var l: PackedVector2Array = c.run.duplicate()   # a little further, to where the roads have edges of their own
					for x: Array in [[n.arms[c.a], 1.0], [n.arms[c.b], -1.0]]:
						if x[0].id and not _is_main(x[0], n):
							var s := _joint(x[0]) + 0.7
							var d := Way.dir(x[0].line, s)
							var p := Way.at(x[0].line, s) + Vector2(-d.y, d.x) * Geo.ROAD_W * float(x[1])
							if x[1] > 0.0:
								l.insert(0, p)
							else:
								l.append(p)
					_border(l, -1.0)
	_tail = Vector2.ZERO   # the forest road
	_phase = 0.0
	var climb := PackedFloat32Array()   # the valley ends somewhere, then it goes over the hills
	for side: float in [-1.0, 1.0]:
		_gaps = _highway_gaps(net, side).map(func(g: Array) -> Array: return [Way.along(hw, Geo.road_point(g[0])), Way.along(hw, Geo.road_point(g[1]))])
		var cuts := []
		for g: Array in _gaps:
			cuts.append_array([g[0] + 0.6, g[0] + 1.2, g[1] - 1.2, g[1] - 0.6])
		var line := _split(hw, cuts.filter(func(x: float) -> bool: return x > 0.05))
		climb.clear()
		for p in line:
			climb.append(w.land.over(p))
		strip(line, side * half, 0.0, SURFACE.gravel[0], half, SURFACE.gravel[1], side * half, 0.0, Vector2.ONE, TOP, TOP + CROWN, PackedFloat32Array(), climb)
	_tail = -Vector2.ONE
	_gaps = []
	_order = {}
	var main := []
	var low := []
	for id: int in roads:
		var f := Vector2(_tracks(ends[[id, 0]]), _tracks(ends[[id, 1]]))
		if f == Vector2.ONE:
			main.append(id)
		else:
			low.append(id)
	# the better one goes over the other where two kinds meet
	main.sort_custom(func(a: int, b: int) -> bool: return Defs.ROAD_ORDER.find(roads[a].kind) * 100000 + a < Defs.ROAD_ORDER.find(roads[b].kind) * 100000 + b)
	low.append_array(main)
	for i in low.size():
		_order[low[i]] = i
	for id: int in low:
		_surface(roads[id], lines[id][0], ends)
	_extras(lines, ends, net)
	for id: int in roads:
		if roads[id].kind == "asphalt":
			_lines(roads[id].pts, ends[[id, 0]], ends[[id, 1]])
			for side: float in [-1.0, 1.0]:   # thin lines along the edges, half worn away
				var l: PackedVector2Array = lines[id][1 if side < 0.0 else 2]
				_gaps = _open(id, side, l)
				if Geo.length(l) > 3.0:
					_reach = Vector2(1.5, 1.5)
					paint(_cut_at(l), side * (Geo.ROAD_W - 0.42), 0.1, PAINT, WHITE)
					_reach = Vector2(7, 7)
			_gaps = []
	_bay_lines()
	_flat.mesh = _commit()
	_ends = ends


# ================================================================== height ==
func _map(roads: Dictionary) -> void:
	_near = {}
	for r: Dictionary in roads.values():
		var pts: PackedVector2Array = r.pts
		for i in pts.size() - 1:
			var box := Rect2(pts[i], Vector2.ZERO).expand(pts[i + 1]).grow(Geo.ROAD_W + RAMP)
			for x in range(floori(box.position.x / 16.0), floori(box.end.x / 16.0) + 1):
				for y in range(floori(box.position.y / 16.0), floori(box.end.y / 16.0) + 1):
					var k := Vector2i(x, y)
					if not _near.has(k):
						_near[k] = PackedVector2Array()
					_near[k].append(pts[i])   # a dictionary hands out the array itself
					_near[k].append(pts[i + 1])


## How much higher than the yards the ground is that a vehicle drives on, without the memory.
func _lift(p: Vector2) -> float:
	var d := _beside(p)
	return RISE * (1.0 - smoothstep(0.2, RAMP, d)) + CROWN * clampf(-d / Geo.ROAD_W, 0.0, 1.0)


## Metres to the edge of the next road, below 0 on it. Right only as far as the ground rises.
func _beside(p: Vector2) -> float:
	var d := Geo.road_distance(p) - Geo.HIGHWAY_W + 0.7
	var l: PackedVector2Array = _near.get(Vector2i(floori(p.x / 16.0), floori(p.y / 16.0)), PackedVector2Array())
	for i in range(0, l.size(), 2):
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, l[i], l[i + 1]).distance_to(p) - Geo.ROAD_W)
	return d


## The same for every vehicle in every picture: points of a net, a metre apart.
func lift(p: Vector2) -> float:
	const WIDE := int(Geo.LAND.size.x) + 20
	const DEEP := int(Geo.LAND.size.y) + 20
	const FROM := Geo.LAND.position - Vector2(10, 10)
	var x := p.x - FROM.x
	var y := p.y - FROM.y
	if x < 0.0 or y < 0.0 or x >= WIDE - 1 or y >= DEEP - 1:
		return _lift(p)
	if _heights.is_empty():
		_heights.resize(WIDE * DEEP)
		_heights.fill(-1.0)
	var i := int(x)
	var j := int(y)
	var fx := x - i
	var fy := y - j
	var k := j * WIDE + i
	for q: int in [k, k + 1, k + WIDE, k + WIDE + 1]:
		if _heights[q] < 0.0:
			_heights[q] = _lift(FROM + Vector2(q % WIDE, q / WIDE))
	return lerpf(lerpf(_heights[k], _heights[k + 1], fx), lerpf(_heights[k + WIDE], _heights[k + WIDE + 1], fx), fy)


## What feet and tracks stand on in the field mode.
func faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	if _flat == null or _flat.mesh == null or _flat.mesh.get_surface_count() == 0:
		return out
	var a := _flat.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var k: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, ids.size(), 3):
		var what := int(k[ids[i]].x)
		if not what in [EARTH, PAINT, DASHES, SHORT, LID, SPILL] and Geo.outside(Geo.v2(v[ids[i]])) < 250.0:
			out.append_array([v[ids[i]], v[ids[i + 1]], v[ids[i + 2]]])
	return out


func _surface(r: Dictionary, line: PackedVector2Array, ends: Dictionary) -> void:
	var look: Array = SURFACE[r.kind]
	var half := Geo.ROAD_W + (0.12 if look[0] == ASPHALT else 0.0)
	var all := Geo.length(line)
	_phase = float(r.id * 7 % 97) * (12.4 if look[0] == SLABS else 2.1)   # every road begins at another place of the picture, slabs with a whole one
	var a: Dictionary = ends[[r.id, 0]][0]
	var b: Dictionary = ends[[r.id, 1]][0]
	var from := _start(a, ends[[r.id, 0]][1])
	var to := _start(b, ends[[r.id, 1]][1])
	if from < 0.0:
		line = _longer(line.duplicate(), 0, -from)
	if to < 0.0:
		line = _longer(line.duplicate(), 1, -to)
	line = Way.cut(line, maxf(from, 0.0), all + maxf(-from, 0.0) - maxf(to, 0.0))
	all = Geo.length(line)
	_tail = Vector2(JOIN if from != 0.0 else 0.0, JOIN if to != 0.0 else 0.0)
	for side: float in [-1.0, 1.0]:   # COLOR.a is below 1 as far as the corner of a junction lies beside it
		var s: float = a.trim[1 if side > 0.0 else 0] - minf(from, 0.0) if from <= 0.0 else 0.0
		var e: float = b.trim[0 if side > 0.0 else 1] - minf(to, 0.0) if to <= 0.0 else 0.0
		s = s if s > 0.1 - from else 0.0
		e = e if e > 0.1 - to else 0.0
		var l := line
		if s + e > all - 1.0:
			s = 0.0
			e = 0.0
		_reach = Vector2(maxf(s, 0.1), maxf(e, 0.1))
		var fade := Vector2(0.0 if s > 0.1 else 1.0, 0.0 if e > 0.1 else 1.0)
		_gaps = _open(r.id, side, l)
		var cuts := [s, all - e, _tail.x, all - _tail.y]
		for g: Array in _gaps:
			cuts.append_array([g[0] + 0.6, g[0] + 1.2, g[1] - 1.2, g[1] - 0.6])
		l = _split(l, cuts.filter(func(x: float) -> bool: return x > 0.05 and x < all - 0.05))
		strip(l, side * Geo.ROAD_W, 0.0, look[0], half, look[1], side * Geo.ROAD_W, 0.0, fade, TOP, TOP + CROWN)
	_tail = -Vector2.ONE
	_reach = Vector2(7, 7)
	_gaps = []
	_phase = 0.0


## Where the surface of a road begins: so far from the junction when it comes in from the side, before it (below 0) when it
## goes on over another road's end.
func _start(arm: Dictionary, n: Dictionary) -> float:
	if n.arms.size() == 1:
		return 0.0
	if not _is_main(arm, n):
		return maxf(_joint(arm), 0.01)
	for i: int in n.main:
		if not is_same(n.arms[i], arm) and n.arms[i].id != arm.id and _order.get(n.arms[i].id, 0) < _order[arm.id]:
			return -JOIN
	return 0.0


static func _joint(arm: Dictionary) -> float:
	return minf(maxf(arm.trim[0], arm.trim[1]), Geo.length(arm.line) * 0.45)


## What lies on the finished surface: gravel that wheels carried onto better roads, manhole covers, drains at the kerbs.
func _extras(lines: Dictionary, ends: Dictionary, net: RoadNet) -> void:
	for n in net.nodes:
		if n.main.is_empty() or n.arms.size() < 3:
			continue
		var a: Dictionary = n.arms[n.main[0]]
		var b: Dictionary = n.arms[n.main[1]]
		if _of(a) == "gravel" or _of(b) == "gravel":
			continue
		for i in n.arms.size():
			if i in n.main or _of(n.arms[i]) != "gravel":
				continue
			var far: float = maxf(n.arms[i].trim[0], n.arms[i].trim[1]) * 0.2 + Geo.ROAD_W + 5.0
			var l := Way.flip(Way.cut(a.line, 0.0, far))
			l.append_array(Way.cut(b.line, 0.0, far).slice(1))
			var d := Way.dir(l, far)
			var side := signf(Vector2(-d.y, d.x).dot(Way.at(n.arms[i].line, 6.0) - n.pos))
			strip(l, side * (a.w + 0.1), side * (a.w - 2.7), SPILL, Geo.length(l), Color.WHITE, 0.02, 0.98, Vector2.ONE, TOP, TOP + CROWN * 0.8)
	for id: int in lines:
		if world.sim.roads[id].kind == "gravel":   # wheels carry it onto the paved ground beside it
			for y: Dictionary in _kerbs.get(id, []):
				var long := Geo.length(y.line)
				var w: float = Geo.ROAD_W
				var near := Way.cut(y.line, 1.2, long - 1.2)   # not over the round corners
				var far := Way.cut(y.line, 2.4, long - 2.4)
				if far.size() < 2:
					continue
				strip(near, y.side * (w - 0.15), y.side * (w + 1.0), SPILL, long - 2.4, Color.WHITE, 0.02, 0.42, Vector2.ONE, TOP, TOP - 0.05)
				strip(far, y.side * (w + 1.0), y.side * (w + 2.6), SPILL, long - 4.8, Color.WHITE, 0.42, 0.98, Vector2.ONE, TOP - 0.05, Y + 0.06)
		if world.sim.roads[id].kind != "asphalt":
			continue
		var l: PackedVector2Array = lines[id][0]
		var total := Geo.length(l)
		var s := 14.0 + id * 5 % 11
		while s < total - 12.0:   # where the lane is, between the wheels
			_lid(l, s, 1.55 if int(s) % 2 == 0 else -1.5, 1.35, 0.0, 0.5)
			s += 47.0


## A small picture on the road: its middle along and across, its width, and the part of the picture.
func _lid(l: PackedVector2Array, s: float, off: float, wide: float, u0: float, u1: float) -> void:
	var y := TOP + CROWN * (1.0 - absf(off) / Geo.ROAD_W)
	strip(Way.cut(l, s - wide * 0.5, s + wide * 0.5), off - wide * 0.5, off + wide * 0.5, LID, wide, Color.WHITE, u0, u1, Vector2.ONE, y, y)


func _of(arm: Dictionary) -> String:
	return world.sim.roads[arm.id].kind if arm.id else "gravel"


func _paved(arm: Dictionary) -> bool:
	return arm.id != 0 and world.sim.roads[arm.id].kind == "asphalt"


## The corners of a junction belong to the side road, so they are of the weakest surface that meets there.
func _weakest(n: Dictionary) -> String:
	var at := 0 if n.highway else 2
	for a: Dictionary in n.arms:
		if a.id:
			at = mini(at, Defs.ROAD_ORDER.find(world.sim.roads[a.id].kind))
	return Defs.ROAD_ORDER[at]


## 1 when the wheel tracks run on through the junction, 0 when the road ends there.
static func _tracks(x: Array) -> float:
	return 1.0 if _is_main(x[0], x[1]) else 0.0


static func _is_main(arm: Dictionary, n: Dictionary) -> bool:
	return n.main.any(func(i: int) -> bool: return is_same(n.arms[i], arm))


## Part of a road along which its edge is free, between the rounded corners. side: 1 = right of its direction.
static func _longer(l: PackedVector2Array, end: int, by: float) -> PackedVector2Array:
	var n := l.size()
	if n > 1 and end == 0:
		l[0] += (l[0] - l[1]).normalized() * by
	elif n > 1:
		l[n - 1] += (l[n - 1] - l[n - 2]).normalized() * by
	return l


static func _side(pts: PackedVector2Array, ends: Dictionary, id: int, side: float) -> PackedVector2Array:
	var a: Dictionary = ends[[id, 0]][0]
	var b: Dictionary = ends[[id, 1]][0]
	return Way.cut(pts, a.trim[1 if side > 0.0 else 0], Geo.length(pts) - float(b.trim[0 if side > 0.0 else 1]))


func _lines(pts: PackedVector2Array, a: Array, b: Array) -> void:
	var cut := [0.0, 0.0]
	var k := 0
	for x: Array in [a, b]:
		var arm: Dictionary = x[0]
		var n: Dictionary = x[1]
		if n.arms.size() == 1:
			cut[k] = 2.0
		elif not _is_main(arm, n):
			var s: float = maxf(arm.trim[0], arm.trim[1]) + 0.7
			cut[k] = s + 1.2
			if Geo.length(pts) > s + 4.0:   # stop line across the lane that arrives
				var d := Way.dir(arm.line, s)
				var p := Way.at(arm.line, s)
				var side := Vector2(d.y, -d.x)
				var bar := PackedVector2Array([p + side * 0.25, p + side * (Geo.ROAD_W - 0.35)])
				strip(bar, -0.34, 0.34, PAINT, 0.22, WHITE, -0.34, 0.34)
		k += 1
	var l := Way.cut(pts, cut[0], Geo.length(pts) - cut[1])
	if Geo.length(l) > 4.0:
		# whole dashes: the pattern starts and ends in a gap
		paint(l, 0.0, 0.13, DASHES)


## Where roads and yards open the edge of the highway, as [from, to] in metres from the gate.
func _highway_gaps(net: RoadNet, side: float) -> Array:
	var gaps := []
	for n in net.nodes:
		if not n.highway:
			continue
		var lo := INF
		var hi := -INF
		for a: Dictionary in n.arms:
			if a.id == 0:   # end is 1 on the way out, its right hand is the side below 0 there
				var west: int = 1 if a.end == 1 else 0
				var t: float = a.trim[west if side > 0.0 else 1 - west]
				if t > 0.0:
					lo = minf(lo, Geo.road_u(n.pos) - t if a.end < 0 else INF)
					hi = maxf(hi, Geo.road_u(n.pos) + t if a.end > 0 else -INF)
		if lo < hi and is_finite(lo) and is_finite(hi):
			gaps.append([lo, hi])
	for y: Dictionary in _kerbs.get(0, []):
		if y.side == side:
			gaps.append([Geo.road_u(y.line[0]), Geo.road_u(y.line[-1])])
	gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in range(gaps.size() - 1, 0, -1):   # nothing between two that almost meet
		if gaps[i][0] < gaps[i - 1][1] + 1.0:
			gaps[i - 1][1] = maxf(gaps[i - 1][1], gaps[i][1])
			gaps.remove_at(i)
	return gaps


# =============================================================== driveways ==
## All driveways: [line from the wall to the road, metres of it below the asphalt, half width], and the kerbs they cross.
func _mouths() -> void:
	var sim := world.sim
	var busy := {}
	_drives = []
	for y: Dictionary in sim.transport.all_bays():
		busy[y.b] = true
		var w := Lanes.wall(sim.buildings[y.b], y.side, y.x)
		var edge: float = float(y.depth) - Geo.ROAD_W
		_drives.append([PackedVector2Array([w[0] - w[1] * 0.4, w[0] + w[1] * (edge + 0.5)]), 0.5, Transport.slot_of(y.type) * 0.5 + 0.3])
	for b: Building in sim.buildings.values():
		if not b.road_link:
			continue
		var own := door_drives(sim, b)
		if own.is_empty() and not busy.has(b.id):
			var d := driveway(sim, b)
			if not d.is_empty():
				own.append([PackedVector2Array([d[0], d[1]]), d[2], 3.5])
		_drives.append_array(own)
	var on := {}   # road -> what leads to it, as [metres along the road, drive]
	for d: Array in _drives:
		var p: Vector2 = d[0][1]
		var best := Geo.road_distance(p) - Geo.HIGHWAY_W + Geo.ROAD_W
		var id := 0
		for o: int in sim.roads:
			if Geo.bounds(sim.roads[o].pts, 12.0).has_point(p):
				var x := Geo.distance_to_line(p, sim.roads[o].pts)
				if x < best:
					best = x
					id = o
		if not on.has(id):
			on[id] = []
		on[id].append([Way.along(sim.roads[id].pts, p) if id else Geo.road_u(p), d])
	var groups := []   # [road, drives close to each other]
	for id: int in on:
		on[id].sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var far := -INF
		for e: Array in on[id]:
			if e[0] - e[1][2] > far + CORNER * 2.0 + 4.0:
				groups.append([id, []])
			groups[-1][1].append(e[1])
			far = maxf(far, e[0] + e[1][2])
	_yards = []
	_kerbs = {}
	var old := _known
	_known = {}
	for g: Array in groups:
		var id: int = g[0]
		var box := Rect2(g[1][0][0][0], Vector2.ZERO)
		for d: Array in g[1]:
			box = box.expand(d[0][0]).expand(d[0][1])
		box = box.grow(12.0)
		var around := [id, g[1]]   # nothing is worked out again as long as all this stays
		for o: int in sim.roads:
			if Geo.bounds(sim.roads[o].pts).intersects(box):
				around.append(sim.roads[o].pts)
		for b: Building in sim.buildings.values():
			if box.grow(b.half.length()).has_point(b.pos):
				around.append([b.pos, b.half, b.yaw])
		var key := hash(around)
		_known[key] = old[key] if old.has(key) else _pave(id, g[1])
		for y: Dictionary in _known[key]:
			_yards.append(y)
			if not _kerbs.has(id):
				_kerbs[id] = []
			_kerbs[id].append_array(y.mouths)


## The paved ground between one road and the buildings beside it: [{poly, rims, road, side, from, to and its triangles}].
## Corners at the road are round, and narrow gaps between two loading bays are paved as well.
func _pave(id: int, drives: Array) -> Array:
	const FINE := 40.0   # Godot rounds corners to a quarter of a unit, so this is done larger
	var sim := world.sim
	var w := Geo.ROAD_W if id else Geo.HIGHWAY_W - 0.7
	var pts := PackedVector2Array()
	if id:
		pts = sim.roads[id].pts
		var a := INF
		var b := -INF
		for d: Array in drives:
			var s := Way.along(pts, d[0][1])
			a = minf(a, s - d[2] - 14.0)
			b = maxf(b, s + d[2] + 14.0)
		pts = Way.cut(pts, maxf(a, 0.0), minf(b, Geo.length(pts)))
	else:
		var box := Rect2(drives[0][0][1], Vector2.ZERO)
		for d: Array in drives:
			box = box.expand(d[0][1])
		var u := maxf(Geo.road_u(box.end) - 40.0, 0.0)
		while u <= Geo.road_u(box.position) + 40.0:
			pts.append(Geo.road_point(u))
			u += 3.0
	var big := Transform2D.IDENTITY.scaled(Vector2.ONE * FINE)
	var road := _largest(Geometry2D.offset_polyline(big * pts, w * FINE, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT))
	var all := road
	for d: Array in drives:
		var l: PackedVector2Array = d[0]
		var dir := (l[1] - l[0]).normalized()
		var side := Vector2(-dir.y, dir.x) * float(d[2])
		var quad := PackedVector2Array()
		for e: float in [-1.0, 1.0]:   # both sides go on until they are in the road, which may pass at an angle
			var long := l[0].distance_to(l[1])
			var from := l[0] + side * e
			var hits := Way.hits(PackedVector2Array([from, from + dir * (long + 9.0)]), pts)
			quad.append(from)
			quad.append(from + dir * (float(hits[0][0]) if not hits.is_empty() else long + 0.6))
		var both := Geometry2D.merge_polygons(all, big * PackedVector2Array([quad[0], quad[1], quad[3], quad[2]]))
		all = _largest(both)
	all = _largest(Geometry2D.offset_polygon(all, CORNER * FINE, Geometry2D.JOIN_ROUND))
	all = _largest(Geometry2D.offset_polygon(all, -CORNER * FINE, Geometry2D.JOIN_ROUND))
	var out := []
	var small := big.affine_inverse()
	for p: PackedVector2Array in Geometry2D.clip_polygons(all, road):
		p = small * p
		if Geometry2D.is_polygon_clockwise(p) or absf(Geo.area(p)) < 4.0:
			continue
		var y := {"poly": p, "road": id, "mouths": []}   # mouths: where it meets the road, {side, line}
		var first := -1
		var spans := []
		for i in p.size():
			if Geo.distance_to_line(p[i], pts) < w + 0.08:
				first = i
				if Geo.distance_to_line(p[(i + 1) % p.size()], pts) < w + 0.08:
					var u := Way.along(pts, p[i])
					var v := Way.along(pts, p[(i + 1) % p.size()])
					spans.append([minf(u, v), maxf(u, v)])
		if first < 0:
			continue
		spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for i in range(spans.size() - 1, 0, -1):   # a notch between two is paved, see below
			if spans[i][0] < spans[i - 1][1] + 5.0:
				spans[i - 1][1] = maxf(spans[i - 1][1], spans[i][1])
				spans.remove_at(i)
		for q: Array in spans:
			for side: float in [-1.0, 1.0]:
				var real := func(s: float) -> bool:   # not where it is thinner than a hand along the road
					var d := Way.dir(pts, s)
					return Geometry2D.is_point_in_polygon(Way.at(pts, s) + Vector2(-d.y, d.x) * side * (w + 0.12), p)
				var from: float = q[0]
				var to: float = q[1]
				while from < to and not real.call(from):
					from += 0.2
				while to > from and not real.call(to):
					to -= 0.2
				if to - from > 0.5:   # the round corners begin a little before
					y.mouths.append({"side": side, "line": Way.cut(pts, maxf(from - 0.8, q[0]), minf(to + 0.8, q[1]))})
		# its rims: without the road and the walls
		var ring := p.slice(first)
		ring.append_array(p.slice(0, first + 1))
		var rims: Array = [ring]
		var off := [small * _largest(Geometry2D.offset_polyline(big * pts, (w + 0.05) * FINE, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT))]
		var box := Geo.bounds(p, 2.0)
		for o: int in sim.roads:
			if o != id and Geo.bounds(sim.roads[o].pts, Geo.ROAD_W).intersects(box):
				off.append(small * _largest(Geometry2D.offset_polyline(big * sim.roads[o].pts, Geo.ROAD_W * FINE, Geometry2D.JOIN_ROUND, Geometry2D.END_BUTT)))
		for b: Building in sim.buildings.values():
			if box.grow(b.half.length()).has_point(b.pos):
				off.append(b.poly())
		for q: PackedVector2Array in off:
			var left := []
			for r: PackedVector2Array in rims:
				left.append_array(Geometry2D.clip_polyline_with_polygon(r, q))
			rims = left
		y.rims = []
		var fills := []
		for r: PackedVector2Array in rims:
			if Geo.length(r) < 0.4:
				continue
			var l := Geo.resample(r, 0.6)
			if Geo.length(r) < 6.0 and Array(l).all(func(x: Vector2) -> bool: return _beside(x) < 1.2):   # a notch between two that meet
				fills.append(r)
				continue
			var d := Way.dir(l, Geo.length(l) * 0.5)
			var c := Way.at(l, Geo.length(l) * 0.5)
			var rise := PackedFloat32Array()
			for x in l:
				rise.append(_lift(x))
			y.rims.append({"line": l, "out": -1.0 if Geometry2D.is_point_in_polygon(c + Vector2(-d.y, d.x) * 0.1, p) else 1.0, "rise": rise})
		# its face: a net of points where the ground rises to the road
		var net := Geo.resample(p, 1.0)
		for i in range(floori(box.position.x), ceili(box.end.x)):
			for j in range(floori(box.position.y), ceili(box.end.y)):
				var q := Vector2(i, j)
				var d := _beside(q)
				if d > 0.4 and d < RAMP + 0.8 and Geometry2D.is_point_in_polygon(q, p) and Geo.distance_to_line(q, p) > 0.35:
					net.append(q)
		var high := PackedVector3Array()
		for q in net:
			high.append(Geo.v3(q, Y + _lift(q)))
		var ids := Geometry2D.triangulate_delaunay(net)
		var kept := PackedInt32Array()
		for i in range(0, ids.size(), 3):
			var u := net[ids[i]]
			var v := net[ids[i + 1]]
			var x := net[ids[i + 2]]
			var m3 := (u + v + x) / 3.0
			if Geometry2D.is_point_in_polygon(m3, p) or fills.any(func(f: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(m3, f)):
				kept.append_array([ids[i], ids[i + 1], ids[i + 2]] if (v - u).cross(x - u) > 0.0 else [ids[i], ids[i + 2], ids[i + 1]])
		y.points = high
		y.faces = kept
		out.append(y)
	return out


static func _largest(polys: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var best := -1.0
	for p: PackedVector2Array in polys:
		var a := absf(Geo.area(p))
		if a > best and not Geometry2D.is_polygon_clockwise(p):
			best = a
			out = p
	return out


## Whether a road without a junction stops on top of another one: no round end there.
func _ends_on_road(n: Variant) -> bool:
	for o: int in world.sim.roads:
		if o != n.arms[0].id and Geo.bounds(world.sim.roads[o].pts, Geo.ROAD_W).has_point(n.pos) and Geo.distance_to_line(n.pos, world.sim.roads[o].pts) < Geo.ROAD_W:
			return true
	return false


## Earth and tufts over the straight cut edge of a paved place, so that it ends in the meadow the way a road does.
func _border(l: PackedVector2Array, out: float, rise := PackedFloat32Array()) -> void:
	strip(l, -0.45 * out, 0.0, EARTH, 99.0, Color.WHITE, -1.0, 0.0, Vector2.ONE, Y + 0.03, Y + 0.03, PackedFloat32Array(), rise)
	strip(l, 0.0, 0.5 * out, EARTH, 99.0, Color.WHITE, 0.0, 1.0, Vector2.ONE, Y + 0.03, 0.03, PackedFloat32Array(), rise, 0.0)


## A line with points where the gaps in it begin and end.
func _cut_at(l: PackedVector2Array) -> PackedVector2Array:
	var at := []
	for g: Array in _gaps:
		at.append_array([g[0] + 0.6, g[0] + 1.2, g[1] - 1.2, g[1] - 0.6])
	return l if at.is_empty() else _split(l, at)


## Asphalt from the doors and loading bays to the road.
func _driveways() -> void:
	var c := CEMENT.srgb_to_linear()
	for y: Dictionary in _yards:
		var base := _v.size()
		for p: Vector3 in y.points:
			_v.append(p)
			_n.append(Vector3.UP)
			_c.append(c)
			_uv.append(Vector2.ZERO)
			_uv2.append(Vector2(CONCRETE, 99.0))
		for i: int in y.faces:
			_i.append(base + i)
		var w: float = Geo.ROAD_W if y.road else Geo.HIGHWAY_W - 0.7
		for m: Dictionary in y.mouths:   # it goes on below the worn edge of the road
			var under := Way.cut(m.line, 0.5, Geo.length(m.line) - 0.5)
			if under.size() > 1:
				strip(under, float(m.side) * (w + 0.1), float(m.side) * (w - 1.4), GRAVELLED if y.road and world.sim.roads[y.road].kind == "gravel" else CONCRETE, 99.0, CEMENT, 0.0, 0.0)
			if y.road and world.sim.roads[y.road].kind == "gravel":   # wheels carry the stones in
				strip(m.line, float(m.side) * (w - 0.5), float(m.side) * (w + 2.6), SPILL, Geo.length(m.line), Color.WHITE, 0.02, 0.98)
		if not _cleared.has(y.poly):
			_cleared[y.poly] = true
			world.land.clear_poly(_largest(Geometry2D.offset_polygon(y.poly, 1.5)))
	for y: Dictionary in _yards:
		for r: Dictionary in y.rims:
			_border(r.line, float(r.out), r.rise)
	world.land.paved = _yards.map(func(y: Dictionary) -> PackedVector2Array: return y.poly)


## Where paved ground meets one side of a road, as [from, to] in metres along this line.
func _open(id: int, side: float, l: PackedVector2Array) -> Array:
	var out := []
	for y: Dictionary in _kerbs.get(id, []):
		if y.side == side:
			var a := Way.along(l, y.line[0])
			var b := Way.along(l, y.line[-1])
			if b - a > 0.3:
				out.append([a, b])
	out.sort_custom(func(x: Array, z: Array) -> bool: return x[0] < z[0])
	return out


## The same line with points at these distances.
static func _split(l: PackedVector2Array, at: Array) -> PackedVector2Array:
	var cuts := at.duplicate()
	cuts.sort()
	var out := PackedVector2Array([l[0]])
	var s := 0.0
	var k := 0
	for i in range(1, l.size()):
		var long := l[i].distance_to(l[i - 1])
		while k < cuts.size() and cuts[k] < s + long - 0.02:
			if cuts[k] > s + 0.02:
				out.append(l[i - 1].lerp(l[i], (cuts[k] - s) / long))
			k += 1
		out.append(l[i])
		s += long
	return out


## Painted lines of the loading bays.
func _bay_lines() -> void:
	var sim := world.sim
	for y: Dictionary in sim.transport.all_bays():
		var w := Lanes.wall(sim.buildings[y.b], y.side, y.x)
		var n: Vector2 = w[1]
		var t := Vector2(-n.y, n.x)
		var half := Transport.slot_of(y.type) * 0.5 - 0.12
		var out: float = float(y.depth) - Geo.ROAD_W - 0.5
		var lines := [[-half, 0.2, -half, out], [half, 0.2, half, out]]
		match String(y.type):
			"lorry", "armour":
				lines[0][3] = minf(out, 8.5)
				lines[1][3] = lines[0][3]
			"tugger":   # the train stops between these
				lines.append_array([[-half + 1.0, 2.0, half - 1.0, 2.0], [-half + 1.0, 3.5, half - 1.0, 3.5]])
			"truck":
				lines.append_array([[-1.55, 0.4, -1.55, out], [1.45, 0.4, 1.45, out], [-1.55, 0.4, 1.45, 0.4]])
			_:   # nobody walks here: a hatched field before the table
				var z: float = Fleet.spec(y.type).clear + 1.2
				for k in 4:
					var x := -half + (k + 0.5) * half * 0.5
					lines.append([x - 0.35, z - 0.35, x + 0.35, z + 0.35])
				lines.append_array([[-half, z - 0.5, half, z - 0.5], [-half, z + 0.5, half, z + 0.5]])
		for q: Array in lines:
			var l := PackedVector2Array([w[0] + t * q[0] + n * q[1], w[0] + t * q[2] + n * q[3]])
			var rise := PackedFloat32Array()
			if l[0].distance_to(l[1]) > 4.0:
				l = Geo.resample(l, 1.0)
			while l.size() > 2 and _beside(l[-1]) < 0.5:   # not onto the road
				l = l.slice(0, -1)
			for p in l:
				rise.append(_lift(p))
			var col := WHITE if y.type == "lorry" else YELLOW
			strip(l, -0.18, 0.18, PAINT, 0.06, col, -0.18, 0.18, Vector2.ONE, Y, Y, PackedFloat32Array(), rise)


## A concrete path from every door and a driveway from every gate at the front to the road in front of it:
## [[from the wall to the middle of the road], half width of that road, half width of the path]. Doors close to each
## other share one. Empty for a house that has no doors in its model.
static func door_drives(sim: SimLand, b: Building) -> Array:
	var list: Array = HallFloor.halls().get(b.def_id, []).filter(func(e: Dictionary) -> bool: return e.k == "door")
	list.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.p[0] < q.p[0])
	var groups := []   # [from, to] along the front
	for e: Dictionary in list:
		var half := float(e.w) * 0.5 + (0.9 if e.has("car") else 0.45)
		var a := float(e.p[0]) - half
		var c := float(e.p[0]) + half
		if not groups.is_empty() and a < groups[-1][1] + 2.5:
			groups[-1][1] = maxf(groups[-1][1], c)
		else:
			groups.append([a, c])
	var out := []
	var n := (b.to_world(Vector2(0, b.half.y)) - b.pos).normalized()
	for g: Array in groups:
		var x := clampf((g[0] + g[1]) * 0.5, -b.half.x + 0.5, b.half.x - 0.5)
		var gate := b.to_world(Vector2(x, b.half.y))
		var hit := _road_ahead(sim, b, gate, n)
		if not hit.is_empty() and gate.distance_to(hit[0]) > float(hit[1]) + 1.0:
			out.append([PackedVector2Array([gate - n * 0.6, hit[0]]), hit[1], (g[1] - g[0]) * 0.5])
	return out


## The middle of the first road straight ahead of a place and its half width: [point, half width], empty when none is near.
static func _road_ahead(sim: SimLand, b: Building, from: Vector2, dir: Vector2) -> Array:
	var ray := PackedVector2Array([from, from + dir * (Defs.ROAD_REACH + 8.0)])
	var best := INF
	var res := []
	for id: int in [0] + sim.roads.keys():
		var pts := PackedVector2Array()
		if id:
			pts = sim.roads[id].pts
			if not Geo.bounds(pts, 40.0).has_point(b.pos):
				continue
		else:
			if Geo.road_distance(b.pos) > 60.0:
				continue
			for i in range(-12, 13):
				pts.append(RoadNet.highway_on(b.pos, i * 4.0))
		for h: Array in Way.hits(ray, pts):
			if h[0] < best:
				best = h[0]
				res = [h[2], Geo.ROAD_W if id else Geo.HIGHWAY_W - 0.7]
	return res


## [start inside the wall, middle of the road, half width of that road], empty when the building stands at the road already.
static func driveway(sim: SimLand, b: Building) -> Array:
	var gate := b.to_world(Vector2(0, b.half.y))
	var out := (gate - b.pos).normalized()
	var ray := PackedVector2Array([gate, gate + out * (Defs.ROAD_REACH + 8.0)])
	var best := INF
	var res := []
	var near := PackedVector2Array()
	var near_w := 0.0
	var nd := INF
	for id: int in [0] + sim.roads.keys():
		var pts := PackedVector2Array()
		if id:
			pts = sim.roads[id].pts
			if not Geo.bounds(pts, 40.0).has_point(b.pos):
				continue
		else:
			if Geo.road_distance(b.pos) > 60.0:
				continue
			for i in range(-12, 13):
				pts.append(RoadNet.highway_on(b.pos, i * 4.0))
		var w := Geo.ROAD_W if id else Geo.HIGHWAY_W - 0.7
		for h: Array in Way.hits(ray, pts):
			if h[0] < best:
				best = h[0]
				res = [gate - out * 0.6, h[2], w]
		var q := Geo.closest_on_line(b.pos, pts)
		q = Geo.closest_on_line(b.edge(q), pts)
		if b.distance(q) < nd:
			nd = b.distance(q)
			near = PackedVector2Array([b.edge(q), q])
			near_w = w
	if res.is_empty() and nd <= Defs.ROAD_REACH + 2.0:
		res = [near[0] - (near[1] - near[0]).normalized() * 0.6, near[1], near_w]
	if not res.is_empty() and res[0].distance_to(res[1]) < float(res[2]) + 1.0:
		return []
	return res


# =================================================================== lamps ==
## One row of street lamps per paved road, wherever there is room for a post.
func place_lamps() -> void:
	if _lamps:
		_lamps.queue_free()
	_lamps = Node3D.new()
	add_child(_lamps)
	var sim := world.sim
	var doors := []
	for b: Building in sim.buildings.values():
		if b.road_link:
			var d := driveway(sim, b)
			if not d.is_empty():
				doors.append(PackedVector2Array([d[0], d[1]]))
	var pads := sim.transport.all_bays().map(func(y: Dictionary) -> PackedVector2Array: return sim.transport.pad(y))
	var xfs := []
	for id: int in sim.roads:
		if sim.roads[id].kind == "gravel":
			continue
		var pts: PackedVector2Array = sim.roads[id].pts
		var total := Geo.length(pts)
		var n := floori(total / LAMP_STEP)
		for i in n:
			var s := total * (i + 0.5) / n
			for side: float in [1.0, -1.0]:
				var d := Way.dir(pts, s)
				var out := Vector2(-d.y, d.x) * side
				var p := Way.at(pts, s) + out * (Geo.ROAD_W + 1.1)
				if _lamp_fits(p, id, doors, pads):
					xfs.append(Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)).scaled(Vector3.ONE * 1.1), Geo.v3(p)))
					break
	if not xfs.is_empty():
		for i in xfs.size():   # they stand on the bed of the road
			xfs[i].origin.y = 0.02
		Models.multi("lamp_post", xfs, _lamps, false)


func _lamp_fits(p: Vector2, id: int, doors: Array, pads: Array) -> bool:
	var sim := world.sim
	if sim.building_at(p, 1.4) or Geo.road_distance(p) < Geo.HIGHWAY_W + 3.0:
		return false
	for o: int in sim.roads:
		if o != id and Geo.bounds(sim.roads[o].pts, 6.0).has_point(p) and Geo.distance_to_line(p, sim.roads[o].pts) < Geo.ROAD_W + 1.0:
			return false
	for y: Dictionary in _yards:
		if Geo.bounds(y.poly, 1.5).has_point(p) and (Geometry2D.is_point_in_polygon(p, y.poly) or Geo.distance_to_line(p, y.poly) < 1.2):
			return false
	for l: PackedVector2Array in doors:
		if Geo.distance_to_line(p, l) < 6.5:
			return false
	for q: PackedVector2Array in pads:
		if Geo.bounds(q, 3.0).has_point(p) and (Geometry2D.is_point_in_polygon(p, q) or Geo.distance_to_line(p, q) < 2.5):
			return false
	for q: Dictionary in sim.pylons.values():
		if q.pos.distance_to(p) < 2.5:
			return false
	return true
