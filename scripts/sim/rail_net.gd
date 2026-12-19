class_name RailNet
extends RefCounted
## The works railway that the player lays: tracks, the stops beside them and the trains that run between the stops.
## A track is a middle line. Where the end of one meets another track, the two are joined; a track that starts on the
## middle of another one splits it, there lies a turnout. Trains only take turnouts the way they are laid, never a sharp
## corner, and turn back only at stops: the engine then pushes its wagons.
## A stop (Defs "rail_stop") is a store: forklifts bring goods from buildings and take goods away as with a warehouse. A
## train loads at a stop what nobody there takes away and unloads what someone there takes away.

signal changed                    ## tracks or lines, for the views

const COST := 160.0               ## a metre of track with its sleepers and ballast
const LOCO := 52000.0             ## a shunting engine
const WAGON := 7000.0
const WAGONS := 4
const RADIUS := 50.0              ## tightest curve a train takes
const JOIN := 3.5                 ## so near the mouse finds a track
const SAME := 0.5                 ## ends closer than this are one point
const GAP := 1.95                 ## from the back edge of a stop to the middle of its track
const CLEAR := 1.8                ## from a track to any other building
const APART := 4.4                ## between the middles of two tracks side by side
const TURN := 0.82                ## cosine of the sharpest angle a train takes at a joint
const TOP := 0.42                 ## height of the rail heads above the ground
const VMAX := 9.0                 ## m/s
const ACC := 0.3
const DEC := 0.45
const LENGTH := {"loco": 16.96, "box": 14.72, "flat": 14.62}
const HOLDS := {"box": 16, "flat": 2}   ## pallets of crates, guns or vehicles

var sim
var tracks := {}                  ## id -> {id, pts: PackedVector2Array}
var lines := {}                   ## id -> see add_line
var version := 0                  ## grows with every change of the tracks
var _nodes := []                  ## [{pos, arms: [[track, end 0|1]]}], see _graph
var _ends := {}                   ## track -> [node, node]
var _dirty := true


func _init(s) -> void:
	sim = s


func to_dict() -> Dictionary:
	return {"tracks": tracks, "lines": lines}


func from_dict(d: Dictionary) -> void:
	tracks = d.get("tracks", {})
	lines = d.get("lines", {})
	_moved()


func _moved() -> void:
	version += 1
	_dirty = true
	changed.emit()


# ================================================================== tracks ==
## The track nearest to a point: {id, pos, s, dir, end: -1 on its middle, 0 or 1 at that end} or {}.
func spot(p: Vector2, reach := JOIN) -> Dictionary:
	var best := reach
	var out := {}
	for t: Dictionary in tracks.values():
		if not Geo.bounds(t.pts, reach).has_point(p):
			continue
		var q := Geo.closest_on_line(p, t.pts)
		var d := q.distance_to(p)
		if d < best:
			best = d
			var s := Way.along(t.pts, q)
			var l := Geo.length(t.pts)
			out = {"id": t.id, "pos": q, "s": s, "dir": Way.dir(t.pts, s), "end": -1}
			if s < JOIN:
				out.merge({"pos": t.pts[0], "s": 0.0, "end": 0}, true)
			elif s > l - JOIN:
				out.merge({"pos": t.pts[-1], "s": l, "end": 1}, true)
	return out


## Direction out of a track at one of its ends.
static func outward(pts: PackedVector2Array, end: int) -> Vector2:
	return -Way.dir(pts, 0.5) if end == 0 else Way.dir(pts, INF)


