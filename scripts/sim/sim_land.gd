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
signal test_started
signal test_finished(result: Dictionary)
signal exploded(pos: Vector3, power: float)
signal event_fired(ev: Dictionary)
signal grown(stage: int)
signal orders_changed
signal models_changed
signal toast(kind: String, text: String)
signal sold(pos: Vector3, amount: float)

var buildings := {}   ## id -> Building
var pylons := {}      ## id -> {id, pos: Vector2}
var cables := {}      ## id -> {id, a, b}, ends are buildings or pylons
var roads := {}       ## id -> {id, pts: PackedVector2Array, kind: see Defs.ROADS, wheels, tracks: metres × weight a day, *_now: today}
var zones := {}       ## id -> PackedVector2Array, the corners of the proving ground
var next_id := 1
var nav := Nav.new(self)
var net := RoadNet.new()
var transport := Transport.new(self)   ## connections, vehicles and loading bays
var sections := Sections.new(self)

var sandbox := false
var money := 0.0
var ledger := {}
var permit := 0
var test := {}
const SUPPLY := 8            ## pallets on the lorry of a supplier
const LOAD_HEAVY := 9.0      ## seconds for a gun or a vehicle with the gantry crane
const LOAD_CRATES := 4.0     ## for each pallet that goes into a wagon
const GUN_REST := 70.0       ## a gun that has just come needs so long to its place under the crane
var gun_rest := 0.0
var _guns_were := 0
var train := {"state": "away", "x": 0.0, "t": 4.0, "cargo": {}}   ## see Trains
var trains := Trains.new(self)
var rail := RailNet.new(self)   ## the works railway the player lays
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
	return sandbox or Company.stage_of(id) <= int(get("stage"))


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


## The first building that does a kind of work, whatever its size.
func first_role(role: String) -> Building:
	for b: Building in buildings.values():
		if b.role == role:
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
	if def_id in Rails.AT_TRACK:
		var x := clampf(p.x, Geo.LAND.position.x + h.x + 8.0, Geo.LAND.end.x - h.x - 8.0)
		return Rails.beside(x, h, def_id != "rail_station")
	return [p.clamp(Geo.LAND.position + Vector2.ONE * 6.0, Geo.LAND.end - Vector2.ONE * 6.0), yaw]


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


## Distance to the closest road surface or the forest road, 0 on it.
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
func check_place(def_id: String, p: Vector2, yaw: float, instead := 0) -> String:
	var d: Dictionary = Defs.BUILDINGS[def_id]
	if d.has("limit") and count_def(def_id) >= int(d.limit):
		return "You can only have one"
	if def_id in Rails.HELPERS:
		var st: Building = call("first_of", "rail_station")
		if st == null:
			return "Needs the railway station"
		if st.pos.distance_to(p) > Rails.NEAR:
			return "Too far from the railway station"
	var b := probe(def_id, p, yaw)
	if d.get("rail_stop", false):
		var why := rail.check_stop(b)
		if why != "":
			return why
	elif rail.blocks(b):
		return "A railway track is in the way"
	var tight := b.poly(0.6)
	var corners := b.poly()
	for c in corners:
		if not Geo.inside(c):
			return "Outside your land"
	for o: Building in buildings.values():
		if o.pos.distance_to(p) < o.half.length() + b.half.length() + 1.0 and Building.overlap(tight, o.poly(0.6)):
			return "Too close to the %s" % o.def.name
	for y: Dictionary in transport.all_bays():
		if y.b != instead and buildings[y.b].pos.distance_to(p) < b.half.length() + 70.0 and Building.overlap(tight, transport.pad(y)):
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
			if Geo.is_rough(q):
				return _rough_reason(q)
		if zone_structs(zid).size() >= int(permit_info().slots):
			return "No structure slots left. Upgrade the permit"
	else:
		if zone_overlaps(corners):
			return "Reserved for the proving ground"
		for q in rim:
			if Geo.road_distance(q) < Geo.HIGHWAY_W + 2.0:
				return "Too close to the forest road"
			if Geo.is_cut_off(q):
				return "Behind the old railway no road gets there"
			if not def_id in Rails.AT_TRACK and Geo.rail_distance(q) < Geo.RAIL_W + 1.5:
				return _rail_reason()
			if Geo.is_rough(q):
				return _rough_reason(q)
	return "" if can_pay(d.cost) else "Not enough money"


