class_name SimWorks
extends SimLand
## What grows around the halls: modernisations of a building, service buildings that help their neighbours, and the
## heating pipes that the player lays from a boiler house to them. Sim adds the economy on top.

signal pipes_changed

var pipes := {}            ## id -> {id, a: boiler house, b: what it heats, pts: PackedVector2Array from wall to wall}
var _help := {}            ## building id -> {kind of help: share}, made anew with the topology


# ========================================================= modernisations ==
## What can be added to a building: {id: {name, desc, share of the price}}.
static func refits_of(def_id: String) -> Dictionary:
	return Defs.REFITS.get(def_id, {})


func refit_cost(b: Building, id: String) -> float:
	return roundf(float(b.def.cost) * float(refits_of(b.def_id)[id].share) / 500.0) * 500.0


## Empty string when it can be added now, otherwise why not.
func check_refit(b: Building, id: String) -> String:
	if not refits_of(b.def_id).has(id):
		return "Not for this building"
	if id in b.refits:
		return "Already there"
	return "" if can_pay(refit_cost(b, id)) else "Not enough money"


func refit(b: Building, id: String) -> bool:
	if check_refit(b, id) != "":
		return false
	spend(refit_cost(b, id), "Construction")
	b.refits = b.refits + [id]
	_topology_dirty = true
	building_changed.emit(b)
	return true


# ================================================================= modules ==
## A big plant works only with its shops standing round it, each a house of its own that the player places and turns
## freely within Defs.MODULE_REACH of the main hall (user, 2026-12-17).
static func modules_of(def_id: String) -> Array:
	return Defs.MODULES.get(def_id, [])


## The modules of this plant that are not there or not working: their def ids.
func missing_modules(b: Building) -> Array:
	return modules_of(b.def_id).filter(func(id: String) -> bool: return module_near(b, id) == null)


## A working module of the kind within reach of the plant, or null.
func module_near(b: Building, id: String) -> Building:
	for m: Building in buildings.values():
		if m.def_id == id and m.active and Sections.gap(m, b) < Defs.MODULE_REACH \
				and (m.slots() == 0 or m.staffed > 0) and (m.def.power <= 0 or m.power > 0.0):
			return m
	return null


## The plant a module works for, or null.
func plant_of(m: Building) -> Building:
	var best: Building = null
	for b: Building in buildings.values():
		if b.def_id == m.def.get("module_of", "") and Sections.gap(m, b) < Defs.MODULE_REACH:
			if best == null or Sections.gap(m, b) < Sections.gap(m, best):
				best = b
	return best


# ================================================================ services ==
## Everything that helps a building: {speed: faster, care: less wear, store: more room, safe: less damage, grid: power without
## a line, heat: warm in winter}, each as a share, 0 = nothing. From its own modernisations and from its neighbours.
func help(b: Building) -> Dictionary:
	return _help.get(b.id, {})


func aid(b: Building, kind: String) -> float:
	return float(_help.get(b.id, {}).get(kind, 0.0))


## Who a service building helps now, for the pictures and panels.
func helped_by(s: Building) -> Array:
	var d := Defs.SERVICES.get(s.def_id, {}) as Dictionary
	if d.is_empty():
		return []
	if d.get("pipes", 0):
		return pipes_of(s.id).map(func(p: Dictionary) -> Building: return buildings[p.b if p.a == s.id else p.a])
	return buildings.values().filter(func(b: Building) -> bool:
		return b != s and b.def.cat in d.cats and Geometry2D.is_point_in_polygon(b.pos, s.poly(d.reach)) or b != s and b.def.cat in d.cats and s.distance(b.edge(s.pos)) < d.reach)


## The service buildings that help this one.
func helpers_of(b: Building) -> Array:
	return buildings.values().filter(func(s: Building) -> bool: return Defs.SERVICES.has(s.def_id) and b in helped_by(s))


