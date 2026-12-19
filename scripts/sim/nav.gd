class_name Nav
extends RefCounted
## Finds natural looking ways over the land for new roads and for rows of pylons.
## A fine raster is used only for the search; the result is pulled straight and its corners are rounded.

const CELL := 3.0
const X0 := Geo.LAND.position.x
const Z0 := Geo.LAND.position.y
const W := int(Geo.LAND.size.x / CELL)
const H := int(Geo.LAND.size.y / CELL)
enum { LINE, ROAD }

var _ref: WeakRef
var _star: Array[AStarGrid2D] = []
var dirty := true


func _init(s: RefCounted) -> void:
	_ref = weakref(s)


static func cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int((p.x - X0) / CELL), 0, W - 1), clampi(int((p.y - Z0) / CELL), 0, H - 1))


static func point(c: Vector2i) -> Vector2:
	return Vector2(X0 + (c.x + 0.5) * CELL, Z0 + (c.y + 0.5) * CELL)


func _refresh() -> void:
	if not dirty:
		return
	dirty = false
	var _sim: SimLand = _ref.get_ref()
	if _star.is_empty():
		for k in 2:
			var a := AStarGrid2D.new()
			a.region = Rect2i(0, 0, W, H)
			a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
			a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
			a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
			a.update()
			_star.append(a)
	for k in 2:
		var a := _star[k]
		var road := k == ROAD
		a.fill_solid_region(a.region, false)
		a.fill_weight_scale_region(a.region, 1.0)
		for c in _lake(18.0 if road else 10.0):
			a.set_point_solid(c, true)
		for x in W:
			var y := int((Geo.rail_z(X0 + (x + 0.5) * CELL) + (9.5 if road else 4.5) - Z0) / CELL) + 1
			a.fill_solid_region(Rect2i(x, 0, 1, maxi(y, 1)), true)
		if road:   # beside another road there is no room for a second one
			for r: Dictionary in _sim.roads.values():
				for p: Vector2 in Geo.resample(r.pts, 4.0):
					_disc(a, p, 10.0, 3.0)
			for r: Dictionary in _sim.roads.values():
				for p: Vector2 in Geo.resample(r.pts, 2.0):
					_disc(a, p, 3.0, 1.4)
			for p in RoadNet.highway():
				_disc(a, p, 12.0, 4.0)
			for y: Dictionary in _sim.transport.all_bays():
				_each(_sim.transport.pad(y), 0.0, func(c: Vector2i) -> void: a.set_point_solid(c, true))
		else:
			for r: Dictionary in _sim.roads.values():
				for p: Vector2 in r.pts:
					_disc(a, p, 4.0, 2.4)
			for p in RoadNet.highway():
				_disc(a, p, 6.0, 2.4)
		for z: PackedVector2Array in _sim.zones.values():
			for wide: PackedVector2Array in Geometry2D.offset_polygon(z, 5.0 if road else 0.5):
				_each(wide, 0.0, func(c: Vector2i) -> void: a.set_point_solid(c, true))
		for p: Dictionary in _sim.pylons.values():
			_disc(a, p.pos, 5.4 if road else 1.8, 0.0)
		for b: Building in _sim.buildings.values():
			_each(b.poly(5.2 if road else 2.0), 0.0, func(c: Vector2i) -> void: a.set_point_solid(c, true))


static var _wet := {}


## The cells of the waters, their shores and the hills. They never change, so they are looked for once.
static func _lake(margin: float) -> Array:
	if not _wet.has(margin):
		var out := []
		var box := Geo.lake_bounds(margin + 6.0).merge(Geo.small_bounds(margin + 6.0)).intersection(Geo.LAND.grow(margin + 60.0))
		var lo := cell(box.position)
		var hi := cell(box.end)
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				if Geo.shore(point(Vector2i(x, y))) < margin:
					out.append(Vector2i(x, y))
		for k: Array in Geo.HILLS:
			box = Rect2(k[0], Vector2.ZERO).expand(k[1]).grow(k[2] * 1.4 + 6.0)
			lo = cell(box.position)
			hi = cell(box.end)
			for y in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					if Geo.hill(point(Vector2i(x, y))) < minf(margin, 5.0):
						out.append(Vector2i(x, y))
		_wet[margin] = out
	return _wet[margin]


