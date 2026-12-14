class_name SimLand
extends RefCounted
## The part of the simulation that stands on the ground: placing and removing buildings,
## roads, power lines and proving grounds. Everything is placed freely, in metres. Sim adds the economy.

signal building_added(b: Building)
signal building_removed(b: Building)
signal building_changed(b: Building)
signal power_changed
signal roads_changed(lines: Array, added: bool)
signal zone_changed(id: int)
signal mover_added(m: Dictionary)
signal mover_removed(id: int)
signal test_started
signal test_finished(result: Dictionary)
signal exploded(pos: Vector3, power: float)
signal event_fired(ev: Dictionary)
signal directive_done(index: int)
signal orders_changed
signal models_changed
signal toast(kind: String, text: String)
signal sold(pos: Vector3, amount: float)

var buildings := {}   ## id -> Building
var pylons := {}      ## id -> {id, pos: Vector2}
var cables := {}      ## id -> {id, a, b}, ends are buildings or pylons
var roads := {}       ## id -> {id, pts: PackedVector2Array}
var zones := {}       ## id -> PackedVector2Array, the corners of the proving ground
var movers := {}      ## id -> {id, kind, key, pts, len, s, speed, owner}: ships on their way out
var next_id := 1
var nav := Nav.new(self)
var net := RoadNet.new()
var transport := Transport.new(self)   ## connections, vehicles and loading bays
var sections := Sections.new(self)

var sandbox := false
var money := 0.0
var ledger := {}
var permit := 0
var unlocked := {}
var test := {}
var train := {"state": "away", "x": 0.0, "t": 4.0, "cargo": {}}
var _topology_dirty := true
var _nets := {}


func _new_id() -> int:
	next_id += 1
	return next_id - 1


# ================================================================= finance ==
func spend(amount: float, cat: String) -> void:
	if not sandbox:
		money -= amount
	ledger[cat] = float(ledger.get(cat, 0.0)) - amount


func earn(amount: float, cat: String) -> void:
	if not sandbox:
		money += amount
	ledger[cat] = float(ledger.get(cat, 0.0)) + amount


func can_pay(amount: float) -> bool:
	return sandbox or money >= amount


func unlock(id: String) -> bool:
	return sandbox or unlocked.has(id)


func count_def(def_id: String) -> int:
	var n := 0
	for b: Building in buildings.values():
		if b.def_id == def_id:
			n += 1
	return n


func first_of(def_id: String) -> Building:
	for b: Building in buildings.values():
		if b.def_id == def_id:
			return b
	return null


static func _bump(d: Dictionary, k: String, n: int) -> void:
	var v := int(d.get(k, 0)) + n
	if v <= 0:
		d.erase(k)
	else:
		d[k] = v


# =============================================================== buildings ==
## Moves special buildings to where they must stand. Returns [position, yaw].
static func snap(def_id: String, p: Vector2, yaw: float) -> Array:
	var h: Vector2 = Defs.BUILDINGS[def_id].size * 0.5
	if def_id == "rail_station":
		var x := clampf(p.x, -Geo.HX + h.x + 8.0, Geo.rail_end() - h.x - 4.0)
		var d := Geo.rail_dir(x)
		return [Vector2(x, Geo.rail_z(x)) + Vector2(-d.y, d.x) * (h.y + 3.0), -d.angle()]
	if def_id == "shipyard":
		var z := clampf(p.y, -Geo.HZ + 70.0, Geo.HZ - 70.0)
		# the mean direction of the shore over the width of the yard
		var d := Vector2(h.y * 2.0, -(Geo.coast_x(z + h.y) - Geo.coast_x(z - h.y))).normalized()
		return [Vector2(Geo.coast_x(z), z) - d * (h.x - 24.0), -d.angle()]
	return [Vector2(clampf(p.x, -Geo.HX + 6.0, Geo.HX - 6.0), clampf(p.y, -Geo.HZ + 6.0, Geo.HZ - 6.0)), yaw]


static func probe(def_id: String, p: Vector2, yaw: float) -> Building:
	var b := Building.new()
	b.def_id = def_id
	b.pos = p
	b.yaw = yaw
	return b


func zone_at(p: Vector2) -> int:
	for id: int in zones:
		if Geometry2D.is_point_in_polygon(p, zones[id]):
			return id
	return 0


func building_at(p: Vector2, grow := 0.0) -> Building:
	for b: Building in buildings.values():
		var l := b.to_local(p).abs() - b.half
		if l.x <= grow and l.y <= grow:
			return b
	return null