## Works out a piece of track without laying it: {error, line, cost, blocker}.
func plan(line: PackedVector2Array) -> Dictionary:
	var out := {"error": "", "line": line, "cost": 0.0, "blocker": null}
	var l := Geo.length(line)
	if line.size() < 2 or l < 8.0:
		out.error = "Too short"
		return out
	out.cost = l * COST
	var tight := Way.tightest(line)
	if tight < RADIUS:
		out.error = "Too tight for a train: a curve of %d m, it needs %d m" % [roundi(tight), roundi(RADIUS)]
		return out
	var a := spot(line[0], 0.6)
	var b := spot(line[-1], 0.6)
	for e: Array in [[a, line[0], Way.dir(line, 0.5)], [b, line[-1], -Way.dir(line, INF)]]:   # joints must be smooth
		var s: Dictionary = e[0]
		if s.is_empty():
			continue
		var d: Vector2 = e[2]
		var along: Vector2 = s.dir
		if s.end >= 0:
			along = outward(tracks[s.id].pts, s.end)
			if d.dot(along) < TURN:
				out.error = "Go on straight from the end of the track"
				return out
			if _arms_at(s.pos) >= 3:
				out.error = "Three tracks meet here already"
				return out
		elif absf(d.dot(along)) < TURN:
			out.error = "A turnout leaves the track at a shallow angle"
			return out
	var samples := Geo.resample(line, 2.0)
	for p in samples:
		if not Geo.inside(p, 2.0):
			out.error = "Outside your land"
			return out
		if Geo.is_rough(p, 1.0):
			out.error = "Must lie on land" if Geo.is_water(p) else "Not through a bog" if Geo.bog(p) > 0.3 else "The hill is too steep"
			return out
		if Geo.rail_distance(p) < Geo.RAIL_W + 3.0:
			out.error = "The main line belongs to the state railway"
			return out
		if Geo.road_distance(p) < Geo.HIGHWAY_W + 2.5:
			out.error = "The track cannot cross the forest road"
			return out
		if Geo.is_cut_off(p):
			out.error = "Behind the old railway no road gets there"
			return out
		if sim.zone_at(p) != 0:
			out.error = "Reserved for the proving ground"
			return out
		var o: Building = sim.building_at(p, CLEAR)
		if o:
			out.error = "The %s is in the way" % o.def.name
			out.blocker = o
			return out
	for q: Dictionary in sim.pylons.values():
		if Geo.distance_to_line(q.pos, line) < 2.2:
			out.error = "A pylon is in the way"
			return out
	for y: Dictionary in sim.transport.all_bays():
		var pad: PackedVector2Array = sim.transport.pad(y)
		if not Geo.bounds(line, 4.0).intersects(Geo.bounds(pad)):
			continue
		for p in samples:
			if Geometry2D.is_point_in_polygon(p, pad) or Geo.distance_to_line(p, pad + PackedVector2Array([pad[0]])) < 1.8:
				out.error = "A loading bay is in the way"
				return out
	var err := _crossings(line, samples, a, b)
	if err != "":
		out.error = err
		return out
	if not sim.can_pay(out.cost):
		out.error = "Not enough money"
	return out


## Other tracks may only be met at the ends of the new one, roads only at a steep angle.
func _crossings(line: PackedVector2Array, samples: PackedVector2Array, a: Dictionary, b: Dictionary) -> String:
	var box := Geo.bounds(line, APART + 2.0)
	for t: Dictionary in tracks.values():
		if not box.intersects(Geo.bounds(t.pts)):
			continue
		var joined: bool = (not a.is_empty() and a.id == t.id) or (not b.is_empty() and b.id == t.id)
		for h: Array in Way.hits(line, t.pts):
			var x: Vector2 = h[2]
			if not (x.distance_to(line[0]) < 1.0 and not a.is_empty() or x.distance_to(line[-1]) < 1.0 and not b.is_empty()):
				return "Tracks cannot cross each other"
		for p in samples:   # side by side they need room for the wagons
			var near_joint: bool = (not a.is_empty() and p.distance_to(line[0]) < 52.0) or (not b.is_empty() and p.distance_to(line[-1]) < 52.0)
			if near_joint and (joined or _shares_node(t, a, b)):
				continue
			if Geo.distance_to_line(p, t.pts) < APART:
				return "Too close to another track"
	for r: Dictionary in sim.roads.values():
		if not box.intersects(Geo.bounds(r.pts, Geo.ROAD_W + 2.0)):
			continue
		var hits := Way.hits(line, r.pts)
		for h: Array in hits:
			var x: Vector2 = h[2]
			var d := Way.dir(line, Way.along(line, x))
			var e := Way.dir(r.pts, Way.along(r.pts, x))
			if absf(d.dot(e)) > 0.6:
				return "The track crosses the road at too flat an angle"
		for p in samples:
			if Geo.distance_to_line(p, r.pts) < Geo.ROAD_W + 2.0 and not hits.any(func(h: Array) -> bool: return (h[2] as Vector2).distance_to(p) < 12.0):
				return "A road is in the way"
	return ""


