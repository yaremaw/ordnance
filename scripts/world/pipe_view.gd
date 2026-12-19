class_name PipeView
extends Node3D
## The heating pipes: a warm and a cold one in tin jackets, low over the ground on concrete sleepers, in a high gate over
## every road and loading bay. Both ends go into a concrete chamber at the edge of the building.

const LOW := 0.95
const HIGH := 5.6
const APART := 0.48
const TIN := Color("a7aba8")
const CONC := Color("98948a")
const STONE := 3            ## layers of the surface textures
const STONE_D := Color("7d786d")


func build(world: World) -> void:
	for n in get_children():
		n.queue_free()
	var sim := world.sim
	if sim.pipes.is_empty():
		return
	var pads := []
	for y: Dictionary in sim.transport.all_bays():
		pads.append(sim.transport.pad(y))
	for p: Dictionary in sim.pipes.values():
		world.land.clear_line(p.pts, 2.2)
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh(sim, p.pts, pads)
		mi.visibility_range_end = 900.0
		add_child(mi)


## Must the pipe stay high here?
static func _busy(sim: Sim, p: Vector2, pads: Array) -> bool:
	if sim.road_gap(p) < 1.2:
		return true
	for q: PackedVector2Array in pads:
		if q[0].distance_to(p) < 60.0 and Geometry2D.is_point_in_polygon(p, q):
			return true
	return false


static func _mesh(sim: Sim, pts: PackedVector2Array, pads: Array) -> ArrayMesh:
	var b := Beams.new()
	var long := Geo.length(pts)
	# [metres along the way, high or low] wherever it changes
	var n := maxi(2, ceili(long))
	var high := []
	for i in n + 1:
		high.append(_busy(sim, Way.at(pts, long * i / n), pads))
	var last := -99
	for i in n + 1:   # short dips between two roads stay high, and there is room for the posts beside the road
		if high[i]:
			if i - last < 9:
				for k in range(maxi(last, 0), i):
					high[k] = true
			last = i
	var step := long / n
	var marks := []    # metres, height: the pipe runs straight from one to the next
	for i in n:
		if high[i] != high[i + 1]:
			var s := step * (i + 0.5) + (-1.6 if high[i + 1] else 1.6)
			marks.append([clampf(s, 0.8, long - 0.8), high[i + 1]])
	var up: bool = high[0]
	var path := PackedVector3Array()
	var dirs := PackedVector2Array()
	var add := func(s: float, h: float) -> void:
		var p := Way.at(pts, s)
		path.append(Vector3(p.x, h, p.y))
		dirs.append(_across(pts, s))
	var corners := [0.0]
	var run := 0.0
	for i in pts.size() - 1:
		run += pts[i].distance_to(pts[i + 1])
		corners.append(minf(run, long))
	add.call(0.0, HIGH if up else LOW)
	var state := up
	var stops := []
	for c: float in corners.slice(1, -1):
		stops.append([c, null])
	stops.append_array(marks)
	stops.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
	var spans := []    # [from, to, high]
	var from := 0.0
	for e: Array in stops:
		add.call(e[0], HIGH if state else LOW)
		if e[1] != null and e[1] != state:
			spans.append([from, e[0], state])
			from = e[0]
			state = e[1]
			add.call(e[0], HIGH if state else LOW)
	add.call(long, HIGH if state else LOW)
	spans.append([from, long, state])
	for k: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		for i in path.size():
			line.append(path[i] + Vector3(dirs[i].x, 0, dirs[i].y) * APART * k)
		line[0].y = line[0].y
		_pipe(b, _bent(line), 0.3 if k < 0.0 else 0.24)
	for e: Array in spans:
		_feet(b, sim, pts, e, pads)
	for s: float in [0.0, long]:
		var p := Way.at(pts, s)
		var d := Way.dir(pts, clampf(s, 0.05, long - 0.05))
		var f := Vector3(d.x, 0, d.y) * 0.9
		var c := Vector3(p.x, 0, p.y)
		var top: float = (HIGH if (up if s == 0.0 else state) else LOW) + 0.55
		b.beam(c - f, c + f, 2.0, 0.01, CONC, STONE)
		b.beam(c + Vector3(0, -0.2, 0), c + Vector3(0, top, 0), 1.8, 1.9, CONC, STONE, f.normalized(), true)
		b.beam(c + Vector3(0, top, 0), c + Vector3(0, top + 0.14, 0), 2.1, 2.2, STONE_D, STONE, f.normalized(), true)
	return b.commit()