## Distance to the closest road surface or the highway, 0 on it.
func road_gap(p: Vector2) -> float:
	var d := Geo.road_distance(p) - Geo.HIGHWAY_W
	for r: Dictionary in roads.values():
		if Geo.bounds(r.pts, 60.0).has_point(p):
			d = minf(d, Geo.distance_to_line(p, r.pts) - Geo.ROAD_W)
	return maxf(d, 0.0)


func zone_overlaps(poly: PackedVector2Array) -> bool:
	for z: PackedVector2Array in zones.values():
		if not Geometry2D.intersect_polygons(z, poly).is_empty():
			return true
	return false


static func encloses(outer: PackedVector2Array, inner: PackedVector2Array) -> bool:
	for p in inner:
		if not Geometry2D.is_point_in_polygon(p, outer):
			return false
	for i in outer.size():
		for k in inner.size():
			if Geometry2D.segment_intersects_segment(outer[i], outer[(i + 1) % outer.size()], inner[k], inner[(k + 1) % inner.size()]) != null:
				return false
	return true


## Empty string when the building can stand here, otherwise the reason it cannot.
func check_place(def_id: String, p: Vector2, yaw: float) -> String:
	var d: Dictionary = Defs.BUILDINGS[def_id]
	if d.has("limit") and count_def(def_id) >= int(d.limit):
		return "You can only have one"
	var b := probe(def_id, p, yaw)
	var tight := b.poly(0.6)
	var corners := b.poly()
	for c in corners:
		if not Geo.inside(c) and def_id != "shipyard":
			return "Outside your land"
	for o: Building in buildings.values():
		if o.pos.distance_to(p) < o.half.length() + b.half.length() + 1.0 and Building.overlap(tight, o.poly(0.6)):
			return "Too close to the %s" % o.def.name
	for y: Dictionary in transport.all_bays():
		if buildings[y.b].pos.distance_to(p) < b.half.length() + 70.0 and Building.overlap(tight, transport.pad(y)):
			return "A loading bay is in the way"
	for q: Dictionary in pylons.values():
		if b.distance(q.pos) < 1.2:
			return "A pylon is in the way"
	for c: Dictionary in cables.values():
		var ends := cable_ends(c)
		if b.crosses(ends[0], ends[1], 0.5):
			return "A power line is in the way"
	for r: Dictionary in roads.values():
		for i in r.pts.size() - 1:
			if b.crosses(r.pts[i], r.pts[i + 1], Geo.ROAD_W + 0.3):
				return "A road is in the way"
	var rim := Geo.resample(corners + PackedVector2Array([corners[0]]), 5.0)
	if d.cat == "range":
		var zid := zone_at(p)
		if zid == 0 or not encloses(zones[zid], corners):
			return "Must be inside a proving ground"
		for q in rim:
			if d.has("sea") and Geo.shore(q) > -3.0:
				return "Must float on water"
			if not d.has("sea") and Geo.is_water(q):
				return "Must stand on land"
		if zone_structs(zid).size() >= int(permit_info().slots):
			return "No structure slots left. Upgrade the permit"
	else:
		if zone_overlaps(corners):
			return "Reserved for the proving ground"
		for q in rim:
			if Geo.road_distance(q) < Geo.HIGHWAY_W + 2.0:
				return "Too close to the highway"
			if def_id != "rail_station" and Geo.rail_distance(q) < Geo.RAIL_W + 1.5:
				return "Too close to the railway"
			if def_id != "shipyard" and Geo.is_water(q):
				return "Must stand on land"
	return "" if can_pay(d.cost) else "Not enough money"


func build(def_id: String, p: Vector2, yaw: float) -> Building:
	if check_place(def_id, p, yaw) != "":
		return null
	spend(Defs.BUILDINGS[def_id].cost, "Construction")
	return _place(def_id, p, yaw)


func _place(def_id: String, p: Vector2, yaw: float) -> Building:
	var b := probe(def_id, p, yaw)
	b.id = _new_id()
	if b.def.has("recipes"):
		b.recipe = b.def.recipes[0]
	if def_id == "truck_depot":
		_fit_trucks(b)
	b.sell = b.def.cat == "logistics"
	buildings[b.id] = b
	sections.enter(b)
	_changed()
	building_added.emit(b)
	return b


func _changed() -> void:
	_topology_dirty = true
	nav.dirty = true
	transport.dirty = true


func _fit_trucks(b: Building) -> void:
	while b.trucks.size() < int(Defs.TRUCKS[b.level - 1].count):
		b.trucks.append({"state": "idle", "t": 0.0, "cargo": {}})


