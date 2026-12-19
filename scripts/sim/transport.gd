class_name Transport
extends RefCounted
## Goods move between buildings on wheels. A connection joins two buildings, has its own loading bays at both and its
## own vehicles. The vehicles load, drive, unload and come back, and bring goods back when there are any.
## Also drives the lorries of the depots and the armour on its way to the station.

signal route_added(r: Dictionary)
signal route_removed(id: int)
signal route_changed(r: Dictionary)
signal bays_changed
signal rig_removed(id: int)

const HOME := 120.0            ## a vehicle that could not move for so long is taken home
const GOOD_PLACES := 20
const SETBACK := 13.0          ## middle of the road to the wall, with room for bays


## The same for one kind of building: small ones stand close to the street.
static func setback(def_id: String) -> float:
	var d: Dictionary = Defs.BUILDINGS[def_id]
	if not d.cat in ["production", "logistics"]:
		return Geo.ROAD_W + (2.2 if d.get("flat", false) else 4.0)
	var role := Company.role_of(def_id)
	if d.get("flat", false):
		return 12.4 if role in ["raw_yard", "truck_depot"] else 9.2
	return SETBACK + (1.5 if role == "truck_depot" else 0.0)


const GATES := ["vehicle_assembly", "rail_station"]

var routes := {}               ## id -> {id, a, b, type, bays: [[bay], [bay]], error, sent, flow, day}
var traffic := Traffic.new()
var lanes: Lanes
var stalls := {}               ## depot id -> bays of its lorries
var gates := {}                ## hall or station id -> the gate for armour
var dirty := true
var _ref: WeakRef
var _legs := {}
var _trips := {}
var _spots := []
var _tick := 0
var _ready_list := []          ## ways that still have to be worked out ahead, see prepare()
var _ready_at := 0
var _unready := true


func _init(s: RefCounted) -> void:
	_ref = weakref(s)
	lanes = Lanes.new(s)


func _sim() -> Sim:
	return _ref.get_ref()


# ==================================================================== bays ==
## Sides of a building that vehicles can use, the best first.
static func sides(def_id: String) -> Array:
	match def_id:
		"rail_station":
			return [3, 0, 2]
	if Defs.BUILDINGS[def_id].get("rail_stop", false):
		return [3, 0, 2]   # its back is to the track
	return [3, 0, 2, 1]


static func slot_of(type: String) -> float:
	return float(Fleet.spec(type).slot)


## Stretches of a side that are taken: [from, to].
func _used(b: int, side: int, skip := 0, with_gate := true) -> Array:
	var list: Array = stalls.get(b, []).duplicate()
	for r: Dictionary in routes.values():
		if r.id != skip:
			list.append_array(r.bays[0])
			list.append_array(r.bays[1])
	var out := []
	for y: Dictionary in list:
		if y.b == b and y.side == side:
			out.append([y.x - slot_of(y.type) * 0.5, y.x + slot_of(y.type) * 0.5])
	for y: Dictionary in (gates.get(b, []) if with_gate else []):
		if y.side == side:
			out.append(Assembly.strip(_sim().buildings[b], side, y.x))
	return out


## The ground of a bay from the wall to the edge of the road.
func pad(y: Dictionary) -> PackedVector2Array:
	var w := Lanes.wall(_sim().buildings[y.b], y.side, y.x)
	var n: Vector2 = w[1]
	var t := Vector2(-n.y, n.x) * slot_of(y.type) * 0.5
	var far := n * (float(y.depth) - Geo.ROAD_W)
	return PackedVector2Array([w[0] - t, w[0] + t, w[0] + t + far, w[0] - t + far])


func all_bays(skip := 0) -> Array:
	var out := []
	for r: Dictionary in routes.values():
		if r.id != skip:
			out.append_array(r.bays[0])
			out.append_array(r.bays[1])
	for l: Array in stalls.values() + gates.values():
		out.append_array(l)
	return out


func _bay(b: Building, side: int, x: float, type: String) -> Dictionary:
	var m := lanes.mouth(b, side, x, type)
	if m.is_empty():
		return {}
	var y := {"b": b.id, "side": side, "x": x, "type": type}
	y.merge(m)
	return y


## Nothing may stand between the wall and the road.
func _is_clear(y: Dictionary, others: Array) -> bool:
	var sim := _sim()
	var p := pad(y)
	var mid := (p[0] + p[2]) * 0.5
	for o: Building in sim.buildings.values():
		if o.id != y.b and o.pos.distance_to(mid) < o.half.length() + 20.0 and Building.overlap(p, o.poly()):
			return false
	for q: Dictionary in sim.pylons.values():
		if q.pos.distance_to(mid) < 22.0 and (Geometry2D.is_point_in_polygon(q.pos, p) or Geo.distance_to_line(q.pos, p) < 0.9):
			return false
	for c: Vector2 in p:
		if Geo.is_rough(c, 1.0) or sim.zone_at(c) or Geo.rail_distance(c) < Geo.RAIL_W:
			return false
	for o: Dictionary in others:
		if (o.b != y.b or o.side != y.side) and sim.buildings[o.b].pos.distance_to(mid) < 70.0 and Building.overlap(p, pad(o)):
			return false
	return true


## Free places for a bay, the best first. near: the direction the goods go to or come from.
func places(b: Building, type: String, near: Vector2, skip := 0, only := [], other: Building = null) -> Array:
	var out := []
	var w := slot_of(type)
	var others := all_bays(skip)
	if type == "armour":   # tanks leave through the gate of the hall, and the station has one for them
		for d: Array in (Assembly.doors(b.def_id) if b.def_id in Assembly.HOMES else []):
			var need := Assembly.strip(b, d[0], d[1])
			if _used(b.id, d[0], skip, false).any(func(u: Array) -> bool: return need[1] > u[0] + 0.01 and need[0] < u[1] - 0.01):
				continue
			var y := _bay(b, d[0], d[1], type)
			if not y.is_empty() and _is_clear(y, others):
				y.cost = float(out.size())
				out.append(y)
		return out
	for side: int in (only if not only.is_empty() else sides(b.def_id)):
		var room := Lanes.width(b, side) * 0.5 - w * 0.5 - 0.4
		if room < 0.0:
			continue
		var used := _used(b.id, side, skip)
		var xs := []
		var n := maxi(1, ceili(room * 2.0 / 1.6))
		for i in n + 1:
			xs.append(-room + room * 2.0 * i / n)
		var homes := _homes(b, type, other)
		for u: Array in used:   # right beside the next one, so that no gap is wasted
			xs.append_array([u[0] - w * 0.5, u[1] + w * 0.5])
		for x: float in xs:
			if absf(x) > room + 0.01 or used.any(func(u: Array) -> bool: return x + w * 0.5 > u[0] + 0.01 and x - w * 0.5 < u[1] - 0.01):
				continue
			var y := _bay(b, side, x, type)
			if y.is_empty() or not _is_clear(y, others):
				continue
			y.cost = (0.0 if side == 3 else 30.0) + y.pos.distance_to(near) * 0.25 + absf(y.depth - setback(b.def_id)) * 1.5
			if not homes.is_empty():   # at the gate that is nearest to where the goods lie
				var at := (Lanes.wall(b, side, x)[0] as Vector2) - b.pos
				at = at.rotated(b.yaw)
				y.cost += homes.reduce(func(m: float, h: Vector2) -> float: return minf(m, h.distance_to(at)), INF) * 0.7
			if not used.is_empty():   # bays stand side by side
				var gap := INF
				for u: Array in used:
					gap = minf(gap, minf(absf(x - w * 0.5 - u[1]), absf(x + w * 0.5 - u[0])))
				y.cost += minf(gap, 6.0)
			out.append(y)
	out.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.cost < q.cost)
	return _with_ways(b, out, skip, other)