func _shares_node(t: Dictionary, a: Dictionary, b: Dictionary) -> bool:
	for s: Dictionary in [a, b]:
		if s.is_empty():
			continue
		for e in [0, -1]:
			if (t.pts[e] as Vector2).distance_to(s.pos) < SAME:
				return true
	return false


func _arms_at(p: Vector2) -> int:
	var n := 0
	for t: Dictionary in tracks.values():
		n += int(t.pts[0].distance_to(p) < SAME) + int(t.pts[-1].distance_to(p) < SAME)
	return n


## Lays a piece. Returns the id of the new track, 0 when it cannot be laid.
func build(line: PackedVector2Array) -> int:
	var p := plan(line)
	if p.error != "":
		return 0
	sim.spend(p.cost, "Construction")
	var ends := [spot(line[0], 0.6), spot(line[-1], 0.6)]
	line = line.duplicate()
	for i in 2:
		var s: Dictionary = ends[i]
		if s.is_empty():
			continue
		line[0 if i == 0 else line.size() - 1] = s.pos
		if s.end < 0:
			_split(s.id, s.s)
	var id: int = sim._new_id()
	tracks[id] = {"id": id, "pts": line}
	_moved()
	return id


## Two tracks out of one at a point along it.
func _split(id: int, s: float) -> void:
	var t: Dictionary = tracks[id]
	var l := Geo.length(t.pts)
	var a := Way.cut(t.pts, 0.0, s)
	var b := Way.cut(t.pts, s, l)
	if a.size() < 2 or b.size() < 2:
		return
	t.pts = a
	var n: int = sim._new_id()
	tracks[n] = {"id": n, "pts": b}


## Takes up a track, half its price comes back.
func remove(id: int) -> void:
	if not tracks.has(id):
		return
	sim.earn(Geo.length(tracks[id].pts) * COST * 0.5, "Construction")
	tracks.erase(id)
	_moved()


func track_at(p: Vector2, reach := 3.0) -> int:
	var s := spot(p, reach)
	return 0 if s.is_empty() else int(s.id)


## Buildings must keep off the tracks; a stop stands with its back to one.
func blocks(b: Building) -> bool:
	var poly := b.poly(CLEAR - 0.05)
	var rim := poly + PackedVector2Array([poly[0]])
	for t: Dictionary in tracks.values():
		if not Geo.bounds(t.pts, 30.0).has_point(b.pos):
			continue
		for p in Geo.resample(t.pts, 2.0):
			if Geometry2D.is_point_in_polygon(p, poly):
				return true
		for h: Array in Way.hits(t.pts, rim):
			return true
	return false


# =================================================================== stops ==
## Where a stop of this kind goes near a point: [position, yaw] with its back to the closest track, or [].
func place_stop(def_id: String, p: Vector2) -> Array:
	var h: Vector2 = Defs.BUILDINGS[def_id].size * 0.5
	var s := spot(p, 40.0 + h.y)
	if s.is_empty():
		return []
	var t: Dictionary = tracks[s.id]
	var l := Geo.length(t.pts)
	var at := clampf(s.s, minf(h.x, l * 0.5), maxf(l - h.x, l * 0.5))
	var q := Way.at(t.pts, at)
	var d := Way.dir(t.pts, at)
	var n := Vector2(-d.y, d.x)
	if n.dot(p - q) < 0.0:
		n = -n
	var pos := q + n * (h.y + GAP)
	return [pos, atan2(n.x, n.y)]


## The point of the track behind a stop: {id, s, pos, dir} or {}.
func stop_spot(b: Building) -> Dictionary:
	var s := spot(b.to_world(Vector2(0, -b.half.y - GAP)), 0.8)
	return s