func _rough_reason(p: Vector2) -> String:
	return "Must stand on land" if Geo.is_water(p) else "Not in a bog" if Geo.bog(p) > 0.3 else "The hill is too steep"


func _rail_reason() -> String:
	return "Too close to the railway" if count_def("rail_station") else "The old railway bed runs here"


func build(def_id: String, p: Vector2, yaw: float) -> Building:
	if check_place(def_id, p, yaw) != "":
		return null
	spend(Defs.BUILDINGS[def_id].cost, "Construction")
	var b := _place(def_id, p, yaw)
	set("wanted", int(get("wanted")) + b.slots())
	return b


func _place(def_id: String, p: Vector2, yaw: float) -> Building:
	var b := probe(def_id, p, yaw)
	b.id = _new_id()
	if b.def.has("recipes"):
		b.recipe = b.def.recipes[0]
	if b.role in ["truck_depot", "raw_yard"]:
		_fit_trucks(b)
	if b.role == "raw_yard":
		b.wait = 100000.0   # the first lorries are on the way at once
		b.import_kind = _scarce()
	b.sell = b.def.cat == "logistics"
	buildings[b.id] = b
	sections.enter(b)
	_changed()
	set("_links_due", true)
	building_added.emit(b)
	return b


## The material that somebody here needs and nobody buys yet.
func _scarce() -> String:
	for b: Building in buildings.values():
		if b.recipe != "":
			for k: String in b.rec.in:
				if k in Defs.RAW and not buildings.values().any(func(o: Building) -> bool: return o.role == "raw_yard" and o.import_kind == k):
					return k
	return "steel"


func _changed() -> void:
	_topology_dirty = true
	nav.dirty = true
	transport.dirty = true


func _fit_trucks(b: Building) -> void:
	var yard := b.role == "raw_yard"   # the lorries of its suppliers come from outside
	while b.trucks.size() < (b.level * int(b.def.get("suppliers", 1)) if yard else int(Defs.lorries(b.def, b.level).count)):
		b.trucks.append({"state": "away" if yard else "idle", "t": 0.0, "cargo": {}})


func refund_of(b: Building) -> float:
	return float(b.def.cost) * 0.5 * b.level


func demolish(id: int) -> void:
	var b: Building = buildings.get(id)
	if b == null or b.role == "hq":
		return
	earn(refund_of(b), "Construction")
	_gone(b)


func _gone(b: Building) -> void:
	var id := b.id
	transport.forget_building(id)
	rail.forget_building(id)
	call("_forget_pipes", id)
	for cid: int in cables.keys():
		if cables[cid].a == id or cables[cid].b == id:
			cables.erase(cid)
	if not test.is_empty() and (test.from == id or test.to == id):
		test = {}
		test_finished.emit({})
	buildings.erase(id)
	sections.leave(b)
	_changed()
	set("_links_due", true)
	building_removed.emit(b)
	power_changed.emit()


# =============================================================== transport ==
func has_outputs(b: Building) -> bool:
	return b.role in ["raw_yard", "warehouse"] or b.def.has("recipes")


func has_inputs(b: Building) -> bool:
	return b.def.has("recipes") or b.role in ["warehouse", "truck_depot", "rail_station"]


## Could this good ever come from this building?
func makes(b: Building, key: String) -> bool:
	if Defs.PRODUCTS.has(key) and Fleet.self_driving(key):
		return false
	if b.role == "raw_yard":
		return key == b.import_kind
	if b.role == "warehouse":
		return true
	return b.def.has("recipes") and key in b.def.recipes and (Defs.ITEMS.has(key) or unlock(key))