## Where the goods lie in a plant that come from or go to another building, in its own frame. Empty when it does not matter.
func _homes(b: Building, type: String, other: Building) -> Array:
	if other == null or not b.def.has("recipes"):
		return []
	var plain := func(k: String) -> bool: return Fleet.can_carry(type, k)
	var roles := []
	if cargo(other, b).any(plain):
		roles.append("in")
	if cargo(b, other).any(plain):
		roles.append("out")
	return HallFloor.halls().get(b.def_id, []).filter(func(e: Dictionary) -> bool: return e.k == "slot" and e.r in roles).map(func(e: Dictionary) -> Vector2: return Vector2(e.p[0], e.p[2]))


## Only the ones from which the goods find a way into the house, round everything that stands in there.
func _with_ways(b: Building, list: Array, skip: int, other: Building) -> Array:
	if not HallFloor.useful(b.def_id) or list.is_empty():
		return list
	var ways := BayWays.live(_sim(), b, skip)
	var out := []
	for y: Dictionary in list:
		if ways.has_room(_sim(), y, other):
			out.append(y)
			if out.size() >= GOOD_PLACES:
				break
	if out.size() < (1 if _quick else 3):   # perhaps when the others move a little
		var tries := 0
		for y: Dictionary in list:
			if not y in out and tries < 16:
				tries += 1
				if ways.could_have(_sim(), y, other):
					out.append(y)
					if out.size() >= 3 or _quick:
						break
	return out


## How far from the mouth of a bay a vehicle sweeps the road when it goes in or out.
static func _reach(type: String) -> float:
	var s := Fleet.spec(type)
	match s.style:
		"nose":
			return s.turn + 0.8 + s.rear + 1.8
		"through":
			return s.slot * 0.5 + 4.5 + 1.0
	return s.turn + 1.4 + s.front + 1.2


## Where vehicles must not stop: junctions and the mouths of all bays.
func _keep_clear() -> Array:
	if _spots.is_empty():
		_spots = lanes.spots.duplicate()
		for y: Dictionary in all_bays():
			_spots.append([y.pos, _reach(y.type), true])
	return _spots


func _bays_moved() -> void:
	_spots = []
	_unready = true
	for l: Array in _legs.values():
		if not l.is_empty():
			l[0].guarded = false
	for r: Rig in traffic.rigs.values():
		if r.state == "drive" and r.leg:
			r.leg.guard(_keep_clear())
	bays_changed.emit()


## The way from bay to bay: [parts, face at the end], empty when there is none.
func _trip(type: String, from: Dictionary, to: Dictionary, face: int) -> Array:
	var k := _name(type, from, to, face)
	if not _trips.has(k):
		_trips[k] = lanes.trip(type, from, to, face)
	return _trips[k]


static func _name(type: String, from: Dictionary, to: Dictionary, face: int) -> String:
	return "%s %d %d %.2f %d %d %.2f %d" % [type, from.get("b", 0), from.get("side", 0), from.get("x", 0.0), to.get("b", 0), to.get("side", 0), to.get("x", 0.0), face]


## The same, ready to be driven: [leg, face at the end].
func _leg(type: String, from: Dictionary, to: Dictionary, face: int) -> Array:
	var k := _name(type, from, to, face)
	if not _legs.has(k):
		var t := _trip(type, from, to, face)
		_legs[k] = [] if t.is_empty() else [Leg.make(type, t[0]), t[1]]
	var l: Array = _legs[k]
	if not l.is_empty() and not l[0].guarded:
		l[0].guard(_keep_clear())
	return l


## Works out the ways of all connections before anybody drives them, for so many microseconds at a time, or a vehicle
## that sets out on a new one would hold up the picture. It changes nothing in the simulation. True when all is done.
func prepare(usec: int) -> bool:
	var t0 := Time.get_ticks_usec()
	if _unready:
		_unready = false
		_ready_at = 0
		_ready_list = []
		for r: Dictionary in routes.values():
			for e in 2:
				for y: Dictionary in r.bays[e]:
					for q: Dictionary in r.bays[1 - e]:
						for face: int in ([1, -1] if r.type == "tugger" else [1]):
							_ready_list.append([r.type, y, q, face])
		for l: Array in stalls.values():
			for y: Dictionary in l:
				_ready_list.append(["lorry", y, {"out": true}, 1])
				_ready_list.append(["lorry", {"out": true}, y, 1])
	while not _ready_list.is_empty():
		var k: Array = _ready_list[-1]
		var l := _leg(k[0], k[1], k[2], k[3])
		while not l.is_empty() and _ready_at < l[0].count():
			if Time.get_ticks_usec() - t0 > usec:
				return false
			l[0].cells(_ready_at)
			_ready_at = _ready_at + 2
		_ready_list.pop_back()
		_ready_at = 0
		if Time.get_ticks_usec() - t0 > usec:
			return _ready_list.is_empty()
	return true


# ============================================================= connections ==
func of_building(id: int) -> Array:
	return routes.values().filter(func(r: Dictionary) -> bool: return r.a == id or r.b == id)


func between(a: int, b: int) -> Dictionary:
	for r: Dictionary in routes.values():
		if (r.a == a and r.b == b) or (r.a == b and r.b == a):
			return r
	return {}


func rigs_of(route: int) -> Array[Rig]:
	var out: Array[Rig] = []
	for r: Rig in traffic.rigs.values():
		if r.route == route:
			out.append(r)
	return out


## The kinds of goods a building could send to another one, whether they are there now or not.
func cargo(a: Building, b: Building) -> Array:
	var sim := _sim()
	return (Defs.ITEMS.keys() + Defs.PRODUCT_ORDER).filter(func(k: String) -> bool: return sim.makes(a, k) and sim.wants(b, k))


## The vehicle that suits what has to be carried and how far.
func advise(a: Building, b: Building) -> String:
	var heavy := false
	var gun := false
	for k: String in cargo(a, b):
		var l: Dictionary = Fleet.LOADS.get(k, {})
		heavy = heavy or l.get("heavy", false)
		gun = gun or l.get("gun", false)
	if gun and a.role != "warehouse":
		return "truck"
	var far := a.pos.distance_to(b.pos)
	if heavy:
		return "diesel" if far < 170.0 else "truck"
	if a.role == "raw_yard":
		return "diesel"
	if far < 110.0:
		return "electric"
	return "diesel" if far < 150.0 else "tugger"   # a train needs a long wall


## Vehicles worth trying for a connection: the best one, then smaller ones that need less room.
func candidates(a: Building, b: Building) -> Array:
	var goods := cargo(a, b)
	var out := [advise(a, b)]
	for all: bool in [true, false]:
		for type: String in Fleet.ORDER:
			var lifts := goods.filter(func(k: String) -> bool: return Fleet.can_carry(type, k)).size()
			if lifts == goods.size() or (not all and lifts > 0):
				if not type in out and slot_of(type) < slot_of(out[0]):
					out.append(type)
				break
	return out


