class_name Lanes
extends RefCounted
## The road network as lanes with right-hand traffic, and the manoeuvres between a lane and a loading bay.
## Makes complete trips (Leg) from bay to bay.

## Directions out of a building per side: right, back, left, front.
const OUT := [Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0), Vector2(0, 1)]
const FAR := 26.0            ## a road further away from the wall does not serve a bay
const BEYOND := 120.0        ## lorries leave and appear where the woods hide the road

var sim: WeakRef
var segs := {}               ## road id, or -1, -2, … for stretches of the highway -> {pts, nodes: [a, b], off, len}
var exit_seg := 0
var spots := []              ## junctions nobody may stand in: [middle, radius]
var _at := {}                ## node -> [[segment, end]]
var _lanes := {}             ## [segment, dir] -> line


func _init(s: RefCounted) -> void:
	sim = weakref(s)


func rebuild(net: RoadNet, roads: Dictionary) -> void:
	segs = {}
	_at = {}
	_lanes = {}
	spots = []
	exit_seg = 0
	var marks := []
	for k in net.nodes.size():
		var n: Dictionary = net.nodes[k]
		_at[k] = []
		if n.highway:
			marks.append([Geo.road_u(n.pos), k])
		if n.highway or n.arms.size() > 2:
			spots.append([n.pos, 10.5 if n.highway else 8.0])
	for k in net.nodes.size():
		for a: Dictionary in net.nodes[k].arms:
			if a.id:
				if not segs.has(a.id):
					segs[a.id] = {"pts": roads[a.id].pts, "nodes": [-1, -1], "kind": roads[a.id].get("kind", "asphalt"), "off": Leg.LANE, "len": Geo.length(roads[a.id].pts)}
				segs[a.id].nodes[a.end] = k
				_at[k].append([a.id, a.end])
	marks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in marks.size():
		var from: float = marks[i][0]
		var to: float = marks[i + 1][0] if i + 1 < marks.size() else RoadNet.AWAY + BEYOND
		var pts := PackedVector2Array()
		var n := maxi(2, ceili((to - from) / 4.0))
		for j in n + 1:
			pts.append(Geo.road_point(lerpf(from, to, float(j) / n)))
		var id := -1 - i
		segs[id] = {"pts": pts, "nodes": [marks[i][1], marks[i + 1][1] if i + 1 < marks.size() else -1], "kind": "", "off": Leg.HIGHWAY_LANE, "len": Geo.length(pts)}
		_at[marks[i][1]].append([id, 0])
		if i + 1 < marks.size():
			_at[marks[i + 1][1]].append([id, 1])
		else:
			exit_seg = id


## The lane of a road in the direction dir: 1 = as it was drawn, -1 = against.
func lane(id: int, dir: int) -> PackedVector2Array:
	var k := [id, dir]
	if not _lanes.has(k):
		var l: PackedVector2Array = Geo.resample(segs[id].pts, 1.0)
		_lanes[k] = Way.offset(l if dir > 0 else Way.flip(l), segs[id].off)
	return _lanes[k]


func at_node(n: int) -> Array:
	return _at.get(n, [])


# =================================================================== bays ==
## Point on the wall and direction out of it for a place along one side of a building.
static func wall(b: Building, side: int, x: float) -> Array:
	var n: Vector2 = OUT[side]
	var t := Vector2(-n.y, n.x)
	return [b.to_world(n * absf(n.dot(b.half)) + t * x), n.rotated(-b.yaw)]


static func width(b: Building, side: int) -> float:
	return (b.half.y if side % 2 == 0 else b.half.x) * 2.0


static func depth_needed(type: String) -> float:
	var s := Fleet.spec(type)
	match s.style:
		"nose":
			return s.clear + s.turn + Leg.LANE + 0.3
		"through":
			return s.dock + s.turn * 2.0 + Leg.LANE + 0.3
	return s.dock + s.front + Geo.ROAD_W + 0.6   # its nose stays clear of those that pass


## Finds the road in front of a bay: {seg, at, depth, pos}, empty when there is none that a vehicle could use.
func mouth(b: Building, side: int, x: float, type: String) -> Dictionary:
	var w := wall(b, side, x)
	var ray := PackedVector2Array([w[0], w[0] + w[1] * FAR])
	var best := FAR
	var out := {}
	for id: int in segs:
		var pts: PackedVector2Array = segs[id].pts
		if not Geo.bounds(pts, 1.0).intersects(Geo.bounds(ray)):
			continue
		for h: Array in Way.hits(ray, pts):
			if h[0] < best:
				best = h[0]
				out = {"seg": id, "at": h[1], "depth": h[0], "pos": h[2]}
	if out.is_empty() or out.seg < 0 or out.depth < depth_needed(type) or absf(Way.dir(segs[out.seg].pts, out.at).dot(w[1])) > 0.4:
		return {}
	return out