## Could this building ever need this good?
func wants(b: Building, key: String) -> bool:
	if b.role == "warehouse":
		return not (Defs.PRODUCTS.has(key) and Defs.PRODUCTS[key].ship != "light")
	if b.role in ["truck_depot", "rail_station"]:
		return Defs.PRODUCTS.has(key) and unlock(key) and Defs.PRODUCTS[key].ship in (["light"] if b.role == "truck_depot" else ["light", "heavy"])
	return b.def.has("recipes") and b.def.recipes.any(func(r: String) -> bool: return Defs.recipe(b.def, r).in.has(key) and (Defs.ITEMS.has(r) or unlock(r)))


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
	if not Geo.inside(p) or Geo.is_rough(p):
		return "Cannot stand here"
	if building_at(p, 1.2):
		return "Space is taken"
	if road_gap(p) < 0.8:
		return "A road is in the way"
	if Geo.rail_distance(p) < Geo.RAIL_W + 0.5:
		return _rail_reason()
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
		if b.role in ["truck_depot", "raw_yard"]:
			b.highway_path = net.way_out(b)
	if transport.dirty:
		transport.refresh()
	var adj := {}
	for c: Dictionary in cables.values():
		for p: Array in [[c.a, c.b], [c.b, c.a]]:
			if not adj.has(p[0]):
				adj[p[0]] = []
			adj[p[0]].append(p[1])
	for s: Building in buildings.values():   # generators and substations feed what stands around them
		if not (s.def.has("feeds") or s.role == "substation" and adj.has(s.id)):
			continue
		for b: Building in buildings.values():
			if b == s or not (takes_power(b) or b.def.has("feeds")) or s.distance(b.edge(s.pos)) > float(s.def.get("feeds", 60.0)):
				continue
			if not s.def.has("feeds") and adj.has(b.id):
				continue
			for q: Array in [[s.id, b.id], [b.id, s.id]]:
				if not adj.has(q[0]):
					adj[q[0]] = []
				adj[q[0]].append(q[1])
	call("_refresh_help")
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
const ROAD_BEND := 8.0     ## tightest radius of a road that the player draws, a lorry needs as much
const KINK := 0.35         ## radians: roads that meet at more than this keep their corner, less is smoothed
const OWN_BEND := 8.0      ## the same for the short roads that come with a connection
const MEET := 40.0         ## degrees between two roads of a junction, at least
const APART := 12.0        ## metres from one junction to the next, at least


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
	if not out.is_empty():   # no second junction right beside one that is there
		best = APART
		var at: Vector2 = out.pos
		for r: Dictionary in list.values():
			for e: int in [0, -1]:
				if r.pts[e].distance_to(at) < best and (r.id == out.id if out.id else Geo.road_distance(r.pts[e]) < 1.0):
					best = r.pts[e].distance_to(at)
					out = {"kind": "end", "pos": r.pts[e], "id": r.id, "s": 0.0}
	return out


## Works out a road without building it: joins its ends, rounds the corner where it continues another road, and cuts
## every road it crosses. Returns {error, line, kind, cost, blocker, pieces: lines of the new road, change: {id: lines}}.
func plan_road(pts: PackedVector2Array, free := false, kind := "gravel", bend := ROAD_BEND) -> Dictionary:
	var out := {"error": "", "line": pts, "kind": kind, "cost": 0.0, "blocker": null, "pieces": [], "change": {}, "rounded": []}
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
				var r := _round_join(line, e, spot.pos, now, bend)
				if r.has("error"):
					if not free:
						out.error = r.error
				elif not r.is_empty():
					line = r.line
					now[r.id].pts = r.other
					out.change[r.id] = [r.other]
					out.rounded.append(r.id)
	if Geo.length(line) < 4.0:
		out.error = "Too short"
	if out.error != "":
		out.line = line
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
					if h[2].distance_to(node) > 8.0 or not node in through:
						own.append(h[0])
						cuts[r.id] = cuts.get(r.id, []) + [h[1]]
				elif minf(h[1], lr - h[1]) < 8.0 and h[0] > APART and h[0] < l - APART and not node in through:
					through.append(node)
					if h[2].distance_to(node) > 0.05:
						line = _shift(line, Way.along(line, node), node)
					break
	for node in through:
		own.append(Way.along(line, node))
	var zs := []
	var box := Geo.bounds(line, 8.0)
	var u := maxf(Geo.road_u(box.end), 0.0)
	while u <= Geo.road_u(box.position):
		zs.append(Geo.road_point(u))
		u += 2.0
	var len_ := Geo.length(line)
	if zs.size() > 1:
		for h: Array in Way.hits(line, PackedVector2Array(zs)):
			if not ((joined[0] and h[0] < 3.0) or (joined[1] and h[0] > len_ - 3.0)):
				own.append(h[0])
	out.line = line
	out.cost = len_ * Defs.ROADS[kind].cost
	own.sort()
	if not free:
		_judge_road(out, now, own, cuts, bend)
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
	return _shift(line, 0.0 if e == 0 else Geo.length(line), to)