## Works out a connection without building it: {error, type, cost, roads: plans, line, pads}.
func plan(a: Building, b: Building, type := "") -> Dictionary:
	var sim := _sim()
	var out := {"error": "", "type": type, "cost": 0.0, "roads": [], "line": PackedVector2Array(), "pads": []}
	if a == b:
		out.error = "Pick a different building"
	elif not sim.has_outputs(a):
		out.error = "%s does not send anything" % a.def.name
	elif not sim.has_inputs(b):
		out.error = "%s does not receive anything" % b.def.name
	elif not between(a.id, b.id).is_empty():
		out.error = "Already connected"
	if out.error != "":
		return out
	var goods := cargo(a, b)
	var rolls: bool = a.role == "vehicle_assembly" and b.role == "rail_station"
	if goods.is_empty() and not rolls:
		out.error = "%s has no use for what comes from the %s" % [b.def.name, a.def.name]
		return out
	if type == "":   # the best one, or one that needs less room
		var can := {"error": ""}
		for k: String in candidates(a, b):
			var p := plan(a, b, k)
			if p.error in ["", "Not enough money"] or rolls:
				return p
			if can.error == "":
				can = p
		return can
	out.type = "armour" if rolls else type
	if not rolls and not goods.any(func(k: String) -> bool: return Fleet.can_carry(type, k)):
		out.error = "%s: these goods are too heavy for it" % Fleet.TYPES[type].name
		return out
	if sim._topology_dirty:
		sim._refresh_topology()
	out.cost = 0.0 if rolls else float(Fleet.TYPES[type].cost)
	var pair := _pair(a, b, out.type)
	if pair.is_empty():   # somebody has to build a road first
		var was := sim.roads
		var id := sim.next_id
		sim.roads = was.duplicate(true)
		for step in 3:
			var r := _missing_road(a, b, out.type)
			if r.is_empty():
				break
			out.roads.append(r)
			out.cost += r.cost
			sim._lay(r)
			_look_again()
			pair = _pair(a, b, out.type)
			if not pair.is_empty():
				break
		if pair.is_empty():
			out.roads = []
			var lack: Building = a if places(a, out.type, b.pos, 0, [], b).is_empty() else (b if places(b, out.type, a.pos, 0, [], a).is_empty() else null)
			out.error = "No way between them. Build a road past both buildings"
			if lack:
				out.error = "No room for a loading bay. Build a road past the %s, about 10 m from the wall" % lack.def.name
		sim.roads = was
		sim.next_id = id
		_look_again()
	if out.error == "" and rolls and out.roads.is_empty():
		out.error = "Vehicles drive to the station by themselves"
	if out.error != "":
		return out
	for p: Dictionary in pair[2]:
		out.line.append_array(p.line)
	out.pads = [pair[3], pair[4]]
	if not sim.can_pay(out.cost):
		out.error = "Not enough money"
	return out


func _look_again() -> void:
	var sim := _sim()
	sim.net.rebuild(sim.roads, sim.buildings.values())
	lanes.rebuild(sim.net, sim.roads)
	sim.nav.dirty = true
	_legs = {}
	_trips = {}
	_unready = true


## Two bays with a way there and back: [bay, bay, line of the way, pad, pad], empty when there is none.
func _pair(a: Building, b: Building, type: String, skip := 0) -> Array:
	var only := [3, 0, 2] if type == "armour" else []
	var pa := places(a, type, b.pos, skip, only, b)
	var pb := places(b, type, a.pos, skip, only, a)
	if pa.is_empty() or pb.is_empty():
		return []
	var tries := 0
	for sum in 12:
		for i in sum + 1:
			var x := i * 2
			var z := (sum - i) * 2
			if x >= pa.size() or z >= pb.size():
				continue
			tries += 1
			if tries > 40:
				return []
			var go := _trip(type, pa[x], pb[z], 1)
			if go.is_empty():
				continue
			if type != "armour" and not _joins(type, pa[x], pb[z]):
				continue
			return [pa[x], pb[z], go[0], pad(pa[x]), pad(pb[z])]
	return []


## The road that brings two buildings closer to being connected: past the front of one of them, or between their roads.
func _missing_road(a: Building, b: Building, type: String) -> Dictionary:
	for e: Array in [[a, b], [b, a]]:
		if places(e[0], type, e[1].pos, 0, [], e[1]).is_empty():
			return _access(e[0], e[1].pos, type)
	# both stand at a road, but the roads do not meet
	var group := _connected(places(a, type, b.pos, 0, [], b)[0].seg)
	if places(b, type, a.pos, 0, [], a)[0].seg in group:
		return {}
	var best := []
	for id: int in group:
		for o: int in lanes.segs:
			if o in group:
				continue
			for p: Vector2 in Geo.resample(lanes.segs[id].pts, 12.0):
				var q := Geo.closest_on_line(p, lanes.segs[o].pts)
				if Geo.inside(q) and (best.is_empty() or p.distance_to(q) < best[0]):
					best = [p.distance_to(q), p, q]
	if best.is_empty():
		return {}
	return _road_between(PackedVector2Array(), best[1], best[2])


func _connected(seg: int) -> Array:
	var out := [seg]
	var q := [seg]
	while not q.is_empty():
		for n: int in lanes.segs[q.pop_back()].nodes:
			for e: Array in lanes.at_node(n):
				if not e[0] in out:
					out.append(e[0])
					q.append(e[0])
	return out


## Plans a road that begins with stub and ends at a place on another road. into: direction of arrival, when it matters.
## A single smooth curve if there is room for it, otherwise a way around what stands there.
func _road_between(stub: PackedVector2Array, from: Vector2, to: Vector2, into := Vector2.ZERO) -> Dictionary:
	var sim := _sim()
	var far := from.distance_to(to)
	if not stub.is_empty():
		var u := (stub[-1] - stub[0]).normalized()
		var s := stub[-1]
		var v := into if into != Vector2.ZERO else (to - s).normalized()
		for k: float in [0.4, 0.6]:
			var line := PackedVector2Array([stub[0]])
			var h := s.distance_to(to) * k
			for i in 25:
				line.append(s.bezier_interpolate(s + u * h, to - v * h, to, i / 24.0))
			if Way.tightest(line) > 11.0:
				var p := sim.plan_road(line, false, "gravel", SimLand.OWN_BEND)
				if p.error in ["", "Not enough money"]:
					return p
	var way := sim.nav.route(from, to, Nav.ROAD)
	if way.is_empty() or Geo.length(way) > far * 2.5 + 60.0:
		return {}
	var p := sim.plan_road(sim.nav.rounded(stub + way, Nav.ROAD, 22.0), false, "gravel", SimLand.OWN_BEND)
	return p if p.error in ["", "Not enough money"] else {}


## A road past the loading side of a building that joins another road, so that the way to a place is short.
func _access(b: Building, toward: Vector2, type: String) -> Dictionary:
	var sim := _sim()
	var tries := []   # [guessed cost, stub, end, goal]
	for side: int in sides(b.def_id):
		var l := minf(Lanes.width(b, side) * 0.5, 30.0)
		var w := Lanes.wall(b, side, 0.0)
		var n: Vector2 = w[1]
		var t := Vector2(-n.y, n.x)
		for far: float in [SETBACK, SETBACK + 3.5]:
			for k: Vector2 in [Vector2(14.0 if type == "truck" else 9.0, 2.0), Vector2(14.0 if type == "truck" else 4.0, -l * 0.6), Vector2(4.0, 2.0)]:
				for dir: float in [1.0, -1.0]:
					var mid: Vector2 = w[0] + n * far
					var stub := PackedVector2Array([mid - t * dir * (l + k.x), mid + t * dir * (l + k.y)])
					var end := stub[1] + t * dir * 8.0
					if not Geo.inside(stub[0], -6.0) or not sim.nav.is_free(end, Nav.ROAD):
						continue
					for id: int in lanes.segs:
						var pts: PackedVector2Array = lanes.segs[id].pts
						var mid_ := Geo.closest_on_line(end, pts)
						for g: Array in [[mid_, Vector2.ZERO], [pts[0], Way.dir(pts, 0.6)], [pts[-1], -Way.dir(pts, INF)]]:
							var q: Vector2 = g[0]
							if not Geo.inside(q) or (g[1] == Vector2.ZERO and minf(q.distance_to(pts[0]), q.distance_to(pts[-1])) < SimLand.APART):
								continue
							var back := maxf(0.0, -(q - end).normalized().dot(t * dir)) * 40.0   # the road would have to turn round
							tries.append([(q.distance_to(end) + back + stub[0].distance_to(stub[1])) * Defs.ROADS.gravel.cost + q.distance_to(toward) * 60.0
								+ (0.0 if side == 3 else 2500.0) + (0.0 if k.x > 4.0 else 400.0) + (0.0 if k.y > 0.0 else 600.0) + (far - SETBACK) * 80.0, stub, end, q, g[1]])
	tries.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var best := {}
	var low := INF
	for i in mini(tries.size(), 36):
		var x: Array = tries[i]
		if x[0] > low:
			break
		var p := _road_between(x[1], x[2], x[3], x[4])
		if p.is_empty():
			continue
		var real: float = p.cost + x[3].distance_to(toward) * 60.0
		if real < low:
			low = real
			best = p
	return best


