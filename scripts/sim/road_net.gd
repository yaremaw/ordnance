class_name RoadNet
extends RefCounted
## The player's roads and the forest road (here "highway") as one network. It comes out of the west and ends at Geo.GATE; u counts the metres from there. Roads are joined where their ends share a point.
## Also works out the shape of every junction: which road goes straight on and how the corners are rounded.

const STEP := 4.0
const SAME := 1.0              ## ends this close are one junction
const CORNER := 7.5            ## metres a corner reaches along both roads
const AWAY := 250.0   ## here, along the forest road, lorries leave the map

## {pos, highway, main: [arm, arm] or [], arms: [{id, end, w, line, trim: [left, right]}], corners: [{a, b, run}]}
## The line of an arm starts at the junction. A run is the edge of the asphalt around one corner.
var nodes: Array[Dictionary] = []

var _star := AStar2D.new()
var _exit := 0


static func highway() -> PackedVector2Array:
	var out := PackedVector2Array()
	var u := 0.0
	while u <= AWAY:
		out.append(Geo.road_point(u))
		u += STEP
	return out


## The highway beside a point: a stretch of it and the closest place on its middle line.
static func highway_at(p: Vector2) -> Vector2:
	var l := PackedVector2Array()
	for i in range(-12, 13):
		l.append(Geo.road_point(maxf(Geo.road_u(p) + i * 2.0, 0.0)))
	return Geo.road_point(Geo.road_u(Geo.closest_on_line(p, l)))


## Metres along it from one point to another place on it.
static func highway_on(p: Vector2, by: float) -> Vector2:
	return Geo.road_point(maxf(Geo.road_u(p) + by, 0.0))


# =================================================================== graph ==
func rebuild(roads: Dictionary, buildings := []) -> void:
	_join(roads)
	for n in nodes:
		_shape(n, buildings.filter(func(b: Building) -> bool: return b.pos.distance_to(n.pos) < b.half.length() + 32.0))
	_star.clear()
	var id := nodes.size()
	for k in nodes.size():
		_star.add_point(k, nodes[k].pos)
	# the highway with every junction on it
	var marks := []
	for k in nodes.size():
		if nodes[k].highway:
			marks.append([Geo.road_u(nodes[k].pos), k])
	for p in highway():
		if not marks.any(func(m: Array) -> bool: return m[1] < nodes.size() and absf(m[0] - Geo.road_u(p)) < 1.5):
			_star.add_point(id, p)
			marks.append([Geo.road_u(p), id])
			id += 1
	marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in range(1, marks.size()):
		_star.connect_points(marks[i - 1][1], marks[i][1])
	_exit = marks[-1][1]
	var ends := {}
	for k in nodes.size():
		for a: Dictionary in nodes[k].arms:
			ends[[a.id, a.end]] = k
	for r: Dictionary in roads.values():
		var pts := Geo.resample(r.pts, STEP)
		var last: int = ends[[r.id, 0]]
		for i in range(1, pts.size() - 1):
			_star.add_point(id, pts[i])
			_star.connect_points(last, id)
			last = id
			id += 1
		var goal: int = ends[[r.id, 1]]
		if goal != last:
			_star.connect_points(last, goal)


func _join(roads: Dictionary) -> void:
	nodes = []
	for r: Dictionary in roads.values():
		for e in 2:
			var p: Vector2 = r.pts[0 if e == 0 else -1]
			var n := {}
			for o in nodes:
				if o.pos.distance_to(p) < SAME:
					n = o
					break
			if n.is_empty():
				n = {"pos": p, "highway": Geo.road_distance(p) < SAME, "main": [], "arms": [], "corners": []}
				nodes.append(n)
			n.arms.append({"id": r.id, "end": e, "w": Geo.ROAD_W, "line": r.pts if e == 0 else Way.flip(r.pts), "trim": [0.0, 0.0]})


# =============================================================== junctions ==
func _shape(n: Dictionary, near: Array) -> void:
	var arms: Array = n.arms
	var last: bool = n.highway and Geo.road_u(n.pos) < 3.0   # here the forest road ends and the next one takes over
	if n.highway:
		for s: float in ([1.0] if last else [-1.0, 1.0]):
			var l := PackedVector2Array()
			for i in 26:
				l.append(Geo.road_point(Geo.road_u(n.pos) + s * i * 2.0))
			arms.append({"id": 0, "end": int(s), "w": Geo.HIGHWAY_W - 0.7, "line": l, "trim": [0.0, 0.0]})
	for a: Dictionary in arms:
		a.angle = (Way.at(a.line, minf(9.0, Geo.length(a.line))) - n.pos).angle()
	arms.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.angle < y.angle)
	# the two arms that form the main road
	var most := 2.6 if arms.size() > 2 else PI - SimLand.KINK - 0.02   # two roads at an angle have a corner of their own
	for i in arms.size():
		for k in i:
			var t := absf(angle_difference(arms[i].angle, arms[k].angle))
			if n.highway and not last:
				t = 4.0 if arms[i].id == 0 and arms[k].id == 0 else 0.0
			if t > most:
				most = t
				n.main = [k, i]
	for i in arms.size():
		var k := (i + 1) % arms.size()
		var gap := fposmod(arms[k].angle - arms[i].angle, TAU)
		if arms.size() == 1:
			gap = TAU
		n.corners.append({"a": i, "b": k, "run": _corner(n, arms[i], arms[k], gap, near)})