## Leads a line through a place nearby. The whole stretch before and behind it gives way, so there is no kink.
static func _shift(line: PackedVector2Array, at: float, to: Vector2) -> PackedVector2Array:
	var total := Geo.length(line)
	var move := to - Way.at(line, at)
	var out := Geo.resample(line, 2.0)
	var wide := sqrt(240.0 * move.length()) + 2.0   # the radius of this bend is about 40 m
	var s := 0.0
	var old := out.duplicate()
	var best := 0
	for i in out.size():
		if i > 0:
			s += old[i].distance_to(old[i - 1])
		var room := at if s < at else total - at
		var off := absf(s - at)
		if room < wide:   # too short for that: it turns as a whole
			out[i] += move * clampf(1.0 - off / maxf(room, 0.01), 0.0, 1.0)
		else:
			out[i] += move * (1.0 - smoothstep(0.0, wide, off))
		if out[i].distance_squared_to(to) < out[best].distance_squared_to(to):
			best = i
	if at <= 0.0:
		best = 0
	elif at >= total - 0.01:
		best = out.size() - 1
	out[best] = to
	return out


## A road that goes on from the end of another one at an angle: the corner becomes a curve shared by both.
## {} when there is nothing to round, {error} when the corner is too sharp for a road.
func _round_join(line: PackedVector2Array, e: int, node: Vector2, now: Dictionary, bend: float) -> Dictionary:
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
	if turn < 0.05:
		return {}
	if turn > KINK:   # a corner is a corner, exactly as it was drawn
		return {}
	var why := "No room for the curve, leave more distance"
	for r: float in [30.0, 24.0, 19.0, 15.0, 12.0, 8.0]:
		var t := maxf(r * tan(turn * 0.5), 2.0)
		if r < bend or t > Geo.length(mine) * 0.8 or t > Geo.length(other.pts) * 0.6:
			continue
		var a := Way.at(other.pts, t)
		var b := Way.at(mine, t)
		var c := node
		var x: Variant = Geometry2D.line_intersects_line(a, Way.dir(other.pts, t), b, Way.dir(mine, t))
		if x != null and x.distance_to(node) < t * 0.5:
			c = x
		var curve := Way.bend(a, c, b, 1.0)
		if Way.tightest(curve) < bend * 0.9:
			continue
		var near := building_near(curve, Geo.ROAD_W + 0.3)
		if near:
			why = "The %s leaves no room for the curve" % near.def.name
			continue
		var half := Geo.length(curve) * 0.5
		var his := Way.cut(other.pts, t, INF)
		var first := Way.flip(Way.cut(curve, 0.0, half))
		first.append_array(his.slice(1))
		var rest := Way.cut(curve, half, INF)
		rest.append_array(Way.cut(mine, t, INF).slice(1))
		return {"id": other.id, "other": Way.flip(first) if other.flip else first, "line": rest if e == 0 else Way.flip(rest)}
	return {"error": why}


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
func _judge_road(plan: Dictionary, now: Dictionary, own: Array, cuts: Dictionary, bend: float) -> void:
	var line := Geo.resample(plan.line, 3.0)
	for p in line:
		if not Geo.inside(p, 8.0):
			plan.error = "Outside your land"
		elif Geo.is_cut_off(p):
			plan.error = "No road leads over the railway"
		elif Geo.shore(p) < 12.0:
			plan.error = "Too close to the water"
		elif Geo.hill(p) < Geo.ROAD_W + 1.0:
			plan.error = "The hill is too steep"
		elif Geo.bog(p) > 0.3:
			plan.error = "Not through a bog"
		elif Geo.rail_distance(p) < Geo.RAIL_W + Geo.ROAD_W:
			plan.error = _rail_reason()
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
				plan.error = "Too close along another road" if id else "Too close along the forest road"
				return
	var tight := Way.tightest(plan.line)
	if tight < bend * 0.92:
		plan.error = "The bend is too tight, %d m of radius and at least %d" % [floori(tight), roundi(bend)]
		return
	plan.error = _judge_meeting(plan.line, now, own, cuts)
	if plan.error != "":
		return
	if not can_pay(plan.cost):
		plan.error = "Not enough money"