## Builds what plan() worked out. Returns the connection, or {} when it was not possible.
func join(a: Building, b: Building, type := "") -> Dictionary:
	var sim := _sim()
	var p := plan(a, b, type)
	if p.error != "":
		return {}
	for r: Dictionary in p.roads:
		sim.spend(r.cost, "Construction")
		sim._lay(r)
		sim._roads_moved([r.line], true)
	if not p.roads.is_empty():
		sim._refresh_topology()
	if p.type == "armour":
		return {"id": 0}
	var pair := _pair(a, b, p.type)
	if pair.is_empty():
		return {}
	var r := {"id": sim._new_id(), "a": a.id, "b": b.id, "type": p.type, "bays": [[pair[0]], [pair[1]]], "error": "", "sent": 0, "flow": 0.0, "day": 0}
	routes[r.id] = r
	_bays_moved()
	sim.nav.dirty = true
	route_added.emit(r)
	buy(r.id)
	return r


## Why another vehicle cannot be bought, empty when it can.
func check_buy(id: int) -> String:
	var r: Dictionary = routes[id]
	var n := rigs_of(id).size()
	if r.error != "":
		return r.error
	if n >= Fleet.MOST:
		return "%d vehicles are the most for one connection" % Fleet.MOST
	if not _sim().can_pay(Fleet.TYPES[r.type].cost):
		return "Not enough money"
	if n >= r.bays[0].size() + r.bays[1].size() - 1 and _another_bay(r).is_empty():
		return "No room for another loading bay"
	return ""


## One bay more than vehicles: somebody can always drive on. Returns [end, bay].
func _another_bay(r: Dictionary) -> Array:
	var sim := _sim()
	var ends_ := [[0, r.a, r.b], [1, r.b, r.a]]
	if r.bays[0].size() > r.bays[1].size():
		ends_.reverse()
	for e: Array in ends_:
		var other: Array = r.bays[1 - e[0]]
		for y: Dictionary in places(sim.buildings[e[1]], r.type, sim.buildings[e[2]].pos, 0, [], sim.buildings[e[2]]):
			if other.all(func(o: Dictionary) -> bool: return _joins(r.type, y, o)) and _apart(r, e[0], y):
				return [e[0], y]
	return []


## Can vehicles drive into this new bay and the ones beside it while somebody stands in the next one? Two vehicles of
## one connection would otherwise wait for each other for ever.
func _apart(r: Dictionary, e: int, y: Dictionary) -> bool:
	var new := [r.type, y, r.bays[1 - e]]
	for o: Dictionary in routes.values():
		for k in 2:
			for q: Dictionary in o.bays[k]:
				if q.b != y.b or q == y:
					continue
				var old := [o.type, q, o.bays[1 - k]]
				if _sweeps(new, old) or _sweeps(old, new):
					return false
	return true


## Does a vehicle on its way into or out of the first bay touch one that stands in the second? [type, bay, bays it goes to]
func _sweeps(a: Array, b: Array) -> bool:
	var still := _leg(b[0], b[1], b[2][0], 1)
	if still.is_empty():
		return false
	var there: PackedVector3Array = still[0].discs(0)
	for to: Dictionary in a[2]:
		for l: Array in [_leg(a[0], a[1], to, 1), _leg(a[0], to, a[1], 1)]:
			if l.is_empty():
				continue
			var leg: Leg = l[0]
			for i in leg.count():
				if leg.pos[i].distance_squared_to(Vector2(there[0].x, there[0].y)) > 625.0:
					continue
				for p in leg.discs(i):
					for q in there:
						var d := p.z + q.z + Traffic.GAP
						if (p.x - q.x) * (p.x - q.x) + (p.y - q.y) * (p.y - q.y) < d * d:
							return true
	return false


## On a long way the next one should not have to wait until the bay at the other end is free again.
func _spare_bay(r: Dictionary) -> void:
	var n := rigs_of(r.id).size() + 1
	var e := 0 if r.bays[0].size() < r.bays[1].size() else 1
	if r.bays[e].size() >= mini(n, 3) or slot_of(r.type) > 5.5:
		return
	var go := _trip(r.type, r.bays[0][0], r.bays[1][0], 1)
	var far := 0.0
	for p: Dictionary in go[0] if not go.is_empty() else []:
		far += Geo.length(p.line)
	if far < 90.0:
		return
	var y := _another_bay(r)
	if not y.is_empty():
		r.bays[y[0]].append(y[1])
		var b: Building = _sim().buildings[y[1].b]
		if places(b, "truck", b.pos).is_empty() and places(b, "diesel", b.pos).size() < 2:
			r.bays[y[0]].pop_back()   # the last room at this wall is for another connection
		_bays_moved()


## Is there a way from one bay to the other and back, again and again?
func _joins(type: String, p: Dictionary, q: Dictionary) -> bool:
	for face: int in ([1, -1] if Fleet.spec(type).style == "through" else [1]):
		if _trip(type, p, q, face).is_empty() or _trip(type, q, p, face).is_empty():
			return false
	return true


func buy(id: int, free := false) -> bool:
	if not free and check_buy(id) != "":
		return false
	var r: Dictionary = routes[id]
	if rigs_of(id).size() >= r.bays[0].size() + r.bays[1].size() - 1:
		var y := _another_bay(r)
		if y.is_empty():
			return false
		r.bays[y[0]].append(y[1])
		_bays_moved()
		_spare_bay(r)
	if not free:
		_sim().spend(Fleet.TYPES[r.type].cost, "Vehicles")
	var v := Rig.new()
	v.id = _sim()._new_id()
	v.type = r.type
	v.route = id
	traffic.rigs[v.id] = v
	_put_home(v)
	route_changed.emit(r)
	return true


func sell(id: int) -> void:
	var list := rigs_of(id)
	if list.is_empty():
		return
	var v: Rig = list[-1]
	for x in list:   # rather one that stands still
		if x.state != "drive":
			v = x
	_sim().earn(Fleet.TYPES[v.type].cost * Fleet.SELL, "Vehicles")
	_drop(v)
	_trim(routes[id])
	route_changed.emit(routes[id])


## Gives up bays that are no longer needed.
func _trim(r: Dictionary) -> void:
	var rigs := rigs_of(r.id)
	var moved := false
	while r.bays[0].size() + r.bays[1].size() > maxi(2, rigs.size() * 2):
		var e := 0 if r.bays[0].size() > r.bays[1].size() else 1
		if r.bays[e].size() < 2:
			e = 1 - e
		var last: int = r.bays[e].size() - 1
		if rigs.any(func(v: Rig) -> bool: return (v.side == e and v.bay == last) or (v.state == "drive" and v.side != e and v.goal == last)):
			break
		if r.get("stage", [[], []])[e].size() > last:
			_take_in(r, e, last)
			r.stage[e].resize(last)
		r.bays[e].pop_back()
		moved = true
	if moved:
		_bays_moved()


## Why this connection cannot use another type, empty when it can. The old vehicles are sold.
func check_type(id: int, type: String) -> String:
	var sim := _sim()
	var r: Dictionary = routes[id]
	var a: Building = sim.buildings[r.a]
	var b: Building = sim.buildings[r.b]
	if not (cargo(a, b) + cargo(b, a)).any(func(k: String) -> bool: return Fleet.can_carry(type, k)):
		return "Cannot lift these goods"
	if not sim.can_pay(Fleet.TYPES[type].cost - rigs_of(id).size() * Fleet.TYPES[r.type].cost * Fleet.SELL):
		return "Not enough money"
	if _pair(a, b, type, id).is_empty():
		return "No room for its loading bay"
	return ""


func set_type(id: int, type: String) -> bool:
	var sim := _sim()
	var r: Dictionary = routes[id]
	if type == r.type or check_type(id, type) != "":
		return false
	for v in rigs_of(id):
		sim.earn(Fleet.TYPES[v.type].cost * Fleet.SELL, "Vehicles")
		_drop(v)
	_take_all_in(r)
	var pair := _pair(sim.buildings[r.a], sim.buildings[r.b], type, id)
	r.type = type
	r.bays = [[pair[0]], [pair[1]]]
	r.error = ""
	_bays_moved()
	buy(id)
	return true