func refund_of(b: Building) -> float:
	return float(b.def.cost) * 0.5 * b.level


func demolish(id: int) -> void:
	var b: Building = buildings.get(id)
	if b == null or b.def_id == "hq":
		return
	transport.forget_building(id)
	for cid: int in cables.keys():
		if cables[cid].a == id or cables[cid].b == id:
			cables.erase(cid)
	for mid: int in movers.keys():
		if movers[mid].get("owner", 0) == id:
			_drop_mover(mid)
	if b.def_id == "rail_station":
		train = {"state": "away", "x": 0.0, "t": 4.0, "cargo": {}}
	if not test.is_empty() and (test.from == id or test.to == id):
		test = {}
		test_finished.emit({})
	earn(refund_of(b), "Construction")
	buildings.erase(id)
	sections.leave(b)
	_changed()
	building_removed.emit(b)
	power_changed.emit()


func _drop_mover(id: int) -> void:
	movers.erase(id)
	mover_removed.emit(id)


# =============================================================== transport ==
func has_outputs(b: Building) -> bool:
	return b.def_id in ["raw_yard", "warehouse"] or (b.def.has("recipes") and b.def_id != "shipyard")


func has_inputs(b: Building) -> bool:
	return b.def.has("recipes") or b.def_id in ["warehouse", "truck_depot", "rail_station"]


## Could this good ever come from this building?
func makes(b: Building, key: String) -> bool:
	if Defs.PRODUCTS.has(key) and (Defs.PRODUCTS[key].ship == "sea" or Fleet.self_driving(key)):
		return false
	if b.def_id == "raw_yard":
		return key == b.import_kind
	if b.def_id == "warehouse":
		return true
	return b.def.has("recipes") and key in b.def.recipes and (Defs.ITEMS.has(key) or unlock(key))


## Could this building ever need this good?
func wants(b: Building, key: String) -> bool:
	if b.def_id == "warehouse":
		return not (Defs.PRODUCTS.has(key) and Defs.PRODUCTS[key].ship != "light")
	if b.def_id in ["truck_depot", "rail_station"]:
		return Defs.PRODUCTS.has(key) and unlock(key) and Defs.PRODUCTS[key].ship in (["light"] if b.def_id == "truck_depot" else ["light", "heavy"])
	return b.def.has("recipes") and b.def.recipes.any(func(r: String) -> bool: return Defs.RECIPES[r].in.has(key) and (Defs.ITEMS.has(r) or unlock(r)))


# ============================================================= power lines ==
func node_pos(id: int) -> Vector2:
	return pylons[id].pos if pylons.has(id) else buildings[id].pos


## Where a line starts and ends: at a pylon, or at the wall of a building.
func cable_ends(c: Dictionary) -> PackedVector2Array:
	return span(c.a, node_pos(c.b) if not buildings.has(c.b) else buildings[c.b].edge(node_pos(c.a)), c.b)


func span(a: int, to: Vector2, b := 0) -> PackedVector2Array:
	var from: Vector2 = buildings[a].edge(to) if buildings.has(a) else pylons[a].pos
	if b and buildings.has(b):
		to = buildings[b].edge(from)
	return PackedVector2Array([from, to])


func takes_power(b: Building) -> bool:
	return b.def.cat != "range" and (b.def.power > 0 or b.def.has("supply"))


## Can a line run from node a to this point (or to the node b)?
func check_span(a: int, to: Vector2, b := 0) -> String:
	if a == b:
		return "Pick something else"
	for c: Dictionary in cables.values():
		if b and ((c.a == a and c.b == b) or (c.a == b and c.b == a)):
			return "Already connected"
	var s := span(a, to, b)
	if s[0].distance_to(s[1]) > Defs.SPAN:
		return "Too far. Set a pylon in between"
	for x: Building in buildings.values():
		if x.id != a and x.id != b and x.crosses(s[0], s[1], 0.6):
			return "The line would run through the %s" % x.def.name
	return ""


func check_pylon(p: Vector2) -> String:
	if not Geo.inside(p) or Geo.is_water(p):
		return "Cannot stand here"
	if building_at(p, 1.2):
		return "Space is taken"
	if road_gap(p) < 0.8:
		return "A road is in the way"
	if Geo.rail_distance(p) < Geo.RAIL_W + 0.5:
		return "Too close to the railway"
	if zone_at(p):
		return "Reserved for the proving ground"
	for y: Dictionary in transport.all_bays():
		if y.pos.distance_to(p) < 30.0 and Geometry2D.is_point_in_polygon(p, transport.pad(y)):
			return "A loading bay is in the way"
	for o: Dictionary in pylons.values():
		if o.pos.distance_to(p) < 5.0:
			return "Too close to another pylon"
	return ""