## Roads that meet have to do so at an open angle and not right beside another junction.
func _judge_meeting(line: PackedVector2Array, now: Dictionary, own: Array, cuts: Dictionary) -> String:
	var total := Geo.length(line)
	var last := -INF
	for s: float in [0.0] + own + [total]:
		var p := Way.at(line, s)
		var mine := []
		if s > SCRAP:
			mine.append(Way.at(line, maxf(s - 9.0, 0.0)) - p)
		if s < total - SCRAP:
			mine.append(Way.at(line, minf(s + 9.0, total)) - p)
		var theirs := []
		for r: Dictionary in now.values():
			if not Geo.bounds(r.pts, 1.5).has_point(p) or Geo.distance_to_line(p, r.pts) > 1.2:
				continue
			var at := Way.along(r.pts, p)
			var all := Geo.length(r.pts)
			if at > SCRAP:
				theirs.append(Way.at(r.pts, maxf(at - 9.0, 0.0)) - p)
			if at < all - SCRAP:
				theirs.append(Way.at(r.pts, minf(at + 9.0, all)) - p)
		if Geo.road_distance(p) < 1.2:
			for u: float in ([9.0] if Geo.road_u(p) < 3.0 else [-9.0, 9.0]):
				theirs.append(Geo.road_point(Geo.road_u(p) + u) - p)
		for u: Vector2 in mine:
			for v: Vector2 in theirs:
				var a := rad_to_deg(absf(u.angle_to(v)))
				if a < MEET:
					return "Roads must meet at %d° or more, this is %d°" % [roundi(MEET), floori(a)]
		if not theirs.is_empty():
			if s - last < APART - 0.5:
				return "Too close to another junction"
			last = s
	for id: int in cuts:
		var all := Geo.length(now[id].pts)
		var from := 0.0
		for s: float in cuts[id] + [all]:
			if s - from > SCRAP and s - from < APART - 0.5 and all - APART > 0.0:
				return "Too close to another junction"
			from = s
	return ""


## Can a road run along these points?
func check_road(pts: PackedVector2Array) -> String:
	return plan_road(pts).error


## Returns the id of the first new piece, 0 when the road is not possible.
func build_road(pts: PackedVector2Array, kind := "gravel") -> int:
	var plan := plan_road(pts, false, kind)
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
			roads[k] = roads[id].duplicate()
			roads[k].merge({"id": k, "pts": parts[i]}, true)
	var first := 0
	for p: PackedVector2Array in plan.pieces:
		var k := _new_id()
		roads[k] = {"id": k, "pts": p, "kind": plan.kind}
		if first == 0:
			first = k
	return first


## Puts the roads back to an earlier state and returns the money.
func undo_road(before: Dictionary, cost: float) -> void:
	earn(cost, "Construction")
	var lines := []
	for id: int in roads:
		if not before.has(id) or before[id].pts != roads[id].pts or before[id].get("kind") != roads[id].get("kind"):
			lines.append(roads[id].pts)
	roads = before
	_roads_moved(lines, false)