func remove(id: int, by_itself := false) -> void:
	if not routes.has(id):
		return
	if not by_itself and routes[id].get("auto", false):   # the player does not want it
		_sim()._unlinked["%d:%d" % [routes[id].a, routes[id].b]] = true
	for v in rigs_of(id):
		_sim().earn(Fleet.TYPES[v.type].cost * Fleet.SELL, "Vehicles")
		_drop(v)
	_take_all_in(routes[id])
	routes.erase(id)
	_bays_moved()
	_sim().nav.dirty = true
	route_removed.emit(id)


func forget_building(id: int) -> void:
	for r: Dictionary in of_building(id):
		remove(r.id, true)
	for v: Rig in traffic.rigs.values():
		if v.route == 0 and (v.owner == id or v.goal == id):
			_drop(v)
	stalls.erase(id)
	gates.erase(id)
	_bays_moved()


## Takes a vehicle away. What it carried goes back to the sender.
func _drop(v: Rig) -> void:
	_give_back(v)
	if v.type == "armour" and v.goal and _sim().buildings.has(v.goal):
		_sim()._bump(_sim().buildings[v.goal].inbound, v.key, -1)
	traffic.remove(v)
	rig_removed.emit(v.id)


func _give_back(v: Rig) -> void:
	var sim := _sim()
	if v.route == 0 or v.load.is_empty():
		return
	var r: Dictionary = routes[v.route]
	var here: int = [r.a, r.b][v.side]
	var there: int = [r.b, r.a][v.side]
	var to := here if v.state == "unload" else there
	var from := there if v.state == "unload" else here
	for p: Array in v.load:
		if sim.buildings.has(to):
			sim._bump(sim.buildings[to].inbound, p[0], -p[1])
		if sim.buildings.has(from):
			sim.buildings[from].add(p[0], p[1])
	v.load = []


func _free_bay(r: Dictionary, side: int) -> int:
	var rigs := rigs_of(r.id)
	var order := range(r.bays[side].size())   # rather where goods stand ready
	order.sort_custom(func(x: int, y: int) -> bool:
		var p: int = stage(r, side, x).list.size()
		var q: int = stage(r, side, y).list.size()
		return p > q if p != q else x < y)
	for i: int in order:
		if not rigs.any(func(v: Rig) -> bool: return (v.side == side and v.bay == i and v.state != "away") or (v.state == "drive" and v.side != side and v.goal == i)):
			return i
	return -1


## Puts a vehicle into a free bay of its connection.
func _put_home(v: Rig) -> void:
	_give_back(v)
	traffic.lift(v)
	v.state = "away"
	var r: Dictionary = routes[v.route]
	if r.error != "":
		return
	# one bay must stay free, or two vehicles would wait for each other's for ever
	if rigs_of(v.route).filter(func(o: Rig) -> bool: return o.state != "away").size() >= r.bays[0].size() + r.bays[1].size() - 1:
		return
	for side in 2:
		var i := _free_bay(r, side)
		if i < 0:
			continue
		for face: int in [1, -1]:
			var t := _trip(v.type, r.bays[side][i], r.bays[1 - side][0], face)
			if not t.is_empty() and traffic.start(v, _leg(v.type, r.bays[side][i], r.bays[1 - side][0], face)[0], true):
				v.way = [v.type, r.bays[side][i], r.bays[1 - side][0], face]
				v.state = "wait"
				v.side = side
				v.bay = i
				v.face = face
				v.idle = 0.0
				return


# ============================================================ after changes ==
## Called when roads or buildings have changed.
func refresh() -> void:
	dirty = false
	var sim := _sim()
	lanes.rebuild(sim.net, sim.roads)
	_spots = []
	_legs = {}
	_trips = {}
	_unready = true
	_fixed_bays()
	for r: Dictionary in routes.values():
		var was: String = r.error
		var ok := true
		for e in 2:
			for i in r.bays[e].size():
				var y: Dictionary = r.bays[e][i]
				var now := _bay(sim.buildings[y.b], y.side, y.x, y.type)
				ok = ok and not now.is_empty()
				if not now.is_empty():
					r.bays[e][i] = now
		if ok:
			for e in 2:
				for y: Dictionary in r.bays[e]:
					ok = ok and _joins(r.type, y, r.bays[1 - e][0])
		if ok:
			r.error = ""
		else:
			_settle(r)
		if r.error != was:
			route_changed.emit(r)
	_spots = []
	for v: Rig in traffic.rigs.values():
		if v.state == "drive" and not _still_on_roads(v.leg):
			_take_home(v)
		elif v.state == "away" and v.route:
			_put_home(v)
	_bays_moved()


## Finds new bays for a connection whose road has changed.
func _settle(r: Dictionary) -> void:
	var sim := _sim()
	_take_all_in(r)
	var rigs := rigs_of(r.id)
	for v in rigs:
		_give_back(v)
		traffic.lift(v)
		v.state = "away"
	var pair := _pair(sim.buildings[r.a], sim.buildings[r.b], r.type, r.id)
	if pair.is_empty():
		r.error = "The road is gone"
		return
	r.error = ""
	r.bays = [[pair[0]], [pair[1]]]
	while r.bays[0].size() + r.bays[1].size() <= rigs.size():
		var y := _another_bay(r)
		if y.is_empty():
			break
		r.bays[y[0]].append(y[1])
	_spots = []
	for v in rigs:
		_put_home(v)


## Saves from before the goods had ways inside the buildings: bays from which no way leads in get another place, where
## that is not enough also their neighbours and then everybody. One connection in each call, as it takes a moment.
## A connection that comes about by itself: only where roads lead already, and the first vehicle belongs to it.
func link(a: Building, b: Building) -> Dictionary:
	for type: String in candidates(a, b):
		var pair := _pair(a, b, type)
		if pair.is_empty():
			continue
		var sim := _sim()
		var r := {"id": sim._new_id(), "a": a.id, "b": b.id, "type": type, "bays": [[pair[0]], [pair[1]]], "error": "", "sent": 0, "flow": 0.0, "day": 0, "auto": true}
		routes[r.id] = r
		_bays_moved()
		sim.nav.dirty = true
		route_added.emit(r)
		buy(r.id, true)
		return r
	return {}


## Returns how far it is, 1 when all is done.
var old_bays := false
var _mend := []
var _mend_turn := 0
var _mend_all := 1
var _quick := false          ## no new plans for a whole house only for one bay more


func mend() -> float:
	if not old_bays:
		return 1.0
	if _mend.is_empty():
		var bad := _without_ways()
		_mend_turn += 1
		if bad.is_empty() or _mend_turn > 3:
			old_bays = false
			return 1.0
		var ids := bad.map(func(r: Dictionary) -> int: return r.id)
		var rest := routes.values().filter(func(r: Dictionary) -> bool: return not r.id in ids)
		if _mend_turn == 1:
			rest = []
		elif _mend_turn == 2:
			rest = rest.filter(func(r: Dictionary) -> bool: return bad.any(func(x: Dictionary) -> bool: return x.a in [r.a, r.b] or x.b in [r.a, r.b]))
		_mend = bad + rest   # who has no place chooses first
		_mend_all = _mend.size()
		for r: Dictionary in _mend:
			_take_all_in(r)
			r.bays = [[], []]
		_bays_moved()
	else:
		_quick = true
		_settle(_mend.pop_front())
		_quick = false
	return (_mend_turn - float(_mend.size()) / _mend_all) / 3.0 * 0.99


func _without_ways() -> Array:
	var out := []
	for r: Dictionary in routes.values():
		var gone: bool = r.bays[0].is_empty() or r.bays[1].is_empty()
		for e in 2:
			var lost: Array = BayWays.live(_sim(), _sim().buildings[[r.a, r.b][e]]).lost
			gone = gone or r.bays[e].any(func(y: Dictionary) -> bool: return lost.any(func(id: String) -> bool: return id.begins_with(BayWays.name_of(y) + " ")))
		if gone:
			out.append(r)
	return out


