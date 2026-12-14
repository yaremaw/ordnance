class_name RoadView
extends Node3D
## Draws the highway and the player's roads: gravel shoulders, kerbs around every corner, asphalt with wheel tracks,
## worn lines, driveways and street lamps. Everything flat is one mesh, see shaders/road.gdshader.

enum { ASPHALT, PAINT, SHOULDER, CONCRETE, DASHES, SHORT, KERB }
const Y := 0.07
const TAR := Color("a5a4a2")
const HIGHWAY_TAR := Color("b0b0ae")
const GRAVEL := Color("9d968a")
const CEMENT := Color("8f8d86")
const WHITE := Color("c9c7bd")
const YELLOW := Color("b98a2c")
const KERB_W := 0.34
const LAMP_STEP := 27.0

static var mat: ShaderMaterial
static var _fresh: ShaderMaterial

var world: World
var _flat: MeshInstance3D
var _lamps: Node3D
var _cleared := {}         ## road -> its line when trees were last cut
var _ends := {}            ## [road, 0 start or 1 end] -> [arm, junction]
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _i := PackedInt32Array()


static func material() -> ShaderMaterial:
	if mat == null:
		mat = Models.shader("road", ["land_c", "land_n", "noise"])
		mat.render_priority = -20   # on the ground, under everything else that is see-through
	return mat


## The light over a new piece. main.gd shows it once at the start, so the first road does not wait for it.
static func fresh() -> ShaderMaterial:
	if _fresh == null:
		_fresh = ShaderMaterial.new()
		_fresh.shader = load("res://shaders/fresh.gdshader")
	return _fresh


# =================================================================== parts ==
## Band along a line between two offsets. fade: COLOR.a at the start and at the end, over 7 m.
func strip(l: PackedVector2Array, from: float, to: float, kind: int, half: float, col: Color, u0: float, u1: float, fade := Vector2.ONE) -> void:
	var n := l.size()
	if n < 2:
		return
	var side := Way.sides(l)
	var base := _v.size()
	var c := col.srgb_to_linear()
	var total := Geo.length(l)
	var s := 0.0
	for i in n:
		if i > 0:
			s += l[i].distance_to(l[i - 1])
		c.a = minf(lerpf(fade.x, 1.0, clampf(s / 7.0, 0.0, 1.0)), lerpf(fade.y, 1.0, clampf((total - s) / 7.0, 0.0, 1.0)))
		for e in 2:
			var p := l[i] + side[i] * (from if e == 0 else to)
			_v.append(Vector3(p.x, Y, p.y))
			_c.append(c)
			_uv.append(Vector2(u0 if e == 0 else u1, s))
			_uv2.append(Vector2(kind, half))
		if i > 0:
			var q := base + i * 2
			_i.append_array([q - 2, q + 1, q - 1, q - 2, q, q + 1] if to > from else [q - 2, q - 1, q + 1, q - 2, q + 1, q])


## Thin line of paint at an offset.
func paint(l: PackedVector2Array, off: float, width: float, kind := PAINT, col := WHITE) -> void:
	var h := width * 0.5 + 0.12
	strip(l, off - h, off + h, kind, width * 0.5, col, -h, h)