## Calls f for every cell whose middle lies in the polygon.
static func _each(poly: PackedVector2Array, grow: float, f: Callable) -> void:
	var r := Geo.bounds(poly, grow)
	var a := cell(r.position)
	var b := cell(r.end)
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var c := Vector2i(x, y)
			if Geometry2D.is_point_in_polygon(point(c), poly):
				f.call(c)


## weight 0 marks solid cells.
static func _disc(a: AStarGrid2D, p: Vector2, r: float, weight: float) -> void:
	var lo := cell(p - Vector2(r, r))
	var hi := cell(p + Vector2(r, r))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			if point(c).distance_to(p) <= r:
				if weight <= 0.0:
					a.set_point_solid(c, true)
				else:
					a.set_point_weight_scale(c, weight)


func is_free(p: Vector2, kind := LINE) -> bool:
	_refresh()
	return Geo.inside(p) and not _star[kind].is_point_solid(cell(p))


## Cost of the straight way, or INF when something is in between.
func _direct(a: AStarGrid2D, p: Vector2, q: Vector2) -> float:
	var l := p.distance_to(q)
	var n := maxi(1, ceili(l / 1.4))
	var cost := 0.0
	for i in n + 1:
		var c := cell(p.lerp(q, float(i) / n))
		if a.is_point_solid(c):
			return INF
		cost += a.get_point_weight_scale(c)
	return cost * l / (n + 1)


## Corner points of a way from p to q, both outside of buildings. Empty when there is none.
func route(p: Vector2, q: Vector2, kind: int) -> PackedVector2Array:
	_refresh()
	var a := _star[kind]
	var c0 := cell(p)
	var c1 := cell(q)
	if a.is_point_solid(c0) or a.is_point_solid(c1):
		return PackedVector2Array()
	var d := _direct(a, p, q)
	if d < p.distance_to(q) * a.get_point_weight_scale(c0) * 1.01:
		return PackedVector2Array([p, q])
	var ids := a.get_id_path(c0, c1)
	if ids.is_empty():
		return PackedVector2Array()
	var raw := PackedVector2Array([p])
	for i in range(1, ids.size() - 1):
		raw.append(point(ids[i]))
	raw.append(q)
	# pull the raster path straight wherever that is not more expensive
	var out := PackedVector2Array([p])
	var i := 0
	while i < raw.size() - 1:
		var best := i + 1
		var cost := _direct(a, raw[i], raw[i + 1])
		var step := 2
		for j in range(i + 2, raw.size()):
			cost += _direct(a, raw[j - 1], raw[j])
			if (j - i) % step == 0 or j == raw.size() - 1:
				if _direct(a, raw[i], raw[j]) <= cost * 1.005:
					best = j
				if j - i > 24:
					step = 4
		out.append(raw[best])
		i = best
	return out


## Replaces sharp corners by curves, as wide as the surroundings allow.
func rounded(pts: PackedVector2Array, kind: int, reach := 11.0) -> PackedVector2Array:
	_refresh()
	var a := _star[kind]
	if pts.size() < 3:
		return pts
	var out := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var p := pts[i]
		var u := pts[i - 1] - p
		var v := pts[i + 1] - p
		var most := minf(reach, minf(u.length() * (1.0 if i == 1 else 0.5), v.length() * (1.0 if i == pts.size() - 2 else 0.5)) * 0.96)
		var curve := PackedVector2Array([p])
		for k: float in [1.0, 0.7, 0.45, 0.25, 0.1]:
			var t := most * k
			var s := p + u.normalized() * t
			var e := p + v.normalized() * t
			var c := PackedVector2Array()
			var n := maxi(3, ceili(t * 0.9))
			var ok := true
			for j in n + 1:
				var w := float(j) / n
				var x := s.lerp(p, w).lerp(p.lerp(e, w), w)
				c.append(x)
				ok = ok and not (a.is_point_solid(cell(x)) and k > 0.1 and i > 1 and i < pts.size() - 2)
			if ok:
				curve = c
				break
		out.append_array(curve)
	out.append(pts[-1])
	return out