func _still_on_roads(l: Leg) -> bool:
	for i in range(0, l.count(), 6):
		if l.lane[i] >= 2:
			var id := l.lane[i] / 2
			if lanes.segs.has(id) and Geo.distance_to_line(l.pos[i], lanes.segs[id].pts) < 2.6:
				continue
			if not lanes.segs.values().any(func(g: Dictionary) -> bool: return Geo.distance_to_line(l.pos[i], g.pts) < 2.6):
				return false
	return true


## Stalls of the lorries and the gates for armour.
func _fixed_bays() -> void:
	var sim := _sim()
	for b: Building in sim.buildings.values():
		if b.role in ["truck_depot", "raw_yard"]:
			sim._fit_trucks(b)
			var list := []
			for y: Dictionary in stalls.get(b.id, []):
				var now := _bay(b, y.side, y.x, "lorry")
				if not now.is_empty() and not b.highway_path.is_empty():
					list.append(now)
			stalls[b.id] = list
			if not b.highway_path.is_empty() and list.size() < b.trucks.size():
				for y: Dictionary in _stall_places(b):
					if list.size() >= b.trucks.size():
						break
					if not _trip("lorry", y, {"out": true}, 1).is_empty() and not _trip("lorry", {"out": true}, y, 1).is_empty():
						list.append(y)
			_fill_stalls(b)
		elif b.def_id in GATES:
			var old: Array = gates.get(b.id, [])
			var keep := _bay(b, old[0].side, old[0].x, "armour") if not old.is_empty() else {}
			gates[b.id] = [] if keep.is_empty() else [keep]
			var held: bool = not keep.is_empty() and Assembly.is_door(b.def_id, keep.side, keep.x)
			if held and b.role == "vehicle_assembly" and keep.side == 3 and keep.x > -Assembly.CORNER + 0.1 and b.rollout.is_empty():
				held = false   # perhaps a new road allows a shorter way
			if not held:
				var at := places(b, "armour", b.pos)
				if not at.is_empty():
					gates[b.id] = [at[0]]


## Where armour leaves or enters a building, empty while no road is near.
func gate(id: int) -> Dictionary:
	var l: Array = gates.get(id, [])
	return l[0] if not l.is_empty() else {}


## Can lorries reach this yard from the highway?
func has_stall(b: Building) -> bool:
	return not b.highway_path.is_empty() and not stalls.get(b.id, []).is_empty()


## Lorries stand side by side, beginning at one end of the front.
func _stall_places(b: Building) -> Array:
	var out := []
	var w := slot_of("lorry")
	var others := all_bays()
	for side: int in ([0, 2, 3, 1] if b.role == "raw_yard" else sides(b.def_id)):   # the front stays free for other bays
		var room := Lanes.width(b, side) * 0.5 - w * 0.5 - 0.4
		var used := _used(b.id, side)
		var x := -room
		while x <= room:
			if not used.any(func(u: Array) -> bool: return x + w * 0.5 > u[0] + 0.01 and x - w * 0.5 < u[1] - 0.01):
				var y := _bay(b, side, x, "lorry")
				if not y.is_empty() and _is_clear(y, others):
					out.append(y)
			x += w
	return out


func _fill_stalls(b: Building) -> void:
	var have := {}
	for v: Rig in traffic.rigs.values():
		if v.type == "lorry" and v.owner == b.id:
			have[v.slot] = v
	for i in b.trucks.size():
		if not have.has(i):
			var v := Rig.new()
			v.id = _sim()._new_id()
			v.type = "lorry"
			v.owner = b.id
			v.slot = i
			v.state = "away"
			traffic.rigs[v.id] = v
			have[i] = v
		if i >= stalls[b.id].size():
			_lorry_home(have[i])
		elif have[i].state == "away" and b.trucks[i].state == "idle":
			_lorry_home(have[i])


## Puts a lorry into its stall. The goods of an unfinished trip are back in the depot.
func _lorry_home(v: Rig) -> void:
	var b: Building = _sim().buildings[v.owner]
	var t: Dictionary = b.trucks[v.slot]
	if t.state != "away":
		t.state = "idle"
	for k: String in t.cargo:
		b.add(k, t.cargo[k])
	t.cargo = {}
	v.load = []
	v.state = "away"
	traffic.lift(v)
	if t.state == "away" or v.slot >= stalls.get(b.id, []).size():
		return
	var y: Dictionary = stalls[b.id][v.slot]
	var go := _leg("lorry", y, {"out": true}, 1)
	if not go.is_empty() and traffic.start(v, go[0], true):
		v.way = ["lorry", y, {"out": true}, 1]
		v.state = "wait"


# ==================================================================== work ==
func advance(dt: float) -> void:
	_tick += 1
	for v: Rig in traffic.rigs.values():
		match v.state:
			"wait":
				if v.route:
					v.idle += dt
					if (_tick + v.id) % 4 == 0:
						_look(v)
			"load", "unload":
				v.t -= dt
				if v.type == "lorry" and v.state == "unload":
					_supply(v)
				if v.t <= 0.0 and (_tick + v.id) % 3 == 0:
					_handled(v)
			"drive":
				if v.s >= v.leg.length - 0.01:
					_arrived(v)
				elif v.stuck > HOME:
					traffic.jams += 1
					_take_home(v)
			"away":
				if v.route and (_tick + v.id) % 20 == 0:
					_put_home(v)
	for r: Dictionary in routes.values():
		if (_tick + int(r.id)) % 10 == 0:
			_put_out(r, dt * 10.0)
	traffic.advance(dt)


# ======================================================= goods at the bays ==
## The people of a house carry goods to a bay before a vehicle takes them. They are out of the stock from then on.
## {list: pallets, t: seconds until the last one stands at the front, go: nothing more is added}
const CARRY := 10.0          ## seconds for one more pallet
const FIRST := 20.0          ## seconds for the first one
const WORTH := 0.1           ## a pallet so full is brought out early, it is topped up until a vehicle takes it
const BACK := 0.5            ## the same for what a vehicle takes along on its way back
const LAST := 3.0            ## times its patience after which a vehicle takes what there is
const FAR := 28.0             ## the same among the long shelves of the warehouse
const GUN_OUT := 40.0        ## a gun on its platform from its place to the bay
const ROLL := 5.0            ## seconds a pallet rolls to the front
const SWAP := {"tugger": 6.0, "truck": 2.0}   ## what was unloaded rolls in before the next load comes out, 3 for forklifts


func stage(r: Dictionary, e: int, i: int) -> Dictionary:
	var l: Array = r.get_or_add("stage", [[], []])[e]
	while l.size() <= i:
		l.append({"list": [], "t": 0.0, "go": false})
	return l[i]


func _put_out(r: Dictionary, dt: float) -> void:
	var sim := _sim()
	var e2: Array = [sim.buildings[r.a], sim.buildings[r.b]]
	var rigs := rigs_of(r.id)
	for e in 2:
		var from: Building = e2[e]
		var to: Building = e2[1 - e]
		var at := {}   # bays where a vehicle stands or will stand
		for v in rigs:
			if v.state == "drive":
				if v.side != e:
					at[v.goal] = v
			elif v.side == e and v.state in ["wait", "unload"]:
				at[v.bay] = v
		for i in r.bays[e].size():
			var st := stage(r, e, i)
			st.t = maxf(0.0, st.t - dt)
			if not st.list.is_empty() and st.list.any(func(p: Array) -> bool: return sim.capacity_for(to, p[0]) <= 0 or not sim.gives(from, p[0])):
				_take_in(r, e, i)
				continue
			if st.go or r.error != "" or rigs.is_empty() or not (at.has(i) or (at.is_empty() and i == 0)):
				continue
			_top_up(from, to, st.list)
			var v: Rig = at.get(i)
			var here := v != null and v.state == "wait"
			if e == 1 and here and st.list.is_empty():   # nobody waits for something to take back
				continue
			var worth := BACK if e == 1 else (WORTH if not here or not st.list.is_empty() or v.idle < _patience(v) else 0.0)
			var go := _gather(from, to, r.type, st.list, worth)
			for p: Array in go.list:
				from.add(p[0], -p[1])
				sim._bump(to.inbound, p[0], p[1])
				sim._reserve(to, p[0], p[1])
				st.list.append(p)
				st.t = maxf(st.t, GUN_OUT) if Fleet.LOADS[Defs.base_of(p[0])].get("gun", false) else maxf(st.t, (FAR if from.role == "warehouse" else FIRST) - CARRY) + CARRY
			if go.full or (here and not st.list.is_empty() and ((v.idle > _patience(v) * 0.6 and go.share > 0.25) or v.idle > _patience(v) * LAST)):
				st.go = not st.list.is_empty()
				st.t = maxf(st.t, ROLL) if st.go else st.t