## Filled area around a middle point, for the corners of junctions.
func fan(mid: Vector2, rim: PackedVector2Array, kind: int, half: float, col: Color) -> void:
	var base := _v.size()
	var c := col.srgb_to_linear()
	c.a = 0.0
	for p in PackedVector2Array([mid]) + rim:
		_v.append(Vector3(p.x, Y, p.y))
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
	var normals := PackedVector3Array()
	normals.resize(_v.size())
	normals.fill(Vector3.UP)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_INDEX] = _i
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, material())
	_v = PackedVector3Array()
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
			v.append(Geo.v3(line[i] + side[i] * Geo.ROAD_W * e, 0.2))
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
	var hw := PackedVector2Array()
	var z := -1500.0
	while z <= 1500.0:
		hw.append(Vector2(Geo.road_x(z), z))
		z += 4.0 if absf(z) < 330.0 else (8.0 if absf(z) < 420.0 else 14.0)
	var half := Geo.HIGHWAY_W - 0.7
	# gravel
	for s: float in [-1.0, 1.0]:
		strip(hw, s * (half - 0.3), s * (half + 3.0), SHOULDER, 0.0, GRAVEL, 0.0, 1.0)
	var ends := {}
	for n in net.nodes:
		for a: Dictionary in n.arms:
			ends[[a.id, a.end]] = [a, n]
		for c: Dictionary in n.corners:
			_around(c.run, -0.3, 2.6, SHOULDER, GRAVEL)
	for id: int in roads:
		for s: float in [-1.0, 1.0]:
			strip(_side(roads[id].pts, ends, id, s), s * (Geo.ROAD_W - 0.3), s * (Geo.ROAD_W + 2.6), SHOULDER, 0.0, GRAVEL, 0.0, 1.0)
		if _cleared.get(id) != roads[id].pts:
			_cleared[id] = roads[id].pts
			w.land.clear_line(roads[id].pts, 5.8)
	_driveways()
	# asphalt: corners, side roads, main roads, highway
	for n in net.nodes:
		if n.arms.size() != 2 or n.main.is_empty():
			var rim := PackedVector2Array()
			for c: Dictionary in n.corners:
				rim.append_array(c.run)
			fan(n.pos, rim, ASPHALT, 99.0, TAR)
	var main := []
	for id: int in roads:
		var f := Vector2(_tracks(ends[[id, 0]]), _tracks(ends[[id, 1]]))
		if f == Vector2.ONE:
			main.append(id)
		else:
			strip(roads[id].pts, -Geo.ROAD_W, Geo.ROAD_W, ASPHALT, Geo.ROAD_W + 0.4, TAR, -Geo.ROAD_W, Geo.ROAD_W, f)
	for id: int in main:
		strip(roads[id].pts, -Geo.ROAD_W, Geo.ROAD_W, ASPHALT, Geo.ROAD_W + 0.4, TAR, -Geo.ROAD_W, Geo.ROAD_W)
	strip(hw, -half, half, ASPHALT, half, HIGHWAY_TAR, -half, half)
	# kerbs and lines
	for n in net.nodes:
		for c: Dictionary in n.corners:
			_around(c.run, 0.0, KERB_W, KERB, CEMENT)
	for id: int in roads:
		for s: float in [-1.0, 1.0]:
			strip(_side(roads[id].pts, ends, id, s), s * Geo.ROAD_W, s * (Geo.ROAD_W + KERB_W), KERB, KERB_W, CEMENT, 0.0, KERB_W)
		_lines(roads[id].pts, ends[[id, 0]], ends[[id, 1]])
	_highway_lines(hw, net)
	_bay_lines()
	_flat.mesh = _commit()
	_ends = ends


## 1 when the wheel tracks run on through the junction, 0 when the road ends there.
static func _tracks(x: Array) -> float:
	return 1.0 if _is_main(x[0], x[1]) else 0.0


static func _is_main(arm: Dictionary, n: Dictionary) -> bool:
	return n.main.any(func(i: int) -> bool: return is_same(n.arms[i], arm))


## Part of a road along which its edge is free, between the rounded corners. side: 1 = right of its direction.
static func _side(pts: PackedVector2Array, ends: Dictionary, id: int, side: float) -> PackedVector2Array:
	var a: Dictionary = ends[[id, 0]][0]
	var b: Dictionary = ends[[id, 1]][0]
	return Way.cut(pts, a.trim[1 if side > 0.0 else 0], Geo.length(pts) - float(b.trim[0 if side > 0.0 else 1]))


## Band along the edge of a corner, measured from the asphalt outwards.
func _around(run: PackedVector2Array, from: float, to: float, kind: int, col: Color) -> void:
	if Geo.length(run) < 0.3:
		return
	# a run goes round with the asphalt on its right hand or on its left, the same for every junction
	if kind == KERB:
		strip(run, -from, -to, kind, KERB_W, col, 0.0, to)
	else:
		strip(run, -from, -to, kind, 0.0, col, 0.0, 1.0)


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


func _highway_lines(hw: PackedVector2Array, net: RoadNet) -> void:
	paint(hw, 0.0, 0.14, DASHES)
	for side: float in [-1.0, 1.0]:
		var gaps := []
		for n in net.nodes:
			if not n.highway:
				continue
			var lo := INF
			var hi := -INF
			for a: Dictionary in n.arms:
				if a.id == 0:   # the highway runs to the south here: end is 1 to the south, its right hand is the west
					var west: int = 1 if a.end == 1 else 0
					var t: float = a.trim[west if side > 0.0 else 1 - west]
					if t > 0.0:
						lo = minf(lo, n.pos.y - t if a.end < 0 else INF)
						hi = maxf(hi, n.pos.y + t if a.end > 0 else -INF)
			if lo < hi and is_finite(lo) and is_finite(hi):
				gaps.append([lo, hi])
		gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var part := PackedVector2Array()
		var g := 0
		var off := side * 4.05
		for p in hw:
			while g < gaps.size() and p.y > gaps[g][1]:
				part = PackedVector2Array([Vector2(Geo.road_x(gaps[g][1]), gaps[g][1])])
				g += 1
			if g < gaps.size() and p.y >= gaps[g][0]:
				if part.size() > 0:
					part.append(Vector2(Geo.road_x(gaps[g][0]), gaps[g][0]))
					paint(part, off, 0.15)
					part = PackedVector2Array()
				continue
			part.append(p)
		paint(part, off, 0.15)
		for x: Array in gaps:   # broken across the mouth of the side road
			var mouth := PackedVector2Array()
			for i in 9:
				var zz := lerpf(x[0], x[1], i / 8.0)
				mouth.append(Vector2(Geo.road_x(zz), zz))
			paint(mouth, off, 0.15, SHORT)