## Why a stop cannot stand here, or "".
func check_stop(b: Building) -> String:
	var s := stop_spot(b)
	if s.is_empty():
		return "Must stand with its back to a railway track"
	var t: Dictionary = tracks[s.id]
	for x in [-b.half.x, 0.0, b.half.x]:
		var back := b.to_world(Vector2(x, -b.half.y - GAP))
		if Geo.distance_to_line(back, t.pts) > 0.6 and _distance_to_any(back) > 0.6:
			return "The track bends too much here"
	return ""


func _distance_to_any(p: Vector2) -> float:
	var d := INF
	for t: Dictionary in tracks.values():
		d = minf(d, Geo.distance_to_line(p, t.pts))
	return d


static func is_stop(b: Building) -> bool:
	return b != null and b.def.get("rail_stop", false)


# =================================================================== graph ==
func _graph() -> void:
	if not _dirty:
		return
	_dirty = false
	_nodes = []
	_ends = {}
	for t: Dictionary in tracks.values():
		var pair := []
		for e in 2:
			var p: Vector2 = t.pts[0] if e == 0 else t.pts[-1]
			var found := -1
			for i in _nodes.size():
				if (_nodes[i].pos as Vector2).distance_to(p) < SAME:
					found = i
					break
			if found < 0:
				_nodes.append({"pos": p, "arms": []})
				found = _nodes.size() - 1
			_nodes[found].arms.append([t.id, e])
			pair.append(found)
		_ends[t.id] = pair


## Points where tracks meet or end: [{pos, arms: [[track, end]]}].
func nodes() -> Array:
	_graph()
	return _nodes