## A pallet that is not full yet gets what has been made since it was brought out.
func _top_up(from: Building, to: Building, list: Array) -> void:
	var sim := _sim()
	for p: Array in list:
		var n := mini(Fleet.pallet(p[0]) - int(p[1]), from.count(p[0]))
		if n > 0 and not _yields(from, to, p[0]):
			n = mini(n, sim.capacity_for(to, p[0]) - to.count(p[0]) - int(to.inbound.get(p[0], 0)))
			if n > 0:
				from.add(p[0], -n)
				sim._bump(to.inbound, p[0], n)
				sim._reserve(to, p[0], n)
				p[1] = int(p[1]) + n


## The longer the way, the better it has to be used.
func _patience(v: Rig) -> float:
	return clampf(v.leg.length / 12.0, 4.0, 18.0) if v.side == 0 and v.leg else 2.0


## Goods that stand ready go back into the house.
func _take_in(r: Dictionary, e: int, i: int) -> void:
	var sim := _sim()
	var st := stage(r, e, i)
	for p: Array in st.list:
		if sim.buildings.has([r.b, r.a][e]):
			sim._bump(sim.buildings[[r.b, r.a][e]].inbound, p[0], -p[1])
		if sim.buildings.has([r.a, r.b][e]):
			sim.buildings[[r.a, r.b][e]].add(p[0], p[1])
	st.list = []
	st.t = 0.0
	st.go = false


func _take_all_in(r: Dictionary) -> void:
	for e in 2:
		for i in r.get("stage", [[], []])[e].size():
			_take_in(r, e, i)
	r.erase("stage")


func _take_home(v: Rig) -> void:
	if v.route:
		_put_home(v)
	elif v.type == "lorry":
		_lorry_home(v)
	else:
		_sim().buildings[v.goal].add(v.key, 1)
		_drop(v)


## Both ends of the way from where a vehicle stands: [here, there].
func ends(v: Rig) -> Array:
	var r: Dictionary = routes[v.route]
	var sim := _sim()
	return [sim.buildings[[r.a, r.b][v.side]], sim.buildings[[r.b, r.a][v.side]]]


## A vehicle without work: is there something to take along?
func _look(v: Rig) -> void:
	if routes[v.route].error != "":
		return
	if v.idle < 0.0:
		return
	var st := stage(routes[v.route], v.side, v.bay)
	if st.go:
		if st.t <= 0.0 and _room_ahead(v):   # no use in loading early when every bay over there is taken
			var e := ends(v)
			_top_up(e[0], e[1], st.list)
			v.load = st.list
			st.list = []
			st.go = false
			v.state = "load"
			v.t = handling(v.type, v.load.size())
			v.fit = v.t
		return
	if v.side == 1 and v.idle > 2.0 and st.list.is_empty():
		_leave(v)


## Is there a bay at the other end that no loaded vehicle is waiting for?
func _room_ahead(v: Rig) -> bool:
	var r: Dictionary = routes[v.route]
	var left: int = r.bays[1 - v.side].size() + int(v.leg.length / 90.0)   # on a long way the bay is free again by then
	for o in rigs_of(v.route):
		if o == v or o.state == "away":
			continue
		if o.state == "drive":
			left -= 1 if o.side == v.side else 0
		elif o.side != v.side or o.state == "load":
			left -= 1
	return left > 0


## What else fits on the next trip: {list: pallets, full, share: 0..1}. ready: what stands at the bay already.
## worth: how full a pallet has to be.
func _gather(from: Building, to: Building, type: String, ready := [], worth := 0.0) -> Dictionary:
	var sim := _sim()
	var list := []
	var left := {}
	var plus := {}
	for k: String in from.stock:
		if sim.gives(from, k) and Fleet.can_carry(type, k) and not _yields(from, to, k):
			left[k] = from.count(k)
	var all := float(Fleet.TYPES[type].pallets)
	var free := all
	var full := true
	var share := 0.0
	for p: Array in ready:
		free -= all / Fleet.places(type, p[0])
		full = full and p[1] == Fleet.pallet(p[0])
		share += float(p[1]) / Fleet.pallet(p[0]) / Fleet.places(type, p[0])
	while free > 0.01:
		var best := ""
		var low := 1.0
		var room := 0
		for k: String in left:
			var cap := sim.capacity_for(to, k)
			if cap <= 0 or left[k] <= 0 or all / Fleet.places(type, k) > free + 0.01:
				continue
			var have: int = to.count(k) + int(to.inbound.get(k, 0)) + int(plus.get(k, 0))
			if float(have) / cap < low:
				low = float(have) / cap
				best = k
				room = cap - have
		if best == "":
			full = false
			break
		var n := mini(Fleet.pallet(best), mini(left[best], room))
		if n < Fleet.pallet(best) * worth:
			left[best] = 0
			continue
		full = full and n == Fleet.pallet(best)
		list.append([best, n])
		left[best] -= n
		plus[best] = int(plus.get(best, 0)) + n
		free -= all / Fleet.places(type, best)
		share += float(n) / Fleet.pallet(best) / Fleet.places(type, best)
	return {"list": list, "full": full, "share": share}


## Leaves scarce goods to a receiver with a higher priority.
func _yields(from: Building, to: Building, key: String) -> bool:
	var sim := _sim()
	if to.priority == 2:
		return false
	for r: Dictionary in routes.values():
		if r.a != from.id and r.b != from.id:
			continue
		var o: Building = sim.buildings[r.b if r.a == from.id else r.a]
		if o != to and o.priority > to.priority and Fleet.can_carry(r.type, key):
			var cap := sim.capacity_for(o, key)
			if cap > 0 and o.count(key) + int(o.inbound.get(key, 0)) < cap * 0.5 and from.count(key) < Fleet.pallet(key) * 2:
				return true
	return false


static func handling(type: String, pallets: int) -> float:
	match type:
		"truck":
			return 5.0 + 3.5 * pallets   # the crane needs its time
		"tugger":
			return 2.0 + 1.3 * pallets
		"lorry":
			return 3.0 + 4.0 * pallets
		"heavy", "telehandler":
			return 6.0
	return 4.5


func _handled(v: Rig) -> void:
	if v.type == "lorry":
		_start_lorry(v)
		return
	if v.state == "load":
		var e := ends(v)
		_top_up(e[0], e[1], v.load)   # while the road is not free
		_leave(v)
		return
	var sim := _sim()
	var to: Building = ends(v)[0]
	var r: Dictionary = routes[v.route]
	for p: Array in v.load:
		sim._bump(to.inbound, p[0], -p[1])
		to.add(p[0], p[1])
		r.sent = int(r.sent) + int(p[1])
		r.day = int(r.day) + int(p[1])
	v.load = []
	v.state = "wait"
	v.idle = 0.0 if stage(r, v.side, v.bay).list.is_empty() else -float(SWAP.get(v.type, 3.0))
	_look(v)


## Sets out for the other end as soon as a bay there and the road are free.
func _leave(v: Rig) -> void:
	var r: Dictionary = routes[v.route]
	if r.error != "":
		return
	var i := _free_bay(r, 1 - v.side)
	if i < 0:
		return
	var from: Dictionary = r.bays[v.side][v.bay]
	var to: Dictionary = r.bays[1 - v.side][i]
	var t := _leg(v.type, from, to, v.face)
	if not t.is_empty() and traffic.start(v, t[0]):
		_wear(v)
		v.way = [v.type, from, to, v.face]
		v.goal = i
		v.face = t[1]
		v.state = "drive"