# =============================================================== driveways ==
## Concrete from the doors and loading bays to the road, wider where it meets the asphalt.
func _driveways() -> void:
	var sim := world.sim
	var busy := {}
	for y: Dictionary in sim.transport.all_bays():
		busy[y.b] = true
		var w := Lanes.wall(sim.buildings[y.b], y.side, y.x)
		var edge: float = float(y.depth) - Geo.ROAD_W
		_apron(PackedVector2Array([w[0] - w[1] * 0.4, w[0] + w[1] * (edge + 0.5)]), 0.5, Transport.slot_of(y.type) * 0.5 + 0.3, 3.0)
		var pad := sim.transport.pad(y)
		if not _cleared.has(pad):
			_cleared[pad] = true
			world.land.clear_poly(Geometry2D.offset_polygon(pad, 2.0)[0])
	for b: Building in sim.buildings.values():
		if not b.road_link or busy.has(b.id):
			continue
		var d := driveway(sim, b)
		if not d.is_empty():
			_apron(PackedVector2Array([d[0], d[1]]), d[2], 3.5, 3.0)


## under: metres of the line that lie below the asphalt.
func _apron(line: PackedVector2Array, under: float, wide: float, flare: float) -> void:
	var l := Geo.resample(line, 0.6)
	var total := Geo.length(l)
	var dir := (line[1] - line[0]).normalized()
	var side := Vector2(-dir.y, dir.x)
	var base := _v.size()
	var c := CEMENT.srgb_to_linear()
	for i in l.size():
		var left := maxf(0.0, total - i * total / (l.size() - 1) - under)   # metres to the asphalt
		var t := 1.0 - clampf(left / 3.0, 0.0, 1.0)
		var half := wide + flare * (1.0 - sqrt(maxf(0.0, 1.0 - t * t)))
		for e: float in [-1.0, 1.0]:
			var p := l[i] + side * half * e
			_v.append(Vector3(p.x, Y, p.y))
			_c.append(c)
			_uv.append(Vector2(half * e, i * total / (l.size() - 1)))
			_uv2.append(Vector2(CONCRETE, 99.0))
		if i > 0:
			var q := base + i * 2
			_i.append_array([q - 2, q + 1, q - 1, q - 2, q, q + 1])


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
			paint(PackedVector2Array([w[0] + t * q[0] + n * q[1], w[0] + t * q[2] + n * q[3]]), 0.0, 0.12, PAINT, WHITE if y.type == "lorry" else YELLOW)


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
				pts.append(RoadNet.highway_at(b.pos + Vector2(0, i * 4.0)))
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
## One row of street lamps per road, wherever there is room for a post.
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
	var z := -Geo.HZ
	while z < Geo.HZ:
		var p := Vector2(Geo.road_x(z) - 6.4, z)
		if absf(z - Landscape._crossing().y) > 9.0 and sim.road_gap(p) > 0.0 and not sim.roads.values().any(func(r: Dictionary) -> bool: return Geo.distance_to_line(p, r.pts) < Geo.ROAD_W + 1.5):
			xfs.append(Transform3D(Basis(Vector3.UP, PI * 1.5).scaled(Vector3.ONE * 1.25), Geo.v3(p)))
		z += 36.0
	if not xfs.is_empty():
		Models.multi("lamp_post", xfs, _lamps, false)


func _lamp_fits(p: Vector2, id: int, doors: Array, pads: Array) -> bool:
	var sim := world.sim
	if sim.building_at(p, 1.4) or Geo.road_distance(p) < Geo.HIGHWAY_W + 3.0:
		return false
	for o: int in sim.roads:
		if o != id and Geo.bounds(sim.roads[o].pts, 6.0).has_point(p) and Geo.distance_to_line(p, sim.roads[o].pts) < Geo.ROAD_W + 1.0:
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