## Joins and cuts roads that were saved as loose lines by older versions.
func _weave_roads() -> void:
	var old := roads.values()
	roads = {}
	for r: Dictionary in old:
		var plan := plan_road(r.pts, true, "asphalt")
		if plan.error == "":
			_lay(plan)


func remove_road(id: int) -> void:
	var r: Dictionary = roads.get(id, {})
	if r.is_empty():
		return
	earn(road_worth(r), "Construction")
	roads.erase(id)
	_roads_moved([r.pts], false)


## What comes back for a road.
func road_worth(r: Dictionary) -> float:
	return Geo.length(r.pts) * float(Defs.ROADS[r.kind].cost) * 0.5


func road_open(kind: String) -> bool:
	return Defs.ROADS[kind].needs == "" or unlock(Defs.ROADS[kind].needs)


## Repairs a day with the traffic of the last days, if the road had this surface.
func road_upkeep(r: Dictionary, kind: String) -> float:
	return float(r.get("wheels", 0.0)) * Defs.ROADS[kind].wheels + float(r.get("tracks", 0.0)) * Defs.ROADS[kind].tracks


## A new surface for the price of the new one less what the old one is worth. Below 0 money comes back.
func repave_cost(id: int, kind: String) -> float:
	return Geo.length(roads[id].pts) * float(Defs.ROADS[kind].cost) - road_worth(roads[id])


func check_repave(id: int, kind: String) -> String:
	if roads[id].kind == kind:
		return "%s already" % Defs.ROADS[kind].name
	if not road_open(kind):
		return "Not available yet"
	return "" if can_pay(repave_cost(id, kind)) else "Not enough money"


func repave(id: int, kind: String) -> bool:
	if check_repave(id, kind) != "":
		return false
	spend(repave_cost(id, kind), "Construction")
	roads[id].kind = kind
	_roads_moved([roads[id].pts], true)
	return true


## lines: the roads that are new, or that are gone.
func _roads_moved(lines: Array, added: bool) -> void:
	_changed()
	set("_links_due", true)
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
	var want := h.y + Transport.setback(def_id)
	var hq := RoadNet.highway_at(p)
	if hq.distance_to(p) - Geo.HIGHWAY_W + Geo.ROAD_W < best:
		best = hq.distance_to(p)
		at = hq
		line = PackedVector2Array([RoadNet.highway_on(hq, -8.0), hq, RoadNet.highway_on(hq, 8.0)])
		want += Geo.HIGHWAY_W - Geo.ROAD_W
	if best > want + 4.0:
		return []
	# the middle lines of all roads around, with their half width
	var near := []
	var box := Rect2(at, Vector2.ZERO).grow(h.length() * 2.0 + 40.0)
	for r: Dictionary in roads.values():
		for q: Vector2 in r.pts:
			if box.has_point(q):
				near.append([q, Geo.ROAD_W + 1.2])
	for i in range(-20, 21):
		var q := RoadNet.highway_on(at, i * 4.0)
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
		if not Geo.inside(p):
			res.error = "Outside your land"
		elif Geo.is_water(p):
			res.error = "Not over the water"
		elif Geo.hill(p) < 1.0:
			res.error = "Not on a hill"
		elif Geo.road_distance(p) < Geo.HIGHWAY_W + 3.0 or Geo.rail_distance(p) < Geo.RAIL_W + 3.0:
			res.error = "Too close to the forest road or the railway"
		elif Geo.is_cut_off(p):
			res.error = "Behind the old railway no road gets there"
	if Geometry2D.is_point_in_polygon(Geo.LAKE, poly):
		res.error = "Not around the lake"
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
		elif not Geometry2D.intersect_polygons(poly, b.poly(Defs.ZONE_CLEARANCE if b.def.cat == "people" or b.role == "hq" else 1.0)).is_empty():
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