func _arrived(v: Rig) -> void:
	var sim := _sim()
	traffic.settle(v)
	if v.type == "armour":
		sim.buildings[v.goal].add(v.key, 1)
		Assembly.enter(sim.buildings[v.goal], v.key)
		_drop(v)
	elif v.type == "lorry":
		var b: Building = sim.buildings[v.owner]
		var t: Dictionary = b.trucks[v.slot]
		if v.way[2].has("out"):
			t.state = "away"
			t.t = 7.0
			for k: String in t.cargo:
				sim._deliver(k, t.cargo[k], Geo.v3(Geo.road_point(RoadNet.AWAY - 50.0)))
			t.cargo = {}
			v.load = []
			v.state = "away"
			traffic.lift(v)
		elif not v.load.is_empty():   # a supplier
			v.state = "unload"
			v.t = 3.0 + PALLET_TIME * v.load.size()
			v.fit = v.t
		else:
			t.state = "idle"
			v.state = "wait"
	else:
		v.side = 1 - v.side
		v.bay = v.goal
		v.idle = 0.0
		if v.load.is_empty():
			v.state = "wait"
			_look(v)
		else:
			v.state = "unload"
			v.t = handling(v.type, v.load.size())
			v.fit = v.t


## A trip wears the roads it uses, the repairs are paid at once.
func _wear(v: Rig) -> void:
	var sim := _sim()
	var run := v.leg.metres()
	var what := "tracks_now" if Fleet.spec(v.type).has("tracks") else "wheels_now"
	var cost := 0.0
	for id: int in run:
		var r: Dictionary = sim.roads.get(id, {})
		if not r.is_empty():
			r[what] = float(r.get(what, 0.0)) + run[id] * float(Fleet.spec(v.type).load)
			cost += run[id] * Fleet.wear(v.type, r.kind)
	if cost > 0.0:
		sim.spend(cost, "Road repairs")


func new_day() -> void:
	for r: Dictionary in _sim().roads.values():
		for k: String in ["wheels", "tracks"]:
			r[k] = lerpf(r.get(k, 0.0), r.get(k + "_now", 0.0), 0.3)
			r[k + "_now"] = 0.0
	var cost := 0.0
	for v: Rig in traffic.rigs.values():
		if v.route:
			var e := ends(v)
			cost += Fleet.TYPES[v.type].run * (1.0 - maxf(_sim().aid(e[0], "motor"), _sim().aid(e[1], "motor")))
	if cost > 0.0:
		_sim().spend(cost, "Vehicles")
	for r: Dictionary in routes.values():
		r.flow = lerpf(r.flow, r.day, 0.3)
		r.day = 0


# ======================================================= lorries and armour ==
func _lorry(depot: int, slot: int) -> Rig:
	for v: Rig in traffic.rigs.values():
		if v.type == "lorry" and v.owner == depot and v.slot == slot:
			return v
	return null


func lorry_ready(depot: int, slot: int) -> bool:
	var v := _lorry(depot, slot)
	return v != null and v.state == "wait"


func send_lorry(depot: int, slot: int, goods: Dictionary) -> void:
	var v := _lorry(depot, slot)
	v.load = _pallets(goods)
	v.state = "load"
	v.t = handling("lorry", v.load.size())
	v.fit = v.t


const PALLET_TIME := 7.0     ## seconds the two forklifts of a yard need for each pallet from a supplier


static func _pallets(goods: Dictionary) -> Array:
	var out := []
	for k: String in goods:
		for i in ceili(float(goods[k]) / Fleet.pallet(k)):
			out.append([k, mini(Fleet.pallet(k), int(goods[k]) - i * Fleet.pallet(k))])
	return out


## A supplier's lorry gives its pallets to the yard, one after the other.
func _supply(v: Rig) -> void:
	var left := clampi(ceili((v.t - 1.0) / PALLET_TIME), 0, v.load.size())
	var b: Building = _sim().buildings[v.owner]
	while v.load.size() > left:
		var p: Array = v.load.pop_back()
		b.add(p[0], p[1])
		var t: Dictionary = b.trucks[v.slot]
		t.cargo[p[0]] = int(t.cargo.get(p[0], 0)) - int(p[1])
		if t.cargo[p[0]] <= 0:
			t.cargo.erase(p[0])


func _start_lorry(v: Rig) -> void:
	var y: Dictionary = stalls[v.owner][v.slot]
	var t := _leg("lorry", y, {"out": true}, 1)
	if not t.is_empty() and traffic.start(v, t[0]):
		_wear(v)
		_sim().buildings[v.owner].trucks[v.slot].state = "out"
		v.way = ["lorry", y, {"out": true}, 1]
		v.state = "drive"


## A lorry comes back over the hills. False while there is no room on the highway.
func return_lorry(depot: int, slot: int, goods := {}) -> bool:
	var v := _lorry(depot, slot)
	if v == null or slot >= stalls.get(depot, []).size():
		return false
	var y: Dictionary = stalls[depot][slot]
	var t := _leg("lorry", {"out": true}, y, 1)
	if t.is_empty() or not traffic.start(v, t[0]):
		return false
	_wear(v)
	v.way = ["lorry", {"out": true}, y, 1]
	v.load = _pallets(goods)
	v.state = "drive"
	return true


## A finished vehicle leaves the hall for the station on its own. False while it has to wait.
func send_armour(from: Building, st: Building, key: String) -> bool:
	if not armour_way(from, st):
		return false
	var t := _leg("armour", gates[from.id][0], gates[st.id][0], 1)
	var v := Rig.new()
	v.id = _sim()._new_id()
	v.type = "armour"
	v.key = key
	v.owner = from.id
	v.way = ["armour", gates[from.id][0], gates[st.id][0], 1]
	traffic.rigs[v.id] = v
	if not traffic.start(v, t[0]):
		traffic.remove(v)
		return false
	_wear(v)
	v.goal = st.id
	v.state = "drive"
	_sim()._bump(st.inbound, key, 1)
	return true


func armour_way(from: Building, st: Building) -> bool:
	return st != null and not gates.get(from.id, []).is_empty() and not gates.get(st.id, []).is_empty() \
		and not _trip("armour", gates[from.id][0], gates[st.id][0], 1).is_empty()


# ================================================================ save/load ==
func to_dict() -> Dictionary:
	return {"routes": routes.values(), "stalls": stalls, "gates": gates,
		"rigs": traffic.rigs.values().map(func(v: Rig) -> Dictionary: return v.to_dict())}


## Buildings and roads are there already, the network has been built.
func from_dict(d: Dictionary) -> void:
	dirty = false
	for r: Dictionary in d.routes:
		routes[r.id] = r
		for e in 2:
			for st: Dictionary in r.get("stage", [[], []])[e]:
				for p: Array in st.list:
					_sim()._bump(_sim().buildings[[r.b, r.a][e]].inbound, p[0], p[1])
	stalls = d.stalls
	gates = d.gates
	lanes.rebuild(_sim().net, _sim().roads)
	for x: Dictionary in d.rigs:
		var v := Rig.from_dict(x)
		traffic.rigs[v.id] = v
		_book(v)
	for v: Rig in traffic.rigs.values():
		if v.state == "away" or v.way.is_empty():
			continue
		var t := _leg(v.way[0], v.way[1], v.way[2], v.way[3])
		if t.is_empty() or v.end >= t[0].count():
			_take_home(v)
			continue
		v.leg = t[0]
		v.s = minf(v.s, v.leg.length)
		v.was = v.s
		traffic.claim(v)


## Goods on the way are expected by the receiver.
func _book(v: Rig) -> void:
	var sim := _sim()
	if v.type == "armour" and v.goal:
		sim._bump(sim.buildings[v.goal].inbound, v.key, 1)
	if v.route:
		var to: Building = ends(v)[0 if v.state == "unload" else 1]
		for p: Array in v.load:
			sim._bump(to.inbound, p[0], p[1])