## The way along the tracks from one point to another, as one line, or empty.
func route(from: Dictionary, to: Dictionary, room := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for l: PackedVector2Array in legs(from, to, room):
		_append(out, l)
	return out


## The way along the tracks in legs, or []. A train leaves in either direction. Where it cannot take a turnout from
## the side it comes, it runs past it, stops and backs into the other branch: there one leg ends and the next begins.
## room: length of the train, so far past the turnout it has to go.
func legs(from: Dictionary, to: Dictionary, room := 0.0) -> Array:
	_graph()
	if from.is_empty() or to.is_empty() or not tracks.has(from.id) or not tracks.has(to.id):
		return []
	var back := room * 0.5 + 6.0   ## from the turnout to the middle of a train that turns back
	var best := {}     ## "track:dir" -> [cost at the end it leaves by, previous key, how: "" or "back"]
	var open := []     ## [cost, track, dir]
	var goal := []     ## [cost, key, dir on the last track]
	var l0 := Geo.length(tracks[from.id].pts)
	if from.id == to.id:
		goal = [absf(float(to.s) - float(from.s)), "", 0]
	for d in [1, -1]:   # out of the first track at its far end in that direction
		var c: float = (l0 - float(from.s)) if d > 0 else float(from.s)
		var k := "%d:%d" % [from.id, d]
		best[k] = [c, "", ""]
		open.append([c, from.id, d])
	while not open.is_empty():
		open.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		var cur: Array = open.pop_front()
		var key := "%d:%d" % [cur[1], cur[2]]
		if cur[0] > best[key][0] or (not goal.is_empty() and cur[0] >= goal[0]):
			continue
		var t: int = cur[1]
		var dt: int = cur[2]
		var lt := Geo.length(tracks[t].pts)
		if best[key][1] != "" and best[key][2] == "" and lt >= room + 8.0:   # in after a turnout: it may stop and back out
			var rk := "%d:%d" % [t, -dt]
			var rc: float = cur[0] - lt + back * 2.0 + 80.0
			if not best.has(rk) or rc < best[rk][0]:
				best[rk] = [rc, key, "back"]
				open.append([rc, t, -dt])
		var end := 1 if dt > 0 else 0
		var node: int = _ends[t][end]
		var out_dir := outward(tracks[t].pts, end)
		for arm: Array in _nodes[node].arms:
			var o: int = arm[0]
			var oe: int = arm[1]
			if o == t and oe == end:
				continue
			if out_dir.dot(-outward(tracks[o].pts, oe)) < TURN:
				continue   # a sharp corner
			var od := 1 if oe == 0 else -1
			var ok := "%d:%d" % [o, od]
			var ol := Geo.length(tracks[o].pts)
			if o == to.id:
				var c2: float = cur[0] + (float(to.s) if od > 0 else ol - float(to.s))
				if goal.is_empty() or c2 < goal[0]:
					goal = [c2, key, od]
			var c: float = cur[0] + ol
			if not best.has(ok) or c < best[ok][0]:
				best[ok] = [c, key, ""]
				open.append([c, o, od])
	if goal.is_empty():
		return []
	if goal[1] == "":   # along the same track
		var pts: PackedVector2Array = tracks[from.id].pts
		return [Way.cut(pts, from.s, to.s) if from.s <= to.s else Way.flip(Way.cut(pts, to.s, from.s))]
	var chain := []   ## [track, dir, how] from the first track to the last full one
	var k: String = goal[1]
	while k != "":
		var parts := k.split(":")
		chain.push_front([int(parts[0]), int(parts[1]), best[k][2]])
		k = best[k][1]
	var out := []
	var leg := PackedVector2Array()
	for i in chain.size():
		var t: int = chain[i][0]
		var d: int = chain[i][1]
		var pts: PackedVector2Array = tracks[t].pts
		var l := Geo.length(pts)
		var next_back: bool = i + 1 < chain.size() and chain[i + 1][2] == "back"
		var a := 0.0 if d > 0 else l    ## where it runs on this track, in the direction of the track
		var b := l if d > 0 else 0.0
		if i == 0:
			a = float(from.s)
		elif chain[i][2] == "back":
			a = back if d < 0 else l - back   # from where it turned back
		if next_back:
			b = back if d > 0 else l - back
		var piece := Way.cut(pts, minf(a, b), maxf(a, b))
		if d < 0:
			piece = Way.flip(piece)
		_append(leg, piece)
		if next_back:
			out.append(leg)
			leg = PackedVector2Array()
	var tp: PackedVector2Array = tracks[to.id].pts
	var ld: int = goal[2]
	_append(leg, Way.cut(tp, 0.0, float(to.s)) if ld > 0 else Way.flip(Way.cut(tp, float(to.s), Geo.length(tp))))
	out.append(leg)
	return out


static func _append(out: PackedVector2Array, piece: PackedVector2Array) -> void:
	for p in piece:
		if out.is_empty() or out[-1].distance_to(p) > 0.05:
			out.append(p)


# =================================================================== lines ==
## Works out a train between two stops: {error, cost, line}.
func plan_line(a: Building, b: Building) -> Dictionary:
	var out := {"error": "", "cost": LOCO + WAGON * WAGONS, "line": PackedVector2Array()}
	if not is_stop(a) or not is_stop(b):
		out.error = "Trains run between railway stops"
	elif a == b:
		out.error = "Pick another stop"
	elif lines.values().any(func(x: Dictionary) -> bool: return a.id in x.stops and b.id in x.stops):
		out.error = "A train runs between them already"
	if out.error != "":
		return out
	var sa := stop_spot(a)
	var sb := stop_spot(b)
	if sa.is_empty() or sb.is_empty():
		out.error = "%s has no track" % (a if sa.is_empty() else b).def.name
		return out
	out.line = route(sa, sb, length_of({"cars": ["loco", "box", "box", "box", "box"]}))
	if out.line.size() < 2:
		out.error = "No track leads from one to the other"
	elif not sim.can_pay(out.cost):
		out.error = "Not enough money"
	return out


## Buys an engine and its wagons; they start at the first stop.
func add_line(a: Building, b: Building) -> Dictionary:
	var p := plan_line(a, b)
	if p.error != "":
		return {}
	sim.spend(p.cost, "Vehicles")
	var heavy: bool = a.def.get("heavy", false) or b.def.get("heavy", false)
	var cars := ["loco"]
	for i in WAGONS:
		cars.append("flat" if heavy and i < 2 else "box")
	var id: int = sim._new_id()
	var sp := stop_spot(a)
	var d: Vector2 = Way.dir(p.line, 0.5)
	var l := {"id": id, "stops": [a.id, b.id], "cars": cars, "state": "load", "at": 0, "t": 8.0, "v": 0.0,
		"path": PackedVector2Array(), "s": 0.0, "goal": 0.0, "face": d, "cargo": {}, "sent": 0, "error": "", "hold": []}
	_rest(l, sp.pos, d)
	lines[id] = l
	_moved()
	return l


func remove_line(id: int) -> void:
	if lines.has(id):
		sim.earn((LOCO + WAGON * WAGONS) * 0.5, "Vehicles")
		lines.erase(id)
		_moved()


func forget_building(id: int) -> void:
	for l: Dictionary in lines.values().duplicate():
		if id in l.stops:
			lines.erase(l.id)
	_moved()


static func length_of(l: Dictionary) -> float:
	var n := 0.0
	for c: String in l.cars:
		n += float(LENGTH[c])
	return n


## Puts a standing train with its middle at a point.
func _rest(l: Dictionary, at: Vector2, d: Vector2) -> void:
	var half := length_of(l) * 0.5 + 2.0
	l.path = PackedVector2Array([at - d * half, at + d * half])
	l.s = half * 2.0 - 2.0
	l.goal = l.s


## Where the middle of car i is along the path of its train.
static func middle(l: Dictionary, i: int) -> float:
	var off := 0.0
	for k in i:
		off += float(LENGTH[l.cars[k]])
	return float(l.s) - off - float(LENGTH[l.cars[i]]) * 0.5


func advance(dt: float) -> void:
	for l: Dictionary in lines.values():
		match l.state:
			"run":
				var left: float = l.goal - l.s
				l.v = minf(minf(float(l.v) + ACC * dt, VMAX), sqrt(2.0 * DEC * maxf(left, 0.0)) + 0.15)
				l.s = minf(float(l.s) + float(l.v) * dt, l.goal)
				if l.goal - l.s < 0.02:
					_arrive(l)
			_:
				l.t = float(l.t) - dt
				if l.t <= 0.0:
					if l.state == "turn":
						_start_leg(l)
					else:
						_depart(l)


func _depart(l: Dictionary) -> void:
	var a: Building = sim.buildings.get(l.stops[l.at])
	var b: Building = sim.buildings.get(l.stops[(int(l.at) + 1) % l.stops.size()])
	if a == null or b == null:
		return
	var ways := legs(stop_spot(a), stop_spot(b), length_of(l))
	if ways.is_empty():
		l.error = "No track to the %s" % b.def.name
		l.state = "wait"
		l.t = 3.0
		return
	var used := []
	for w: PackedVector2Array in ways:
		for t: int in _tracks_on(w):
			if not t in used:
				used.append(t)
	for o: Dictionary in lines.values():
		if o != l and (o.hold as Array).any(func(t: int) -> bool: return t in used):
			l.state = "wait"   # another train is on the way
			l.error = ""
			l.t = 2.0
			return
	l.legs = ways
	l.leg = 0
	l.hold = used
	_start_leg(l)


## Sets a train off on its next leg; the engine pulls or pushes, whichever end leads.
func _start_leg(l: Dictionary) -> void:
	var way: PackedVector2Array = l.legs[l.leg]
	var d := Way.dir(way, 0.5)
	if (l.face as Vector2).dot(d) < 0.0:
		l.cars.reverse()   # the engine now pushes
	var half := length_of(l) * 0.5
	var e := Way.dir(way, INF)
	var path := PackedVector2Array([way[0] - d * (half + 2.0)])
	path.append_array(way)
	path.append(way[-1] + e * (half + 2.0))
	l.path = path
	l.s = half + 2.0 + half
	l.goal = half + 2.0 + Geo.length(way) + half
	l.face = d
	l.state = "run"
	l.error = ""
	l.v = 0.0


func _tracks_on(way: PackedVector2Array) -> Array:
	var out := []
	for p in Geo.resample(way, 6.0):
		var s := spot(p, 0.5)
		if not s.is_empty() and not s.id in out:
			out.append(s.id)
	return out


func _arrive(l: Dictionary) -> void:
	l.v = 0.0
	l.face = Way.dir(l.path, float(l.goal) - length_of(l) * 0.5)
	if int(l.get("leg", 0)) + 1 < (l.get("legs", []) as Array).size():
		l.leg = int(l.leg) + 1   # past the turnout: the driver walks to the other end and backs in
		l.state = "turn"
		l.t = 6.0
		return
	l.legs = []
	l.at = (int(l.at) + 1) % l.stops.size()
	var b: Building = sim.buildings.get(l.stops[l.at])
	var here := stop_spot(b) if b else {}
	l.hold = [here.id] if not here.is_empty() else []
	var moved := _exchange(l, b) if b else 0
	l.state = "load"
	l.t = 18.0 + moved * 0.6


## Does a stop hand this good on to a building that wants it?
func _sends(x: Building, k: String) -> bool:
	return sim.transport.of_building(x.id).any(func(r: Dictionary) -> bool: return r.a == x.id and sim.wants(sim.buildings[r.b], k))


## Do forklifts bring this good to a stop?
func _gets(x: Building, k: String) -> bool:
	return sim.transport.of_building(x.id).any(func(r: Dictionary) -> bool:
		return r.b == x.id and sim.buildings.has(r.a) and k in sim.transport.cargo(sim.buildings[r.a], x))


## Can a stop hand out a good because a train brings it there?
func brings(x: Building, k: String) -> bool:
	for l: Dictionary in lines.values():
		if not x.id in l.stops:
			continue
		for id: int in l.stops:
			if id != x.id and sim.buildings.has(id) and _gets(sim.buildings[id], k):
				return true
	return false


static func heavy(k: String) -> bool:
	var d: Dictionary = Fleet.LOADS.get(Defs.base_of(k), {})
	return d.get("heavy", false) or d.get("gun", false) or Fleet.self_driving(k)


func _room(l: Dictionary, hv: bool) -> int:
	var n := 0
	for c: String in l.cars:
		if c != "loco" and (c == "flat") == hv:
			n += int(HOLDS[c])
	if not hv and n == 0:
		return 0
	for k: String in l.cargo:
		if heavy(k) == hv:
			n -= ceili(float(l.cargo[k]) / float(Fleet.pallet(k)) - 0.001)
	return n


## Unloads what is wanted here, loads what is wanted elsewhere. Returns the pallets moved.
func _exchange(l: Dictionary, x: Building) -> int:
	var moved := 0
	var others: Array = l.stops.filter(func(id: int) -> bool: return id != x.id and sim.buildings.has(id)).map(func(id: int) -> Building: return sim.buildings[id])
	for k: String in (l.cargo as Dictionary).keys():
		if not (_sends(x, k) or not others.any(func(o: Building) -> bool: return _sends(o, k))):
			continue
		var n := mini(int(l.cargo[k]), maxi(0, sim.capacity_for(x, k) - x.count(k)))
		if n <= 0:
			continue
		SimLand._bump(l.cargo, k, -n)
		SimLand._bump(x.stock, k, n)
		moved += ceili(float(n) / Fleet.pallet(k))
	for k: String in (x.stock as Dictionary).keys():
		if _sends(x, k) or (heavy(k) and not x.def.get("heavy", false)):
			continue
		if not (l.stops.size() == 2 or others.any(func(o: Building) -> bool: return _sends(o, k))):
			continue
		var room := _room(l, heavy(k)) * Fleet.pallet(k)
		var n := mini(x.count(k), room)
		if n <= 0:
			continue
		SimLand._bump(x.stock, k, -n)
		SimLand._bump(l.cargo, k, n)
		l.sent = int(l.sent) + n
		moved += ceili(float(n) / Fleet.pallet(k))
	if moved > 0:
		sim.building_changed.emit(x)
	return moved