# =================================================================== ways ==
## Cheapest chains of lanes between two places: [[segment, dir], …], one for each direction the trip can begin and end with.
func ways(from: Dictionary, to: Dictionary, type: String) -> Array:
	var out := []
	var drag := {"": 2.5 if float(Fleet.spec(type).width) <= 2.4 else 1.0}   # what a metre counts: slow surfaces and those it would ruin are avoided
	for k: String in Defs.ROADS:
		drag[k] = 1.0 / Fleet.pace(type, k) * (3.0 if k == "asphalt" and Fleet.spec(type).has("tracks") else 1.0)
	for d0: int in [1, -1]:
		if from.has("dir") and from.dir != d0:
			continue
		for d1: int in [1, -1]:
			if to.has("dir") and to.dir != d1:
				continue
			if from.seg == to.seg and d0 == d1 and (to.at - from.at) * d0 > 0.0:
				out.append([absf(to.at - from.at) * drag[segs[from.seg].kind], [[from.seg, d0]]])
			var w := _search(from, d0, to, d1, drag)
			if not w.is_empty():
				out.append(w)
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


func _search(from: Dictionary, d0: int, to: Dictionary, d1: int, drag: Dictionary) -> Array:
	var goal := [to.seg, d1]
	var first := [from.seg, d0]
	var open := {first: ((segs[from.seg].len - from.at) if d0 > 0 else from.at) * drag[segs[from.seg].kind]}   # cost until the end of the segment
	var came := {}
	var done := {}
	while not open.is_empty():
		var cur: Array = []
		var best := INF
		for k: Array in open:
			if open[k] < best:
				best = open[k]
				cur = k
		open.erase(cur)
		done[cur] = true
		var node: int = segs[cur[0]].nodes[1 if cur[1] > 0 else 0]
		if node < 0:
			continue
		for n: Array in _at[node]:
			if n[0] == cur[0]:
				continue
			var next := [n[0], 1 if n[1] == 0 else -1]
			var turn := 6.0 if _at[node].size() > 2 else 0.0
			if next == goal:
				var chain := [next, cur]
				var c := cur
				while came.has(c):
					c = came[c]
					chain.append(c)
				chain.reverse()
				return [best + turn + (to.at if d1 > 0 else segs[to.seg].len - to.at) * drag[segs[to.seg].kind], chain]
			if done.has(next):
				continue
			var cost: float = best + turn + segs[n[0]].len * drag[segs[n[0]].kind]
			if cost < float(open.get(next, INF)):
				open[next] = cost
				came[next] = cur
	return []


# =================================================================== trips ==
## A trip of this type of vehicle. from and to are bays: {b, side, x, seg, at, …}, or {out: true} for the world outside.
## face: which way the vehicle stands along the wall when it starts. Returns [parts for Leg.make, face at the end], or an empty list.
func trip(type: String, from: Dictionary, to: Dictionary, face := 1) -> Array:
	var a := {"seg": exit_seg, "at": segs[exit_seg].len - 1.0, "dir": -1} if from.has("out") else from
	var b := {"seg": exit_seg, "at": segs[exit_seg].len - 1.0, "dir": 1} if to.has("out") else to
	if not segs.has(a.seg) or not segs.has(b.seg):
		return []
	for w: Array in ways(a, b, type):
		var r := _drive(type, from, to, face, w[1])
		if not r.is_empty():
			return r
	return []


func _drive(type: String, from: Dictionary, to: Dictionary, face: int, chain: Array) -> Array:
	var lines := []
	for c: Array in chain:
		lines.append(lane(c[0], c[1]))
	var go := [[], 1.0] if from.has("out") else _leave(type, from, face, lines[0])
	if go.is_empty():
		return []
	var come := [[], Geo.length(lines[-1]) - 1.0, 1] if to.has("out") else _enter(type, to, lines[-1])
	if come.is_empty():
		return []
	var parts: Array = go[0]
	var s: float = go[1]
	var tight: float = float(Fleet.spec(type).turn) + 0.6
	for i in lines.size() - 1:
		var j := _join(lines[i], lines[i + 1], s, tight)
		if j.is_empty():
			return []
		parts.append({"line": Way.cut(lines[i], s, j[0]), "lane": _lane_id(chain[i]), "top": _top(type, chain[i])})
		parts.append({"line": j[2], "top": _top(type, chain[i]), "lane": -1 if absf(j[3]) > 0.35 else _lane_id(chain[i])})
		s = j[1]
	if come[1] < s - 0.01:
		return []
	if come[1] > s + 0.05:
		parts.append({"line": Way.cut(lines[-1], s, come[1]), "lane": _lane_id(chain[-1]), "top": _top(type, chain[-1])})
	parts.append_array(come[0])
	return [parts, come[2]]