func span_cost(a: int, to: Vector2, b := 0) -> float:
	var s := span(a, to, b)
	return ceilf(s[0].distance_to(s[1])) * Defs.CABLE_COST + (0 if b else Defs.PYLON_COST)


## Sets a pylon and connects it to the node a. Returns its id, 0 when that is not possible.
func build_pylon(p: Vector2, a := 0) -> int:
	if check_pylon(p) != "" or (a and check_span(a, p) != ""):
		return 0
	var cost := span_cost(a, p) if a else float(Defs.PYLON_COST)
	if not can_pay(cost):
		return 0
	spend(cost, "Construction")
	var id := _new_id()
	pylons[id] = {"id": id, "pos": p}
	if a:
		var c := {"id": _new_id(), "a": a, "b": id}
		cables[c.id] = c
	_changed()
	power_changed.emit()
	return id


func build_cable(a: int, b: int) -> bool:
	if check_span(a, node_pos(b), b) != "" or not can_pay(span_cost(a, node_pos(b), b)):
		return false
	spend(span_cost(a, node_pos(b), b), "Construction")
	var c := {"id": _new_id(), "a": a, "b": b}
	cables[c.id] = c
	_topology_dirty = true
	power_changed.emit()
	return true


func remove_cable(id: int) -> void:
	if cables.erase(id):
		_topology_dirty = true
		power_changed.emit()


func remove_pylon(id: int) -> void:
	for cid: int in cables.keys():
		if cables[cid].a == id or cables[cid].b == id:
			cables.erase(cid)
	if pylons.erase(id):
		earn(Defs.PYLON_COST * 0.5, "Construction")
		_changed()
		power_changed.emit()


func _refresh_topology() -> void:
	_topology_dirty = false
	net.rebuild(roads, buildings.values())
	for b: Building in buildings.values():
		b.net = -1
		b.road_link = b.def.cat != "range" and net.entry(b) >= 0
		if b.def_id == "truck_depot":
			b.highway_path = net.way_out(b)
	if transport.dirty:
		transport.refresh()
	var adj := {}
	for c: Dictionary in cables.values():
		for p: Array in [[c.a, c.b], [c.b, c.a]]:
			if not adj.has(p[0]):
				adj[p[0]] = []
			adj[p[0]].append(p[1])
	_nets = {}
	var n := 0
	var seen := {}
	for id: int in buildings:
		if seen.has(id) or not (adj.has(id) or buildings[id].def.has("supply")):
			continue
		var q := [id]
		seen[id] = true
		while not q.is_empty():
			var x: int = q.pop_back()
			if buildings.has(x):
				buildings[x].net = n
			for o: int in adj.get(x, []):
				if not seen.has(o):
					seen[o] = true
					q.append(o)
		_nets[n] = {"supply": 0.0, "demand": 0.0}
		n += 1


# =================================================================== roads ==
const JOIN := 5.0          ## a road end this close to another road is joined to it
const SCRAP := 1.0         ## no pieces shorter than this
const ROAD_BEND := 9.0     ## tightest radius of a road


## What a road point would connect to: {kind: "end" | "road" | "highway", pos, id, s}, empty on open ground.
func road_spot(p: Vector2, reach := JOIN, list := roads) -> Dictionary:
	var best := reach
	var out := {}
	for r: Dictionary in list.values():
		for e: int in [0, -1]:
			var d: float = r.pts[e].distance_to(p)
			if d < best:
				best = d
				out = {"kind": "end", "pos": r.pts[e], "id": r.id, "s": 0.0}
	if not out.is_empty():
		return out
	for r: Dictionary in list.values():
		if Geo.bounds(r.pts, reach).has_point(p):
			var q := Geo.closest_on_line(p, r.pts)
			if q.distance_to(p) < best:
				best = q.distance_to(p)
				out = {"kind": "road", "pos": q, "id": r.id, "s": Way.along(r.pts, q)}
	if Geo.road_distance(p) < maxf(reach, Geo.HIGHWAY_W) and (out.is_empty() or Geo.road_distance(p) < best):
		out = {"kind": "highway", "pos": RoadNet.highway_at(p), "id": 0, "s": 0.0}
	return out