func _refresh_help() -> void:
	_help = {}
	for b: Building in buildings.values():
		var h := {}
		for id: String in b.refits:
			var r: Dictionary = refits_of(b.def_id).get(id, {})
			for k: String in r.get("fx", {}):
				h[k] = float(h.get(k, 0.0)) + float(r.fx[k])
		_help[b.id] = h
	for s: Building in buildings.values():
		if not Defs.SERVICES.has(s.def_id):
			continue
		var d: Dictionary = Defs.SERVICES[s.def_id]
		for b: Building in helped_by(s):
			for k: String in d.fx:   # two of the same kind do not add up
				var key := s.def_id + k
				var h: Dictionary = _help[b.id]
				if not h.has(key):
					h[key] = 0.0
					h[k] = float(h.get(k, 0.0)) + float(d.fx[k])


# =========================================================== heating pipes ==
func pipes_of(id: int) -> Array:
	return pipes.values().filter(func(p: Dictionary) -> bool: return p.a == id or p.b == id)


## The way of a pipe through the given bends: it leaves and enters the walls at right angles where it can.
func pipe_way(a: Building, b: Building, bends := PackedVector2Array()) -> PackedVector2Array:
	var first := bends[0] if bends.size() else b.pos
	var last := bends[-1] if bends.size() else a.pos
	var out := PackedVector2Array([a.edge(first)])
	out.append_array(bends)
	out.append(b.edge(last))
	return out


func pipe_cost(pts: PackedVector2Array) -> float:
	return ceilf(Geo.length(pts)) * Defs.PIPE_COST


## Empty string when a pipe can be laid from a to b along pts (see pipe_way), otherwise why not.
func check_pipe(a: Building, b: Building, pts: PackedVector2Array) -> String:
	if a == b:
		return "Pick another building"
	if a.role != "boiler_house" and b.role == "boiler_house":
		var x := a
		a = b
		b = x
	if a.role != "boiler_house":
		return "Heating pipes start at a Boiler House"
	if b.role == "boiler_house" or not b.def.cat in Defs.SERVICES.boiler_house.cats:
		return "This building needs no heat"
	if pipes.values().any(func(p: Dictionary) -> bool: return p.b == b.id):
		return "Already heated"
	if pipes_of(a.id).size() >= int(Defs.SERVICES[a.def_id].pipes) * a.level:
		return "This Boiler House has no boiler left"
	if Geo.length(pts) > Defs.PIPE_MOST:
		return "Too long, the heat is lost on the way"
	for i in pts.size() - 1:
		for x: Building in buildings.values():
			if x != a and x != b and x.crosses(pts[i], pts[i + 1], 1.0):
				return "The %s is in the way" % x.def.name
	for q in Geo.resample(pts, 4.0):
		if Geo.is_rough(q):
			return "Cannot be laid here"
		if Geo.rail_distance(q) < Geo.RAIL_W + 1.0:
			return "Too close to the railway"
		if zone_at(q):
			return "Reserved for the proving ground"
	return "" if can_pay(pipe_cost(pts)) else "Not enough money"


func build_pipe(a: Building, b: Building, bends := PackedVector2Array()) -> int:
	var pts := pipe_way(a, b, bends)
	if check_pipe(a, b, pts) != "":
		return 0
	if a.role != "boiler_house":
		pts.reverse()
		var x := a
		a = b
		b = x
	spend(pipe_cost(pts), "Construction")
	var id := _new_id()
	pipes[id] = {"id": id, "a": a.id, "b": b.id, "pts": pts}
	_topology_dirty = true
	pipes_changed.emit()
	return id


func remove_pipe(id: int) -> void:
	if pipes.has(id):
		earn(pipe_cost(pipes[id].pts) * 0.5, "Construction")
		pipes.erase(id)
		_topology_dirty = true
		pipes_changed.emit()