## How far a corner may reach along an arm.
func _room(a: Dictionary) -> float:
	var l := Geo.length(a.line)
	if a.id == 0:
		return l * 0.7
	for n in nodes:
		if n.arms.size() > 1 and n.pos.distance_to(a.line[-1]) < SAME:
			return minf(l * 0.48, 30.0)
	return minf(l * 0.85, 30.0)


func _corner(n: Dictionary, a: Dictionary, b: Dictionary, gap: float, near: Array) -> PackedVector2Array:
	var da := Way.dir(a.line, 0.6)
	var db := Way.dir(b.line, 0.6)
	var from: Vector2 = a.line[0] + Vector2(-da.y, da.x) * a.w
	var to: Vector2 = b.line[0] - Vector2(-db.y, db.x) * b.w
	if gap > 5.9:   # a road that just ends
		var out := PackedVector2Array()
		for i in 17:
			var t := PI * i / 16.0
			var x := cos(t)
			var y := sin(t)
			out.append(a.line[0] + Vector2(-da.y, da.x) * signf(x) * pow(absf(x), 0.55) * a.w - da * pow(y, 0.55) * a.w * 0.62)
		return out
	if gap > 3.05 or (n.arms.size() == 2 and not n.main.is_empty()):
		if from.distance_to(to) < 0.6:
			return PackedVector2Array([from, to])
		var out := PackedVector2Array()
		var t0: float = (from - a.line[0]).angle()
		var turn := maxf(gap - PI, 0.0)
		for i in 13:
			out.append(n.pos + Vector2.from_angle(t0 + turn * i / 12.0) * lerpf(a.w, b.w, i / 12.0))
		out[0] = from
		out[-1] = to
		return out
	var ra := _room(a)
	var rb := _room(b)
	for k: float in [1.0, 0.8, 0.6, 0.42, 0.28, 0.16, 0.07]:
		var r := CORNER * k * clampf(tan(gap * 0.5), 0.4, 4.0)
		var ea := Way.offset(a.line, a.w + r)
		var eb := Way.offset(b.line, -b.w - r)
		var h := Way.hits(ea, eb)
		if h.is_empty():
			continue
		var c: Vector2 = h[0][2]
		var sa := Way.along(a.line, c)
		var sb := Way.along(b.line, c)
		if sa > ra or sb > rb or absf(Way.at(a.line, sa).distance_to(c) - a.w - r) > 0.35 or absf(Way.at(b.line, sb).distance_to(c) - b.w - r) > 0.35:
			continue
		var pa := Way.at(a.line, sa)
		var pb := Way.at(b.line, sb)
		pa += (c - pa).normalized() * a.w
		pb += (c - pb).normalized() * b.w
		var u := pa - c
		var v := pb - c
		var turn := u.angle_to(v)
		var m := maxi(4, ceili(absf(turn) * r / 0.8))
		var out := PackedVector2Array()
		var free := true
		for i in m + 1:
			var w := float(i) / m
			out.append(c + u.rotated(turn * w).normalized() * lerpf(u.length(), v.length(), w))
		for x: Building in near:
			for p in out:
				if free and x.distance(p) < 0.3:
					free = false
		if free or k < 0.1:
			a.trim[1] = sa
			b.trim[0] = sb
			return out
	return PackedVector2Array([from, to])


# ================================================================ services ==
## The road point a building is served from, -1 when no road is near.
func entry(b: Building) -> int:
	if _star.get_point_count() == 0:
		return -1
	var best := -1
	var best_d := Defs.ROAD_REACH
	var front := b.to_world(Vector2(0, b.half.y))
	for id in _star.get_point_ids():
		var p := _star.get_point_position(id)
		if absf(p.x - b.pos.x) + absf(p.y - b.pos.y) > 130.0:
			continue
		var d := b.distance(p)
		if d <= Defs.ROAD_REACH:
			d += p.distance_to(front) * 0.05
			if d < best_d + 8.0 and (best < 0 or d < best_d):
				best = id
				best_d = d
	return best


func position(id: int) -> Vector2:
	return _star.get_point_position(id)


## Centre line from a building to where the trucks leave the map. Empty without a connection.
func way_out(b: Building) -> PackedVector2Array:
	var e := entry(b)
	if e < 0:
		return PackedVector2Array()
	var p := _star.get_point_path(e, _exit)
	return Way.rounded(p, 8.0) if p.size() > 2 else p