## Works out a road without building it: joins its ends, rounds the corner where it continues another road, and cuts
## every road it crosses. Returns {error, line, cost, blocker, pieces: lines of the new road, change: {id: lines}}.
func plan_road(pts: PackedVector2Array, free := false) -> Dictionary:
	var out := {"error": "", "line": pts, "cost": 0.0, "blocker": null, "pieces": [], "change": {}, "rounded": []}
	if Geo.length(pts) < 4.0:
		out.error = "Too short"
		return out
	var line := Geo.resample(pts, 2.0)
	var now := {}   # the roads as they will be
	for id: int in roads:
		now[id] = {"id": id, "pts": roads[id].pts}
	var cuts := {}  # road -> distances where it is cut
	var joined := [false, false]
	for pass_ in 2:   # ends first: a rounded corner changes the length of the other road
		for e in 2:
			var spot := road_spot(line[-e], JOIN, now)
			if spot.is_empty() or joined[e] or (pass_ == 0 and spot.kind != "end"):
				continue
			joined[e] = true
			line = _pull(line, e, spot.pos)
			if spot.kind == "road":
				cuts[spot.id] = cuts.get(spot.id, []) + [spot.s]
			elif spot.kind == "end" and Geo.road_distance(spot.pos) > 1.0:
				var r := _round_join(line, e, spot.pos, now)
				if not r.is_empty():
					line = r.line
					now[r.id].pts = r.other
					out.change[r.id] = [r.other]
					out.rounded.append(r.id)
	if Geo.length(line) < 4.0:
		out.error = "Too short"
		return out
	# crossings close to the end of another road go through that end
	var own := []
	var through := PackedVector2Array()
	for pass_ in 2:
		for r: Dictionary in now.values():
			if not Geo.bounds(r.pts, 1.0).intersects(Geo.bounds(line, 1.0)):
				continue
			var l := Geo.length(line)
			var lr := Geo.length(r.pts)
			for h: Array in Way.hits(line, r.pts):
				if (joined[0] and h[0] < 2.0) or (joined[1] and h[0] > l - 2.0):
					continue
				var node: Vector2 = r.pts[0] if h[1] < lr * 0.5 else r.pts[-1]
				if pass_ == 1:
					if h[2].distance_to(node) > 4.0 or not node in through:
						own.append(h[0])
						cuts[r.id] = cuts.get(r.id, []) + [h[1]]
				elif minf(h[1], lr - h[1]) < 4.0 and h[0] > 7.0 and h[0] < l - 7.0 and not node in through:
					through.append(node)
					if h[2].distance_to(node) > 0.05:
						var a := Way.cut(line, 0.0, h[0] - 6.0)
						a.append(node)
						a.append_array(Way.cut(line, h[0] + 6.0, l))
						line = a
					break
	for node in through:
		own.append(Way.along(line, node))
	var zs := []
	var box := Geo.bounds(line, 8.0)
	var z := box.position.y
	while z <= box.end.y:
		zs.append(Vector2(Geo.road_x(z), z))
		z += 2.0
	var len_ := Geo.length(line)
	if zs.size() > 1:
		for h: Array in Way.hits(line, PackedVector2Array(zs)):
			if not ((joined[0] and h[0] < 3.0) or (joined[1] and h[0] > len_ - 3.0)):
				own.append(h[0])
	out.line = line
	out.cost = len_ * Defs.ROAD_COST
	if not free:
		_judge_road(out, now)
	own.sort()
	var last := 0.0
	for s: float in own + [len_]:
		if s == len_ or (s - last > SCRAP and len_ - s > SCRAP):
			out.pieces.append(Way.cut(line, last, s))
			last = s
	for id: int in cuts:
		var at: Array = cuts[id]
		at.sort()
		var p: PackedVector2Array = now[id].pts
		var parts := []
		last = 0.0
		var all := Geo.length(p)
		for s: float in at + [all]:
			if s == all or (s - last > SCRAP and all - s > SCRAP):
				parts.append(Way.cut(p, last, s))
				last = s
		out.change[id] = parts
	return out


## Moves the end of a line (0 = first, 1 = last point) to a place nearby.
static func _pull(line: PackedVector2Array, e: int, to: Vector2) -> PackedVector2Array:
	var l := Way.flip(line) if e == 0 else line
	var d := l[-1].distance_to(to)
	if d > 0.02:
		var part := Way.cut(l, 0.0, Geo.length(l) - d * 1.5 - 0.5)
		l = part if not part.is_empty() else PackedVector2Array([l[0]])
	else:
		l = l.slice(0, -1)
	l.append(to)
	return Way.flip(l) if e == 0 else l