func _forget_pipes(building: int) -> void:
	for p: Dictionary in pipes_of(building):
		pipes.erase(p.id)
	pipes_changed.emit()


# =============================================================== old saves ==
## Until version 7 the buildings were smaller. The whole plant is drawn out around this point, so everything keeps its
## neighbours; what stood in the halls and on the road is put back into the stores.
const STRETCH := 1.35
const STILL := Vector2(-227.44, -190.0)


static func _out(p: Vector2) -> Vector2:
	return STILL + (p - STILL) * STRETCH


static func _stretch(d: Dictionary) -> void:
	var by := {}
	for b: Dictionary in d.buildings:
		b.pos = _out(b.pos)
		by[b.id] = b
	for r: Dictionary in d.get("roads", {}).values():
		var l := PackedVector2Array()
		for p: Vector2 in r.pts:
			l.append(_out(p))
		r.pts = l
	for q: Dictionary in d.get("pylons", {}).values():
		q.pos = _out(q.pos)
	for id: int in d.get("zones", {}):
		var l := PackedVector2Array()
		for p: Vector2 in d.zones[id]:
			l.append(_out(p))
		d.zones[id] = l
	var back := func(id: int, list: Array) -> void:
		if by.has(id):
			for p: Array in list:
				by[id].stock[p[0]] = int(by[id].stock.get(p[0], 0)) + int(p[1])
	if d.has("transport"):
		var t: Dictionary = d.transport
		var route := {}
		for r: Dictionary in t.routes:
			route[r.id] = r
			for e in 2:
				for st: Dictionary in r.get("stage", [[], []])[e]:
					back.call([r.a, r.b][e], st.list)
			r.erase("stage")
			r.bays = [[], []]
		for v: Dictionary in t.rigs:
			if v.route and route.has(v.route):
				back.call([route[v.route].a, route[v.route].b][v.side], v.load)
			elif v.type == "armour" and by.has(v.goal):
				back.call(v.goal, [[v.key, 1]])
			v.load = []
			v.way = []
			v.state = "away"
		t.rigs = t.rigs.filter(func(v: Dictionary) -> bool: return v.route != 0)
		t.stalls = {}
		t.gates = {}
	for b: Dictionary in d.buildings:
		for c: Dictionary in b.get("rollout", []):
			b.stock[c.key] = int(b.stock.get(c.key, 0)) + 1
		b.rollout = []
		for t: Dictionary in b.get("trucks", []):
			t.state = "away" if b.role == "raw_yard" else "idle"
			t.t = 0.0
			t.cargo = {}
	d.train = {"state": "away", "x": 0.0, "t": 4.0, "cargo": {}}
	d.test = {}


## The new buildings are a little larger than the room that _stretch makes in a few places: they move over.
func _make_room() -> void:
	for b: Building in buildings.values():
		if b.def.get("fixed", false):
			var at := snap(b.def_id, b.pos, b.yaw)
			b.pos = at[0]
			b.yaw = at[1]
	for b: Building in buildings.values():
		if b.def.get("fixed", false) or _fits_here(b):
			continue
		var home := b.pos
		var found := false
		for ring in range(1, 16):
			for k in 12:
				b.pos = home + Vector2.from_angle(TAU * k / 12.0) * ring * 2.5
				if _fits_here(b):
					found = true
					break
			if found:
				break
		if not found:
			b.pos = home


func _fits_here(b: Building) -> bool:
	var tight := b.poly(0.6)
	for o: Building in buildings.values():
		if o != b and o.pos.distance_to(b.pos) < o.half.length() + b.half.length() + 1.5 and Building.overlap(tight, o.poly(0.6)):
			return false
	for r: Dictionary in roads.values():
		for i in r.pts.size() - 1:
			if b.crosses(r.pts[i], r.pts[i + 1], Geo.ROAD_W + 0.3):
				return false
	for c in b.poly():
		if not Geo.inside(c) or Geo.is_rough(c):
			return false
	return true