## How fast a vehicle goes on a piece of the way.
func _top(type: String, c: Array) -> float:
	var kind: String = segs[c[0]].kind
	return 99.0 if kind == "" else float(Fleet.spec(type).speed) * Fleet.pace(type, kind)


static func _lane_id(c: Array) -> int:
	if c[0] < 0:
		return 0 if c[1] > 0 else 1
	return c[0] * 2 + (0 if c[1] > 0 else 1)


## Curve from one lane into the next: [metres on a, metres on b, line, angle].
func _join(a: PackedVector2Array, b: PackedVector2Array, after: float, tight: float) -> Array:
	var la := Geo.length(a)
	var lb := Geo.length(b)
	var turn := Way.dir(a, la).angle_to(Way.dir(b, 0.0))
	if absf(turn) < 0.2:
		var t := minf(minf(3.0, (la - after) * 0.9), lb * 0.4)
		if t < 0.1:
			return [la, 0.0, PackedVector2Array([a[-1], b[0]]), turn] if la >= after else []
		var p := Way.at(a, la - t)
		var q := Way.at(b, t)
		return [la - t, t, Way.bend(p, (a[-1] + b[0]) * 0.5, q, 0.5), turn]
	var x := Vector2.INF
	var h := Way.hits(Leg.stretch(a, 14.0), Leg.stretch(b, 14.0))
	var sa := la
	var sb := 0.0
	if not h.is_empty():
		x = h[-1][2]
		sa = h[-1][0] - 14.0
		sb = h[-1][1] - 14.0
	else:
		x = (a[-1] + b[0]) * 0.5
	for r: float in [9.0, 7.5, 6.3, 5.4, 4.6, 3.9, 3.3, 2.8]:
		if r < tight - 0.5:
			break
		var t := r * tan(minf(absf(turn), 2.7) * 0.5)
		if sa - t < after - 0.01 or sb + t > lb * 0.75 or sa - t > la + 0.01 or sb + t < -0.01:
			continue
		var p := Way.at(a, sa - t)
		var q := Way.at(b, sb + t)
		var c := x
		var m: Variant = Geometry2D.line_intersects_line(p, Way.dir(a, sa - t), q, Way.dir(b, sb + t))
		if m != null and m.distance_to(x) < 4.0:
			c = m
		return [sa - t, sb + t, Way.bend(p, c, q, 0.5), turn]
	return []


# ------------------------------------------------------------- bays ------
## Where a line out of the wall meets a lane: [metres from the wall, metres on the lane, point].
static func _meet(e: Vector2, n: Vector2, l: PackedVector2Array) -> Array:
	var h := Way.hits(PackedVector2Array([e, e + n * (FAR + 4.0)]), l)
	return h[0] if not h.is_empty() else []


## Corner between the lane at sx and a line along n, for a radius r: [tangent length, curve from the lane to the line].
## ahead: the curve touches the lane behind the crossing (+1) or before it (-1), seen in the direction of travel.
static func _corner(l: PackedVector2Array, sx: float, x: Vector2, n: Vector2, r: float, ahead: int) -> Array:
	var d := Way.dir(l, sx) * ahead
	var turn := PI - absf(d.angle_to(-n))
	var t := r * tan(turn * 0.5)
	var s := sx + t * ahead
	if s < 0.0 or s > Geo.length(l):
		return []
	var p := Way.at(l, s)
	var c := x
	var m: Variant = Geometry2D.line_intersects_line(p, Way.dir(l, s), x, n)
	if m != null and m.distance_to(x) < 1.5:
		c = m
	var q := c - n * p.distance_to(c)
	return [t, Way.bend(p, c, q, 0.4), s]


static func _line(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, b])