## A road that goes on from the end of another one at an angle: the corner becomes a curve shared by both.
func _round_join(line: PackedVector2Array, e: int, node: Vector2, now: Dictionary) -> Dictionary:
	var other := {}
	for r: Dictionary in now.values():
		for k: int in [0, -1]:
			if r.pts[k].distance_to(node) < RoadNet.SAME:
				if not other.is_empty():
					return {}   # a junction already
				other = {"id": r.id, "flip": k == -1, "pts": Way.flip(r.pts) if k == -1 else r.pts}
	if other.is_empty():
		return {}
	var mine := line if e == 0 else Way.flip(line)
	var turn := absf((-Way.dir(other.pts, 0.6)).angle_to(Way.dir(mine, 0.6)))
	if turn < 0.05 or turn > 1.95:
		return {}
	var room := minf(Geo.length(mine), Geo.length(other.pts)) * 0.45
	for t: float in [18.0, 14.0, 10.0, 6.0, 3.0]:
		if t > room:
			continue
		var a := Way.at(other.pts, t)
		var b := Way.at(mine, t)
		var c := node
		var x: Variant = Geometry2D.line_intersects_line(a, Way.dir(other.pts, t), b, Way.dir(mine, t))
		if x != null and x.distance_to(node) < t * 0.5:
			c = x
		var curve := Way.bend(a, c, b, 1.0)
		if building_near(curve, Geo.ROAD_W + 0.3) != null or Way.tightest(curve) < 5.0:
			continue
		var half := Geo.length(curve) * 0.5
		var his := Way.cut(other.pts, t, INF)
		var first := Way.flip(Way.cut(curve, 0.0, half))
		first.append_array(his.slice(1))
		var rest := Way.cut(curve, half, INF)
		rest.append_array(Way.cut(mine, t, INF).slice(1))
		return {"id": other.id, "other": Way.flip(first) if other.flip else first, "line": rest if e == 0 else Way.flip(rest)}
	return {}


## The first building closer than grow to a line.
func building_near(line: PackedVector2Array, grow: float) -> Building:
	var box := Geo.bounds(line)
	for b: Building in buildings.values():
		if not box.grow(b.half.length() + grow).has_point(b.pos):
			continue
		for i in line.size() - 1:
			if b.crosses(line[i], line[i + 1], grow):
				return b
	return null


## Writes into the plan why the road cannot run here.
func _judge_road(plan: Dictionary, now: Dictionary) -> void:
	var line := Geo.resample(plan.line, 3.0)
	for p in line:
		if not Geo.inside(p, -12.0):
			plan.error = "Outside your land"
		elif Geo.shore(p) < 12.0:
			plan.error = "Too close to the water"
		elif Geo.rail_distance(p) < Geo.RAIL_W + Geo.ROAD_W:
			plan.error = "Too close to the railway"
		elif zone_at(p):
			plan.error = "Reserved for the proving ground"
		if plan.error != "":
			return
	plan.blocker = building_near(line, Geo.ROAD_W + 0.2)
	if plan.blocker:
		plan.error = "The %s is in the way" % plan.blocker.def.name
		return
	for p: Dictionary in pylons.values():
		if Geo.bounds(line, 5.0).has_point(p.pos) and Geo.distance_to_line(p.pos, line) < Geo.ROAD_W + 0.6:
			plan.error = "A pylon is in the way"
			return
	for i in line.size() - 1:
		for k in range(i + 2, line.size() - 1):
			if Geometry2D.segment_intersects_segment(line[i], line[i + 1], line[k], line[k + 1]) != null:
				plan.error = "The road crosses itself"
				return
	# roads may touch and cross, but not lie on top of each other
	var box := Geo.bounds(line, 12.0)
	for id: int in [0] + now.keys():
		var pts: PackedVector2Array = now[id].pts if id else PackedVector2Array()
		if id and not Geo.bounds(pts).intersects(box):
			continue
		var near := Geo.ROAD_W * 2.0 + 0.2 if id else Geo.HIGHWAY_W + Geo.ROAD_W
		var run := 0
		for i in line.size():
			var d := Geo.distance_to_line(line[i], pts) if id else Geo.road_distance(line[i])
			run = run + 1 if d < near else 0
			var most := 22.0 if run == i + 1 else 44.0
			if run * 3.0 > most or (i == line.size() - 1 and run * 3.0 > 22.0):
				plan.error = "Too close along another road" if id else "Too close along the highway"
				return
	if Way.tightest(plan.line) < ROAD_BEND - 4.5:
		plan.error = "The bend is too tight"
	elif not can_pay(plan.cost):
		plan.error = "Not enough money"