## Sideways direction at a place of the way, in a bend halfway between both sides.
static func _across(pts: PackedVector2Array, s: float) -> Vector2:
	var long := Geo.length(pts)
	var a := Way.dir(pts, clampf(s - 0.1, 0.02, long - 0.02))
	var c := Way.dir(pts, clampf(s + 0.1, 0.02, long - 0.02))
	var m := (a + c).normalized() if (a + c).length() > 0.1 else a
	return Vector2(-m.y, m.x) / maxf(m.dot(a), 0.5)


## Every corner becomes a short bend.
static func _bent(l: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([l[0]])
	for i in range(1, l.size() - 1):
		var a := l[i - 1] - l[i]
		var c := l[i + 1] - l[i]
		if a.length() < 0.02 or c.length() < 0.02 or a.normalized().dot(c.normalized()) < -0.995:
			continue
		var r := minf(0.7, minf(a.length(), c.length()) * 0.45)
		var p := l[i] + a.normalized() * r
		var q := l[i] + c.normalized() * r
		for t: float in [0.0, 0.33, 0.67, 1.0]:
			out.append(p.lerp(l[i], t).lerp(l[i].lerp(q, t), t))
	out.append(l[-1])
	return out


static func _pipe(b: Beams, l: PackedVector3Array, r: float) -> void:
	for i in l.size() - 1:
		b.tube(l[i], l[i + 1], r, TIN, Beams.METAL)
		var long := l[i].distance_to(l[i + 1])
		if long > 3.0:    # straps of the jacket
			var d := (l[i + 1] - l[i]) / long
			for k in range(1, int(long / 2.5) + 1):
				var p := l[i] + d * 2.5 * k
				b.tube(p - d * 0.04, p + d * 0.04, r * 1.07, Beams.STEEL, Beams.METAL)


static func _feet(b: Beams, sim: Sim, pts: PackedVector2Array, e: Array, pads: Array) -> void:
	var long: float = e[1] - e[0]
	var n := maxi(1, ceili(long / (9.0 if e[2] else 4.5)))
	for i in n + 1:
		var s: float = lerpf(e[0] + 0.35, e[1] - 0.35, float(i) / n) if long > 1.0 else (e[0] + e[1]) * 0.5
		var p := Way.at(pts, s)
		if e[2] and _busy(sim, p, pads):
			continue
		var x := _across(pts, s).normalized()
		var side := Vector3(x.x, 0, x.y)
		var c := Vector3(p.x, Geo.surface(p), p.y)
		if e[2]:
			for k: float in [-1.0, 1.0]:
				b.beam(c + side * 0.95 * k + Vector3(0, -0.3, 0), c + side * 0.95 * k + Vector3(0, HIGH - 0.3, 0), 0.34, 0.34, CONC, STONE, side)
			b.beam(Vector3(c.x, HIGH - 0.42, c.z) - side * 1.3, Vector3(c.x, HIGH - 0.42, c.z) + side * 1.3, 0.36, 0.26, CONC, STONE, Vector3.UP, true)
		else:
			b.beam(c - side * 0.95 + Vector3(0, 0.2, 0), c + side * 0.95 + Vector3(0, 0.2, 0), 0.4, 0.9, CONC, STONE, Vector3.UP, true)