static func _plus(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	var out := a.duplicate()
	for p in b:
		if out[-1].distance_to(p) > 0.02:
			out.append(p)
	return out


func _leave(type: String, bay: Dictionary, face: int, l: PackedVector2Array) -> Array:
	var s := Fleet.spec(type)
	var w := wall(sim.get_ref().buildings[bay.b], bay.side, bay.x)
	var e: Vector2 = w[0]
	var n: Vector2 = w[1]
	if s.style == "through":
		var t := Vector2(-n.y, n.x) * face
		var out := through(s)
		var axis: Vector2 = e + t * out.out
		var h := _meet(axis, n, l)
		if h.is_empty():
			return []
		for r: float in [4.5, 3.8, s.turn]:
			var c := _corner(l, h[1], h[2], n, r, 1)
			if c.is_empty() or h[0] - c[0] < float(s.dock) + s.turn - 0.05:
				continue
			var line := _line(e + n * s.dock + t * out.stop, axis - t * s.turn + n * s.dock)
			line = _plus(line, Way.bend(line[-1], axis + n * s.dock, axis + n * (s.dock + s.turn), 0.4))
			return [[{"line": _plus(line, Way.flip(c[1])), "top": 2.6}], c[2]]
		return []
	var h := _meet(e, n, l)
	if h.is_empty():
		return []
	if s.style == "nose":
		# backwards out of the bay, the tail swings away from where it wants to go
		for r: float in [s.turn + 0.8, s.turn]:
			var c := _corner(l, h[1], h[2], n, r, -1)
			if c.is_empty() or h[0] - c[0] < float(s.clear) or c[2] < float(s.rear) * 0.6 + 0.4:
				continue
			var back := _plus(_line(e + n * s.dock, c[1][-1]), Way.flip(c[1]))
			return [[{"line": _plus(back, _line(back[-1], Way.at(l, c[2] - 0.4))), "gear": -1}], c[2] - 0.4]
		return []
	for r: float in [s.turn + 2.0, s.turn + 0.8, s.turn]:
		var c := _corner(l, h[1], h[2], n, r, 1)
		if c.is_empty() or h[0] - c[0] < float(s.dock) + 0.3:
			continue
		return [[{"line": _plus(_line(e + n * s.dock, c[1][-1]), Way.flip(c[1])), "top": 3.0}], c[2]]
	return []


func _enter(type: String, bay: Dictionary, l: PackedVector2Array) -> Array:
	var s := Fleet.spec(type)
	var w := wall(sim.get_ref().buildings[bay.b], bay.side, bay.x)
	var e: Vector2 = w[0]
	var n: Vector2 = w[1]
	if s.style == "through":
		var t := Vector2(-n.y, n.x)
		var face := 1 if t.dot(Way.dir(l, Way.along(l, e + n * bay.depth))) > 0.0 else -1
		t *= face
		var out := through(s)
		var axis: Vector2 = e - t * out.into
		var h := _meet(axis, n, l)
		if h.is_empty():
			return []
		for r: float in [4.5, 3.8, s.turn]:
			var c := _corner(l, h[1], h[2], n, r, -1)
			if c.is_empty() or h[0] - c[0] < float(s.dock) + s.turn - 0.05:
				continue
			var line: PackedVector2Array = _plus(c[1], _line(c[1][-1], axis + n * (s.dock + s.turn)))
			line = _plus(line, Way.bend(line[-1], axis + n * s.dock, axis + n * s.dock + t * s.turn, 0.4))
			return [[{"line": _plus(line, _line(line[-1], e + n * s.dock + t * out.stop)), "top": 2.4}], c[2], face]
		return []
	var h := _meet(e, n, l)
	if h.is_empty():
		return []
	if s.style == "nose" or type == "armour":
		for r: float in [s.turn + 2.2, s.turn + 1.2, s.turn]:
			var c := _corner(l, h[1], h[2], n, r, -1)
			if c.is_empty() or h[0] - c[0] < float(s.dock) + 1.6:
				continue
			return [[{"line": _plus(c[1], _line(c[1][-1], e + n * s.dock)), "top": 2.2}], c[2], 1]
		return []
	# past the bay, then backwards into it
	for r: float in [s.turn + 1.0, s.turn]:
		var c := _corner(l, h[1], h[2], n, r, 1)
		if c.is_empty() or h[0] - c[0] < float(s.dock) + 0.3 or c[2] + float(s.front) * 0.7 > Geo.length(l):
			continue
		return [[{"line": _line(Way.at(l, c[2]), Way.at(l, c[2] + 0.4)), "top": 2.0},
			{"line": _plus(PackedVector2Array([Way.at(l, c[2] + 0.4)]), _plus(c[1], _line(c[1][-1], e + n * s.dock))), "gear": -1}], c[2], 1]
	return []


## Places along the wall for vehicles that drive past it, from the middle of the bay: way in, stop, way out.
static func through(s: Dictionary) -> Dictionary:
	var edge: float = s.slot * 0.5 - s.width * 0.5 - 0.2
	return {"into": edge, "out": edge, "stop": edge - s.turn - 0.1}