## Can a road run along these points?
func check_road(pts: PackedVector2Array) -> String:
	return plan_road(pts).error


## Returns the id of the first new piece, 0 when the road is not possible.
func build_road(pts: PackedVector2Array) -> int:
	var plan := plan_road(pts)
	if plan.error != "":
		return 0
	spend(plan.cost, "Construction")
	var id := _lay(plan)
	var lines := [plan.line]
	for k: int in plan.rounded:
		lines.append(roads[k].pts)
	_roads_moved(lines, true)
	return id


func _lay(plan: Dictionary) -> int:
	for id: int in plan.change:
		var parts: Array = plan.change[id]
		roads[id].pts = parts[0]
		for i in range(1, parts.size()):
			var k := _new_id()
			roads[k] = {"id": k, "pts": parts[i]}
	var first := 0
	for p: PackedVector2Array in plan.pieces:
		var k := _new_id()
		roads[k] = {"id": k, "pts": p}
		if first == 0:
			first = k
	return first


## Puts the roads back to an earlier state and returns the money.
func undo_road(before: Dictionary, cost: float) -> void:
	earn(cost, "Construction")
	var lines := []
	for id: int in roads:
		if not before.has(id) or before[id].pts != roads[id].pts:
			lines.append(roads[id].pts)
	roads = before
	_roads_moved(lines, false)


## Joins and cuts roads that were saved as loose lines by older versions.
func _weave_roads() -> void:
	var old := roads.values()
	roads = {}
	for r: Dictionary in old:
		var plan := plan_road(r.pts, true)
		if plan.error == "":
			_lay(plan)


func remove_road(id: int) -> void:
	var r: Dictionary = roads.get(id, {})
	if r.is_empty():
		return
	earn(Geo.length(r.pts) * Defs.ROAD_COST * 0.5, "Construction")
	roads.erase(id)
	_roads_moved([r.pts], false)


## lines: the roads that are new, or that are gone.
func _roads_moved(lines: Array, added: bool) -> void:
	_changed()
	roads_changed.emit(lines, added)


## Where a building goes when it is put down beside a road: square to it, with room in front of the doors.
## Returns [position, yaw], or an empty list away from roads.
func beside_road(def_id: String, p: Vector2) -> Array:
	var d: Dictionary = Defs.BUILDINGS[def_id]
	if d.get("fixed", false) or d.cat == "range":
		return []
	var h: Vector2 = d.size * 0.5
	var best := INF
	var at := Vector2.ZERO
	var line := PackedVector2Array()
	for r: Dictionary in roads.values():
		var q := Geo.closest_on_line(p, r.pts)
		if q.distance_to(p) < best:
			best = q.distance_to(p)
			at = q
			line = r.pts
	var want := h.y + (Transport.SETBACK + (1.5 if def_id == "truck_depot" else 0.0) if d.cat in ["production", "logistics"] else Geo.ROAD_W + 4.0)
	var hq := RoadNet.highway_at(p)
	if hq.distance_to(p) - Geo.HIGHWAY_W + Geo.ROAD_W < best:
		best = hq.distance_to(p)
		at = hq
		line = PackedVector2Array([RoadNet.highway_at(hq - Vector2(0, 8)), hq, RoadNet.highway_at(hq + Vector2(0, 8))])
		want += Geo.HIGHWAY_W - Geo.ROAD_W
	if best > want + 5.0:
		return []
	# the middle lines of all roads around, with their half width
	var near := []
	var box := Rect2(at, Vector2.ZERO).grow(h.length() * 2.0 + 40.0)
	for r: Dictionary in roads.values():
		for q: Vector2 in r.pts:
			if box.has_point(q):
				near.append([q, Geo.ROAD_W + 1.2])
	for i in range(-20, 21):
		var q := RoadNet.highway_at(at + Vector2(0, i * 4.0))
		if box.has_point(q):
			near.append([q, Geo.HIGHWAY_W + 2.4])
	var others := buildings.values().filter(func(b: Building) -> bool: return b.pos.distance_to(at) < b.half.length() + h.length() * 2.0 + 40.0)
	var s0 := Way.along(line, at)
	var sides := [1.0]
	if best < Geo.ROAD_W + 1.0:   # on the road itself both sides are as good
		sides = [1.0, -1.0]
	for slide: float in [0.0, 4.0, -4.0, 8.0, -8.0, 12.0, -12.0, 17.0, -17.0, 22.0, -22.0]:   # beside a junction it moves along
		var s := s0 + slide
		if slide != 0.0 and (s < 0.0 or s > Geo.length(line)):
			continue
		var t := Way.dir(line, s)
		var n := Vector2(-t.y, t.x)
		if n.dot(p - at) < 0.0:
			n = -n
		for side: float in sides:
			for k in 4:   # on the inside of a bend the corners need more room
				var b := probe(def_id, Way.at(line, s) + n * side * (want + k * 1.5), atan2(-n.x * side, -n.y * side))
				var tight := b.poly(0.6)
				if others.any(func(o: Building) -> bool: return Building.overlap(tight, o.poly(0.6))):
					continue
				if near.all(func(q: Array) -> bool: return b.distance(q[0]) > q[1]):
					return [b.pos, b.yaw]
	return []


# ========================================================= proving grounds ==
func zone_structs(zid: int) -> Array:
	var out := []
	if zones.has(zid):
		for b: Building in buildings.values():
			if b.def.cat == "range" and Geometry2D.is_point_in_polygon(b.pos, zones[zid]):
				out.append(b)
	return out


func permit_info() -> Dictionary:
	return Defs.PERMITS[Defs.PERMITS.size() - 1 if sandbox else permit]


## A new outline that overlaps the current ground replaces it. {error, cost, id, area}
func check_zone(poly: PackedVector2Array) -> Dictionary:
	var res := {"error": "", "cost": 0.0, "id": 0, "area": Geo.area(poly)}
	if poly.size() < 3:
		res.error = "Set at least three corners"
		return res
	if Geometry2D.triangulate_polygon(poly).is_empty():
		res.error = "The outline crosses itself"
		return res
	var fresh: float = res.area
	if not zones.is_empty():
		res.id = zones.keys()[0]
		var common := 0.0
		for p: PackedVector2Array in Geometry2D.intersect_polygons(zones[res.id], poly):
			common += Geo.area(p)
		if common < 1.0:
			res.error = "Draw over the existing ground to reshape it"
			return res
		fresh -= common
	res.cost = maxf(0.0, fresh) * Defs.ZONE_COST
	var rim := Geo.resample(poly + PackedVector2Array([poly[0]]), 6.0)
	for p in rim:
		if not Geo.inside(p, -70.0 if unlock("sea_target") and Geo.is_water(p) else 0.0):
			res.error = "Outside your land"
		elif Geo.is_water(p) and not unlock("sea_target"):
			res.error = "Sea ranges unlock with the Shipyard"
		elif Geo.road_distance(p) < Geo.HIGHWAY_W + 3.0 or Geo.rail_distance(p) < Geo.RAIL_W + 3.0:
			res.error = "Too close to the highway or the railway"
	if res.error != "":
		return res
	for r: Dictionary in roads.values():
		if not Geometry2D.intersect_polyline_with_polygon(r.pts, poly).is_empty():
			res.error = "A road runs through the area"
	for y: Dictionary in transport.all_bays():
		if not Geometry2D.intersect_polygons(transport.pad(y), poly).is_empty():
			res.error = "A loading bay lies in the area"
	for p: Dictionary in pylons.values():
		if Geometry2D.is_point_in_polygon(p.pos, poly):
			res.error = "A pylon stands in the area"
	for b: Building in buildings.values():
		if b.def.cat == "range":
			if res.id and not encloses(poly, b.poly()):
				res.error = "Would leave the %s outside" % b.def.name
		elif not Geometry2D.intersect_polygons(poly, b.poly(Defs.ZONE_CLEARANCE if b.def.cat == "people" or b.def_id == "hq" else 1.0)).is_empty():
			res.error = "Too close to the %s" % b.def.name
	if res.error != "":
		return res
	if res.area < Defs.ZONE_MIN:
		res.error = "Too small: at least %s m²" % Defs.commas(Defs.ZONE_MIN)
	elif res.area > float(permit_info().area):
		res.error = "Larger than your permit allows"
	elif not can_pay(res.cost):
		res.error = "Not enough money"
	return res


func set_zone(poly: PackedVector2Array) -> bool:
	var c := check_zone(poly)
	if c.error != "":
		return false
	spend(c.cost, "Construction")
	var id: int = c.id if c.id else _new_id()
	zones[id] = poly
	nav.dirty = true
	zone_changed.emit(id)
	return true


func remove_zone(id: int) -> void:
	for b: Building in zone_structs(id):
		demolish(b.id)
	zones.erase(id)
	nav.dirty = true
	zone_changed.emit(id)
