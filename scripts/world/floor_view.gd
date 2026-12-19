class_name FloorView
extends RefCounted
## The goods inside one building. What a vehicle has put down comes in on the rollers of its bay. Forklifts of the house
## carry every pallet from there to the machines or to its place, from the packing cells and the places to the ways that
## lead out to the bays, and to the lorries and wagons. The stock of the simulation says how many pallets there are.
## A new pallet only comes out of a packing cell or off a lorry, and one is only used up inside a machine.

const LOOK := [0.3, 0.7, 1.2, 1.8]   ## seconds ahead, for the others on the way
const AXLE := -0.8           ## steered wheels of a house forklift
const SLOW := 1.2
const LIFT := 0.8
const FLOOR := HallFloor.FLOOR
const CART := 0.34           ## guns stand on electric platforms of this height

var rest := 0.0              ## time since the last update, see World._update_floors
var b: Building
var sim: Sim
var fleet: FleetView
var yard: YardView
var plan: BayWays
var rush := 1.0              ## they hurry when a vehicle is about to be loaded
var slots := []              ## [{p, a, z, r, h, keys, turns, hold, off}]
var feeds := []              ## [{p, a, z, keys, key, turn, t, hold}], t: 1 on the table, 0 in the machine
var packs := []              ## [{p, a, z, key, t, hold}]
var ends := []               ## inner ends of the ways of the bays: [{o: bay, dir, p, a, z, way, stand, base, hold}]
var crew := []
var carts := []              ## platforms for guns: [{key, at, yaw, path, s, slot, to: "", front, booth or home, end}]
var _grid: AStarGrid2D
var _xf := Transform3D.IDENTITY
var _still: Node3D
var _changed := true
var _think := 0.0
var _seen := -1.0
var _booth := Vector3.INF
var _last_gun := ""          ## stands in the paint booth
var _parts := []             ## parts of the floor with places for pallets
var map: FloorMap            ## how the forklifts get from place to place
var ghosts := 0.0            ## seconds that forklifts drove through each other, see _work
var lines := 0               ## ways that could not be found
var _hired := false
var _team := {}              ## {map, out: their places, task}
var _dry := DisplayServer.get_name() == "headless" and not OS.has_environment("WET")   ## tests do not wait for other threads
var _spare := []             ## [place, turn, part]: where one can let another one pass


func _init(building: Building, f: FleetView, y: YardView) -> void:
	b = building
	fleet = f
	yard = y
	sim = f.sim
	_xf = Transform3D(Basis(Vector3.UP, b.yaw), b.center())
	for e: Dictionary in HallFloor.halls().get(b.def_id, []):
		var p := Vector3(e.p[0], e.p[1], e.p[2])
		var o := {"p": p, "a": float(e.get("a", 0.0)), "z": 0}
		match e.k:
			"slot":
				o.merge({"r": e.r, "h": int(e.h), "keys": [], "turns": [], "hold": 0, "off": false, "slot_h": true})
				slots.append(o)
			"feed":
				o.merge({"keys": String(e.keys).split(" ", false), "key": "", "turn": 0.0, "t": 0.0, "hold": false})
				feeds.append(o)
			"pack":
				o.merge({"key": "", "t": 0.0, "hold": false})
				packs.append(o)
			"assembly":
				_booth = Vector3(e.at[-1], FLOOR, e.line)


# ==================================================================== ways ==
func cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int((p.x + b.half.x) / HallFloor.CELL), 0, _grid.region.size.x - 1), clampi(int((p.z + b.half.y) / HallFloor.CELL), 0, _grid.region.size.y - 1))


func _free(c: Vector2i) -> Vector2i:
	if not _grid.is_point_solid(c):
		return c
	var best := Vector2i(-1, -1)
	var near := INF
	for j in range(-5, 6):
		for i in range(-5, 6):
			var q := c + Vector2i(i, j)
			if _grid.region.has_point(q) and not _grid.is_point_solid(q) and Vector2(i, j).length() < near:
				near = Vector2(i, j).length()
				best = q
	return best


func _way(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _free(cell(from))
	var z := _free(cell(to))
	var out := PackedVector3Array()
	if a.x < 0 or z.x < 0 or not from.is_finite() or not to.is_finite():
		return out
	var pts := _grid.get_point_path(a, z)
	if pts.is_empty():
		return out
	var flat := PackedVector2Array([Vector2(from.x, from.z)])   # corners as wide as the room allows
	for i in range(1, pts.size() - 1):   # only the corners
		if (pts[i] - pts[i - 1]).normalized().dot((pts[i + 1] - pts[i]).normalized()) < 0.999:
			flat.append(pts[i])
	flat.append(Vector2(to.x, to.z))
	for radius: float in [1.6, 0.9, 0.4, 0.0]:
		var line := Way.rounded(flat, radius) if flat.size() > 2 and radius > 0.0 else flat
		if radius > 0.0 and range(1, line.size() - 1).any(func(i: int) -> bool: return _grid.is_point_solid(cell(Vector3(line[i].x, 0, line[i].y)))):
			continue
		for q in line:
			out.append(Vector3(q.x, FLOOR, q.y))
		break
	return out


## The map of the floor with the ways of the bays on it, and the places where they end.
func _survey() -> void:
	plan = BayWays.live(sim, b)
	_grid = plan.grid
	map = FloorMap.new()
	map.make(b.def_id, plan)
	var w := _grid.region.size.x
	if plan.parts.is_empty():   # the floor may fall into parts; each has its own forklifts
		var cells := PackedByteArray()
		cells.resize(w * _grid.region.size.y)
		for i in cells.size():
			cells[i] = 1 if _grid.is_point_solid(Vector2i(i % w, i / w)) else 0
		plan.parts = HallFloor.split(cells, w)
	var part := func(p: Vector2) -> int:
		if not p.is_finite():
			return 0
		var c := cell(Vector3(p.x, 0, p.y))
		return plan.parts[c.y * w + c.x]
	for i in slots.size():
		slots[i].off = plan.slots[i].off
		slots[i].z = part.call(plan.slots[i].stand)
		slots[i].off = slots[i].off or (slots[i].r != "gun" and slots[i].z == 0)
	for l: Array in [feeds, packs]:
		for q: Dictionary in l:
			q.z = part.call(plan._stand(Vector2(q.p.x, q.p.z), q.a))
	_parts = []
	for s: Dictionary in slots:
		if not s.off and s.r != "gun" and not _parts.has(s.z):
			_parts.append(s.z)
	ends = []
	var inv := _xf.affine_inverse()
	for o: Dictionary in yard.bays_of(b.id):
		for e: Dictionary in o.ends:
			ends.append({"o": o, "dir": e.dir, "p": e.p, "a": e.a, "way": e.way, "z": part.call(e.stand), "stand": e.stand, "hold": false,
				"base": ((inv * Transform3D(o.xf)).basis * YardView.lie(o.style)).get_euler().y})


## Do the people of this house bring and fetch the goods of a bay?
func serves(o: Dictionary) -> bool:
	var mine := ends.filter(func(e: Dictionary) -> bool: return e.o == o)
	return not mine.is_empty() and mine.all(func(e: Dictionary) -> bool: return _parts.has(e.z) if e.dir != "gun" else not carts.is_empty() and e.stand.is_finite())


# =================================================================== stock ==
func _gun(key: String) -> bool:
	return Fleet.is_gun(key)


func _counts(key: String) -> bool:
	return Fleet.LOADS.has(Defs.base_of(key))


func role(key: String) -> String:
	if _gun(key):
		return "gun"
	if not b.def.has("recipes"):
		return "any"
	return "out" if Defs.base_of(key) in b.def.recipes else "in"


## Pallets of each good that should be in here.
func wanted() -> Dictionary:
	var out := {}
	for k: String in b.stock:
		if _counts(k):
			out[k] = ceili(float(b.count(k)) / Fleet.pallet(k))
	var more := yard.owed(b.id)
	for k: String in more:
		out[k] = int(out.get(k, 0)) + int(more[k])
	return out


func shown() -> Dictionary:
	var out := {}
	var add := func(k: String) -> void:
		if k != "":
			out[k] = int(out.get(k, 0)) + 1
	for s: Dictionary in slots:
		for k: String in s.keys:
			add.call(k)
	for o: Dictionary in yard.bays_of(b.id):
		for w: Variant in ([o.get("into")] if o.get("into") == o.get("out") else [o.get("into"), o.get("out")]):
			if w:
				for it: Dictionary in w.items:
					if not it.out or it.back:
						for k: String in it.keys:
							add.call(k)
	for p: Dictionary in packs:
		add.call(p.key)
	for w: Dictionary in crew:
		if w.key != "" and w.keep:
			add.call(w.key)
		elif w.has("claim"):
			add.call(w.claim)
	for c: Dictionary in carts:
		add.call(c.key)
	return out


func _room(r: String, key: String, zone_id: int) -> Dictionary:
	var best := {}
	for s: Dictionary in slots:
		if s.off or s.r != r or (zone_id and s.z != zone_id) or s.keys.size() + s.hold >= s.h:
			continue
		if not s.keys.is_empty() and s.keys[0] != key:
			continue
		if s.keys.is_empty() and s.hold > 0:
			continue
		if not s.keys.is_empty():
			return s   # on top of the same
		if best.is_empty():
			best = s
	return best


## Everything stands where it belongs, as if the house had worked while nobody looked.
func snap() -> void:
	_changed = true
	for s: Dictionary in slots:
		s.keys = []
		s.turns = []
		s.hold = 0
	for l: Array in [feeds, packs, ends]:
		for q: Dictionary in l:
			q.hold = false
			if q.has("key"):
				q.key = ""
	crew = []
	carts = []
	for s: Dictionary in slots:
		if s.r == "gun":
			s.hold = 1
			carts.append({"key": "", "at": s.p, "yaw": float(s.a), "path": PackedVector3Array(), "s": 0.0, "slot": s, "to": "", "end": {}})
	for o: Dictionary in yard.bays_of(b.id):
		if o.has("list"):
			yard.settle(o)
	var want := wanted()
	for k: String in want:
		for i in want[k]:
			if _gun(k):
				for c: Dictionary in carts:
					if c.key == "":
						c.key = k
						break
				continue
			var s := _room(role(k), k, 0)
			if s.is_empty():
				break
			s.keys.append(k)
			s.turns.append(float(s.a))
	for e: Dictionary in ends:   # a gun that is about to be loaded stands outside already, or an empty one
		var soon := yard.gun_soon(e.o) if e.dir == "gun" and e.stand.is_finite() else ""
		if soon != "":
			for c: Dictionary in carts:
				if (c.key != "") == (soon == "gun") and c.to == "":
					c.to = "front"
					c.end = e
					var at := _xf.affine_inverse() * yard.gun_front(e.o)
					c.at = at.origin
					c.yaw = at.basis.get_euler().y
					break
	_hired = false
	if map.is_ready():
		_hire()


## The forklifts take their places. Not before the map is ready.
func _hire() -> void:
	map.wait()
	if _team.is_empty() or _team.map != map:
		_team = {"map": map, "out": [], "noses": [], "task": -1}   # complete from the start, two threads write into it
		var box := _team
		var l := [slots, feeds, packs, ends, _parts, plan]
		if _dry:
			_places(box, l)
		else:
			box.task = FloorMap.start(func() -> void: _places(box, l))
	if _team.task >= 0:
		if not FloorMap.done(_team.task):
			return
		FloorMap.finish(_team.task)
		_team.task = -1
	_hired = true
	for q: Array in _team.noses:
		q[0].nose = q[1]
	_spare = []
	var type := HallFloor.fork_of(b.def_id)
	for q: Array in _team.out:
		for i in q[2].size():
			var at: Vector3 = q[2][i][0]
			var turn: float = q[2][i][1]
			if i >= q[1]:
				_spare.append([at, turn, q[0]])
				continue
			crew.append({"type": type, "at": at, "yaw": turn, "steps": [], "run": {}, "ask": {}, "key": "", "keep": false, "twist": 0.0,
				"z": q[0], "lift": 0.1, "odo": 0.0, "home": at, "turn": turn, "wait": 0.0, "end": {}, "id": crew.size(), "block": {}, "aside": false, "look": 0.0, "held": false, "ghost": 0.0})


## Where the people of every part of the floor wait for work: [[part, how many, [[place, turn], ...]], ...]. On another
## thread, so it only looks at what it gets. l: slots, feeds, packs, ends, parts, plan.
func _places(box: Dictionary, l: Array) -> void:
	var type := HallFloor.fork_of(b.def_id)
	var shun := []
	for e: Dictionary in HallFloor.halls().get(b.def_id, []):
		var p := Vector2(e.p[0], e.p[2])
		match e.k:
			"walk":
				shun.append([p, Vector2(e.to[0], e.to[1]), 1.7, 9.0])
			"work", "arm":
				shun.append([p, p, 1.8 if e.k == "work" else 2.8, 6.0])
			"slot":
				shun.append([p, p, 2.4, 8.0])
			"flow":
				for i in e.pts.size() - 1:
					shun.append([Vector2(e.pts[i][0], e.pts[i][2]), Vector2(e.pts[i + 1][0], e.pts[i + 1][2]), 3.2, 4.0])
	var out := []
	var noses := []
	var on: BayWays = l[5]
	for z: int in l[4]:
		var busy := []
		for places: Array in l.slice(0, 4):
			for q: Dictionary in places:
				if q.z == z and not q.get("off", false) and q.get("r", "") != "gun" and q.get("dir", "") != "gun":
					var nose: float = HallFloor.NOSES[0] if q.has("far") else _room_at(q, box.map)
					noses.append([q, nose])
					busy.append([HallFloor.before(q, HallFloor.REACH[type], nose), float(q.a)])
		var n: int = l[3].filter(func(e: Dictionary) -> bool: return e.z == z and e.dir != "gun").size()
		n = clampi(1 + ceili(n * 0.5), 2 if l[0].size() > 8 else 1, 6)
		var spots: Array = box.map.parking(n + 4, busy, func(i: int) -> bool: return on.parts[i] == z, shun)
		if spots.is_empty() and not busy.is_empty():
			spots = [busy[0]]
		out.append([z, n, spots])
	box.noses = noses
	box.out = out


func _at(c: Vector2i) -> Vector3:
	var q := _grid.get_point_position(c)
	return Vector3(q.x, FLOOR, q.y)


# ==================================================================== jobs ==
func _reach(w: Dictionary) -> float:
	return float(HallFloor.REACH[w.type])


## How far in front of a place the forklift stops: as far as it can without standing in anything.
func _nose(o: Dictionary) -> float:
	if o.has("far"):
		return HallFloor.NOSES[0]
	if not o.has("nose"):
		map.wait()
		o.nose = _room_at(o, map)
	return o.nose


func _room_at(o: Dictionary, on: FloorMap) -> float:
	var best := INF
	var out := maxf(HallFloor.nose(b.def_id, o), HallFloor.NOSES[-1])
	for n: float in HallFloor.NOSES:
		var p := HallFloor.before(o, HallFloor.REACH[HallFloor.fork_of(b.def_id)], n)
		var c := on.cost_at(p.x, p.z, float(o.a)) + (1.35 - n) * 0.4
		if c < best - 0.01 and HallFloor.reachable(b.def_id, p):
			best = c
			out = n
	return out


## Drives to a place and does something there. height: of the forks, a number or a call. until: waits for that first,
## -1 gives up.
func _visit(w: Dictionary, o: Dictionary, height: Variant, act: Callable, up: float, until := Callable()) -> void:
	var n := _nose(o)
	w.steps.append(["go", HallFloor.before(o, _reach(w), n), float(o.a)])
	if until.is_valid():
		w.steps.append(["until", until])
	w.steps.append_array([["lift", height], ["nose", n], ["do", func() -> void:
		act.call()
		w.h = w.lift], ["lift", func() -> float: return w.h + up], ["nose", -n], ["lift", 0.2]])


## from: {place, h, take: gives back how the pallet is turned}. to: {place, h, give: gets that, until}
func _carry(w: Dictionary, key: String, from: Dictionary, to: Dictionary, keep := true) -> void:
	w.steps = []
	_visit(w, from.place, from.h, func() -> void:
		w.twist = angle_difference(w.yaw, from.take.call())
		w.key = key
		w.keep = keep
		_changed = true, 0.14)
	_bring(w, to)


func _bring(w: Dictionary, to: Dictionary) -> void:
	_visit(w, to.place, to.h, func() -> void:
		var k: String = w.key
		w.key = ""
		w.keep = false
		w.end = {}
		to.give.call(k, w.yaw + w.twist)
		_changed = true, -0.04, to.get("until", Callable()))


func _top(s: Dictionary) -> float:
	var h := float(s.p.y) - FLOOR
	for k: String in s.keys:
		h += fleet.height(k)
	return h


func _to_slot(key: String, zone_id: int) -> Dictionary:
	var s := _room(role(key), key, zone_id)
	if s.is_empty():
		return {}
	return {"place": s, "h": func() -> float: return _top(s), "give": func(k: String, yaw: float) -> void:
		s.hold -= 1
		s.keys.append(k)
		s.turns.append(yaw)}


func _from_slot(s: Dictionary) -> Dictionary:
	return {"place": s, "h": _top(s) - fleet.height(s.keys[-1]), "take": func() -> float:
		s.keys.pop_back()
		s.hold = 0
		return s.turns.pop_back()}


func _from_pack(p: Dictionary) -> Dictionary:
	return {"place": p, "h": float(p.p.y) - FLOOR, "take": func() -> float:
		p.key = ""
		p.hold = false
		return float(p.a)}


## The upper pallet at the end of a way, what came in or what has to go back.
func _from_end(e: Dictionary, it: Dictionary) -> Dictionary:
	var h: float = e.p.y - FLOOR
	for i in it.keys.size() - 1:
		h += fleet.height(it.keys[i])
	return {"place": e, "h": h, "take": func() -> float:
		e.hold = false
		return float(e.base) + float(e.way.take(it)[1])}


func _to_feed(key: String, zone_id: int) -> Dictionary:
	for f: Dictionary in feeds:
		if f.key == "" and not f.hold and f.z == zone_id and f.keys.has(key):
			return {"place": f, "h": float(f.p.y) - FLOOR, "give": func(k: String, yaw: float) -> void:
				f.hold = false
				f.key = k
				f.turn = yaw
				f.t = 1.0}
	return {}


func _to_dock(key: String) -> Dictionary:
	var d := _dock(key, "load")
	return {} if d.is_empty() else {"place": d, "h": float(d.p.y) - FLOOR, "give": func(_k: String, _yaw: float) -> void: pass}


## What waits at the end of a way for a forklift.
func _waits(e: Dictionary) -> Dictionary:
	if e.hold or e.way == null:
		return {}
	return e.way.ready() if e.dir == "in" else e.way.returned()


## Where a forklift gets a pallet of this good from: out of a packing cell, off the rollers or from its place.
func _source(w: Dictionary, key: String) -> Dictionary:
	var best := {}
	var near := INF
	for p: Dictionary in packs:
		if p.key == key and p.t >= 1.0 and not p.hold and p.z == w.z and w.at.distance_to(p.p) < near:
			near = w.at.distance_to(p.p)
			best = p
	for e: Dictionary in ends:
		if e.z == w.z and w.at.distance_to(e.p) < near:
			var it := _waits(e)
			if not it.is_empty() and it.keys[-1] == key:
				near = w.at.distance_to(e.p)
				best = e
	for s: Dictionary in slots:
		if s.z == w.z and s.hold == 0 and not s.keys.is_empty() and s.keys[-1] == key and w.at.distance_to(s.p) + 4.0 < near:
			near = w.at.distance_to(s.p) + 4.0
			best = s
	if best.is_empty():
		return {}
	if best.has("slot_h"):
		best.hold = 1
		return _from_slot(best)
	best.hold = true
	return _from_end(best, _waits_now(best)) if best.has("way") else _from_pack(best)


func _waits_now(e: Dictionary) -> Dictionary:
	return e.way.ready() if e.dir == "in" else e.way.returned()


## The tail of a lorry in its stall, or the door of a wagon.
func _dock(key: String, state: String) -> Dictionary:
	if b.role in ["truck_depot", "raw_yard"]:
		for v: Rig in sim.transport.traffic.rigs.values():
			if v.type == "lorry" and v.owner == b.id and v.state == state and (state != "load" or v.total(key) > 0):
				var q := v.pose()
				var l := b.to_local(Vector2(q.x, q.y) - Vector2.from_angle(q.z) * 1.0)
				var dir := Vector2.from_angle(q.z).rotated(b.yaw)
				return {"p": Vector3(l.x, FLOOR + FleetView.BED, l.y), "a": atan2(-dir.x, -dir.y), "far": true}
	elif b.role == "rail_station" and state == "load" and sim.train.state == "load":
		for i in sim.train.cars.size():
			if sim.train.put[i] == key and sim.train.cars[i] == "box":
				var w := sim.trains.wagon(i)
				var l := b.to_local(Vector2(w.x, w.z))
				return {"p": Vector3(l.x, w.y + RailView.FLOOR, l.y + 0.8), "a": 0.0, "far": true}
	return {}


func _plan() -> void:
	var want := wanted()
	var have := shown()
	# how far the people are behind: then they drive faster
	var behind := 0.0
	for e: Dictionary in ends:
		if e.dir == "out":
			behind += maxf(0.0, (e.o.list.size() - e.o.given) * 14.0 - e.o.t)
	rush = clampf(1.0 + behind / 30.0, 1.0, 1.8)
	for i in crew.size():
		if crew[i].steps.is_empty() and _find_job(crew[i], i, want, have):
			have = shown()
	# finished goods come out of the packing cells
	for k: String in want:
		var lack: int = want[k] - int(have.get(k, 0))
		if lack > 0 and role(k) == "out":
			for p: Dictionary in packs:
				if p.key == "" and lack > 0:
					p.key = k
					p.t = 0.0
					p.hold = false
					lack -= 1
	_plan_carts()


func _find_job(w: Dictionary, index: int, want: Dictionary, have: Dictionary) -> bool:
	if w.key != "":   # what it carries is no longer wanted there
		var to := _to_slot(w.key, w.z)
		if to.is_empty():
			return false
		to.place.hold += 1
		w.steps = []
		_bring(w, to)
		return true
	var jobs := [_bring_out, _fetch_in] if index % 2 == 0 or rush > 1.0 else [_fetch_in, _bring_out]
	for j: Callable in jobs:
		if j.call(w, want, have):
			return true
	for p: Dictionary in packs:
		if p.key != "" and p.t >= 1.0 and not p.hold and p.z == w.z:
			var to := _to_slot(p.key, w.z)
			if not to.is_empty():
				to.place.hold += 1
				p.hold = true
				_carry(w, p.key, _from_pack(p), to)
				return true
	if b.role == "raw_yard":   # off the lorry of the supplier
		for k: String in want:
			if want[k] > int(have.get(k, 0)):
				var d := _dock(k, "unload")
				var to := _to_slot(k, w.z) if not d.is_empty() else {}
				if not to.is_empty():
					to.place.hold += 1
					_carry(w, k, {"place": d, "h": FleetView.BED, "take": func() -> float: return w.yaw}, to)
					w.claim = k   # or a second forklift would come for it
					return true
	for k: String in have:
		if _gun(k) or int(have[k]) <= int(want.get(k, 0)):
			continue
		var to := _to_feed(k, w.z) if role(k) == "in" else _to_dock(k)
		if to.is_empty():
			continue
		for s: Dictionary in slots:
			if s.z == w.z and s.hold == 0 and not s.keys.is_empty() and s.keys[-1] == k:
				s.hold = 1
				to.place.hold = true
				_carry(w, k, _from_slot(s), to, false)
				have[k] = int(have[k]) - 1
				return true
	if w.at.distance_to(w.home) > 1.0:
		w.steps = [["go", w.home, w.turn]]
	return false


## What has to stand at the front of a bay goes to the beginning of its way.
func _bring_out(w: Dictionary, _want: Dictionary, _have: Dictionary) -> bool:
	var outs := ends.filter(func(e: Dictionary) -> bool: return e.dir == "out" and e.z == w.z and e.o.given < e.o.list.size())
	outs.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.o.t < y.o.t)
	for e: Dictionary in outs:
		var o: Dictionary = e.o
		var i: int = o.given
		var next: String = o.list[i]
		for c: Dictionary in crew:
			if c.end == e:
				i += 1
		if i >= o.list.size() or i - int(o.given) > 2 or range(o.given, i + 1).any(func(j: int) -> bool: return o.list[j] != next):
			continue   # only the same goods come on two forklifts at once, or they would be mixed up
		var from := _source(w, next)
		if from.is_empty():
			continue
		_carry(w, next, from, {"place": e,
			"h": func() -> float:
				var h: float = e.p.y - FLOOR
				if int(o.given) % int(YardView.PER[o.type]) and not o.out.items.is_empty():
					for k: String in o.out.items[-1].keys:
						h += fleet.height(k)
				return h,
			"until": func() -> int:
				if o.given >= o.list.size() or o.list[o.given] != next:
					return -1
				return 1 if yard.can_give(o) else 0,
			"give": func(_k: String, yaw: float) -> void:
				if o.given < o.list.size():
					yard.give(o, angle_difference(float(e.base), yaw))})
		w.end = e
		return true
	return false


## What came in on a way goes to the machines that wait for it, or to its place.
func _fetch_in(w: Dictionary, want: Dictionary, have: Dictionary) -> bool:
	for e: Dictionary in ends:
		if e.z != w.z or e.dir == "gun":
			continue
		var it := _waits(e)
		if it.is_empty():
			continue
		var k: String = it.keys[-1]
		var to := {}
		var eaten := role(k) == "in" and int(have.get(k, 0)) > int(want.get(k, 0))
		if eaten:
			to = _to_feed(k, w.z)
		if to.is_empty():
			eaten = false
			to = _to_slot(k, w.z)
			if to.is_empty():
				continue
			to.place.hold += 1
		else:
			to.place.hold = true
		e.hold = true
		_carry(w, k, _from_end(e, it), to, not eaten)
		return true
	return false


# =================================================================== carts ==
## Guns ride on flat electric platforms. Every place for a gun has its own one. It takes the gun out of the paint booth
## and brings it to the front of the bay, or stands there empty when the crane is about to set one down.
func _plan_carts() -> void:
	for e: Dictionary in ends:
		if e.dir != "gun" or not e.stand.is_finite():
			continue
		var need := yard.gun_need(e.o)
		var on := carts.filter(func(c: Dictionary) -> bool: return c.end == e)
		if on.is_empty():
			if need == "":
				continue
			var best := {}
			for c: Dictionary in carts:
				if c.to == "" and (c.key != "") == (need == "gun") and (best.is_empty() or c.slot.is_empty() or (not best.slot.is_empty() and c.at.distance_to(e.p) < best.at.distance_to(e.p))):
					best = c
			if not best.is_empty():
				best.to = "front"
				best.end = e
				best.path = _way(best.at, Vector3(e.stand.x, FLOOR, e.stand.y))
				if best.path.is_empty():
					best.path = PackedVector3Array([best.at])
				var line: PackedVector3Array = e.o.guns
				for i in range(line.size() - 1, -1, -1):
					best.path.append(_on_floor(line[i]))
				best.s = 0.0
		elif on[0].to == "front" and (need == "" or (on[0].key != "") != (need == "gun")):
			var c: Dictionary = on[0]
			var line := PackedVector3Array()
			for q: Vector3 in e.o.guns:
				line.append(_on_floor(q))
			if not c.path.is_empty():   # on its way out, back from where it is
				line = PackedVector3Array([c.at])
			var home: Vector3 = c.slot.p if not c.slot.is_empty() else _booth
			line.append_array(_way(line[-1], home))
			line.append(home)
			c.path = line
			c.s = 0.0
			c.to = "home"
	if _booth != Vector3.INF and b.role == "artillery_plant" and not carts.any(func(c: Dictionary) -> bool: return c.to == "booth"):
		for c: Dictionary in carts:
			if c.to == "" and c.key == "" and not c.slot.is_empty():
				c.to = "booth"
				c.path = _way(c.at, _booth)
				c.path.append(_booth)
				c.s = 0.0
				break


func _on_floor(p: Vector3) -> Vector3:
	var q := _xf.affine_inverse() * p
	return Vector3(q.x, FLOOR, q.z)


## A gun is painted. Its platform stands under it; when all are on the road another one comes out of the booth.
func _gun_done(key: String) -> void:
	for c: Dictionary in carts:
		if c.to == "booth" and c.path.is_empty():
			c.key = key
			c.to = "home"
			c.path = _way(c.at, c.slot.p)
			c.path.append(c.slot.p)
			c.s = 0.0
			return
	carts.append({"key": key, "at": _booth, "yaw": PI * 1.5, "path": PackedVector3Array(), "s": 0.0, "slot": {}, "to": "", "end": {}})


## The platform that stands at the front of a bay, nothing when none is there.
func cart_at(o: Dictionary) -> Dictionary:
	for c: Dictionary in carts:
		if c.to == "front" and c.end.o == o and c.path.is_empty():
			return c
	return {}


## The crane takes a gun from its platform. Returns where it stood, nothing when none is there.
func lift_gun(key: String) -> Dictionary:
	for c: Dictionary in carts:
		if c.key == key and c.to == "":
			c.key = ""
			return {"at": c.at, "yaw": c.yaw}
	return {}


func _move_carts(k: float) -> void:
	for i in range(carts.size() - 1, -1, -1):
		var c: Dictionary = carts[i]
		if c.path.is_empty():
			if c.to == "" and not c.slot.is_empty():
				var a := float(c.slot.a)
				c.yaw = rotate_toward(c.yaw, a if absf(angle_difference(c.yaw, a)) < PI / 2 else a + PI, k * 0.5)
			elif c.to == "front":
				c.yaw = rotate_toward(c.yaw, (_xf.affine_inverse() * yard.gun_front(c.end.o)).basis.get_euler().y, k * 0.8)
			continue
		c.s += k * YardView.CART_SPEED * (1.5 if c.to == "front" else 1.2)
		var l := Geo.length3(c.path)
		var r := RangeShow.along_path(c.path, c.s / maxf(l, 0.01))
		c.at = r[0]
		if r[1].length() > 0.5:
			var a := atan2(-r[1].x, -r[1].z)
			if c.to != "front" and absf(angle_difference(c.yaw, a)) > PI / 2:   # it drives both ways
				a += PI
			c.yaw = rotate_toward(c.yaw, a, k * 0.9)
		if c.s >= l:
			c.path = PackedVector3Array()
			if c.to == "home":
				c.to = ""
				c.end = {}
				if c.slot.is_empty() and c.key == "":
					carts.remove_at(i)


# ================================================================= picture ==
func is_old() -> bool:
	return plan == null or (yard.marks.get(b.id) != plan and yard.marks.has(b.id)) or ends.size() != yard.bays_of(b.id).reduce(func(n: int, o: Dictionary) -> int: return n + o.ends.size(), 0)


## k: seconds of the game since the last picture. now: to see how long nobody has looked.
func update(k: float, now: float) -> void:
	if is_old():
		_survey()
		snap()
	if _seen < 0.0 or now - _seen > 2.0:
		snap()
	_seen = now
	if not _hired and map.is_ready():
		_hire()
	_think -= k
	if _booth != Vector3.INF and b.role == "artillery_plant":
		var last: String = b.line[-1] if not b.line.is_empty() else ""
		if last == "" and _last_gun != "":
			_gun_done(_last_gun)
		_last_gun = last
	if _think <= 0.0:
		_think = 0.4
		_plan()
	for p: Dictionary in packs:
		if p.key != "":
			p.t = minf(1.0, float(p.t) + k * 0.5)
	for f: Dictionary in feeds:
		if f.key != "":
			f.t -= k * 0.5
			if f.t <= 0.0:
				f.key = ""
	for i in crew.size():
		_work(crew[i], k)
	_move_carts(k)
	_draw(k)


func _work(w: Dictionary, k: float) -> void:
	var left := k
	var guard := 0
	while left > 0.0001 and not w.steps.is_empty() and guard < 12:
		guard += 1
		var st: Array = w.steps[0]
		var done := false
		match st[0]:
			"go":
				if w.run.is_empty():
					if w.ask.is_empty() or not is_same(w.ask.step, st):
						w.ask = map.ask(w.at, w.yaw, st[1], st[2], _standing(w))
						w.ask.step = st
					if not map.told(w.ask, _dry):   # a driver looks around for a moment
						left = 0.0
						continue
					w.run = w.ask.out
					w.ask = {}
					if w.run.has("lost"):
						lines += 1
				if _held(w, left):
					left = 0.0
					continue
				var was: Vector3 = w.at
				var run: Dictionary = w.run
				run.now = minf(run.now + left * rush, run.t[-1])
				var q := FloorMap.pose(run, run.now)
				w.at = q[0]
				w.yaw = q[1]
				var d: Vector3 = w.at - was
				w.odo += d.length() * (1.0 if d.dot(HallFloor.ahead(w.yaw)) >= 0.0 else -1.0)
				left = 0.0
				if run.now >= run.t[-1]:
					w.run = {}
					w.yaw = wrapf(w.yaw, -PI, PI)
					w.aside = false
					done = true
			"until":
				var go: int = st[1].call()
				if go < 0:
					w.steps = []
					w.end = {}
					return
				done = go > 0
				left = left if done else 0.0
			"lift":
				var h: float = st[1].call() if st[1] is Callable else st[1]
				var d: float = h - w.lift
				var t := minf(left, absf(d) / (LIFT * rush))
				w.lift += signf(d) * t * LIFT * rush
				left -= t
				done = absf(h - w.lift) < 0.005
			"nose":
				if _held(w, left):
					left = 0.0
					continue
				var rest: float = st[1]
				var t := minf(left, absf(rest) / (SLOW * rush))
				var go := signf(rest) * t * SLOW * rush
				w.at += HallFloor.ahead(w.yaw) * go
				w.odo += go
				st[1] = rest - go
				left -= t
				done = absf(st[1]) < 0.002
			"do":
				w.erase("claim")
				st[1].call()
				done = true
		if done:
			w.steps.pop_front()


func _standing(w: Dictionary, all := false) -> Array:
	var out := []
	for o: Dictionary in crew:
		if o != w and (o.steps.is_empty() or (all and (o.wait > 0.3 or o.run.is_empty()))):
			out.append([o.at, o.yaw])
	return out


## Who drives first.
func _rank(w: Dictionary) -> int:
	return int(w.id) - (100 if w.aside else 0)


## Where it will be in some seconds: [place, turn].
func _later(w: Dictionary, t: float) -> Array:
	if not w.run.is_empty():
		return FloorMap.pose(w.run, w.run.now + t * rush)
	if not w.steps.is_empty() and w.steps[0][0] == "nose":
		var rest: float = w.steps[0][1]
		return [w.at + HallFloor.ahead(w.yaw) * signf(rest) * minf(absf(rest), SLOW * rush * t), w.yaw]
	return [w.at, w.yaw]


## Does it wait for another forklift, for a gun or at the line while the vehicles move on?
func _held(w: Dictionary, k: float) -> bool:
	if w.ghost > 0.0:
		w.ghost -= k
		return false
	w.look -= k
	if w.look <= 0.0:
		w.look = 0.12
		w.held = _blocked(w)
	if not w.held:
		w.wait = 0.0
		return false
	w.wait += k
	if w.wait > 1.0 and not w.block.is_empty() and fmod(w.wait, 1.0) < k:
		_give_way(w, w.block)
	if w.wait > 14.0:   # nobody finds a way out: better through each other than for ever
		w.wait = 0.0
		w.ghost = 2.5
		ghosts += 2.5
	return true


func _blocked(w: Dictionary) -> bool:
	w.block = {}
	var next := []
	for t: float in LOOK:
		next.append(_later(w, t))
	for o: Dictionary in crew:
		if o == w or o.at.distance_squared_to(w.at) > 90.0:
			continue
		if FloorMap.touch(w.at, w.yaw, o.at, o.yaw, 1.2):   # too near already: only away from each other
			if next[1][0].distance_to(o.at) < w.at.distance_to(o.at) - 0.02:
				w.block = o
				return true
			continue
		var first: bool = _rank(o) < _rank(w) and (not o.run.is_empty() or (not o.steps.is_empty() and o.steps[0][0] == "nose"))
		for i in LOOK.size():
			var hit: bool = FloorMap.touch(next[i][0], next[i][1], o.at, o.yaw, 1.25)
			if not hit and first and not o.held:
				var q := _later(o, LOOK[i])
				hit = FloorMap.touch(next[i][0], next[i][1], q[0], q[1], 1.25)
			if hit:
				w.block = o
				return true
	for c: Dictionary in carts:   # guns have the right of way
		if not c.path.is_empty() and next[2][0].distance_to(c.at) < 4.2 and w.at.distance_to(c.at) > 4.0:
			return true
	if _booth != Vector3.INF and not b.line.is_empty() and b.working and b.progress < 0.36:
		var p: Vector3 = next[2][0]
		return absf(p.z - _booth.z) < 3.4 and absf(w.at.z - _booth.z) > 3.2 and p.x < _booth.x + 6.0
	return false


## Two are in each other's way: one drives round the other, or one goes aside.
func _give_way(w: Dictionary, o: Dictionary) -> void:
	if not w.run.is_empty():
		var st: Array = w.steps[0]
		var round_ := map.drive(w.at, w.yaw, st[1], st[2], _standing(w, true))
		if not round_.is_empty() and round_.t[-1] < w.run.t[-1] - w.run.now + 14.0:
			w.run = round_
			w.look = 0.0
			return
	if o.steps.is_empty() or (o.wait > 0.5 and not o.aside and _rank(w) < _rank(o)):
		_step_aside(o, w)
	elif w.wait > 3.0 and not w.run.is_empty() and not w.aside and o.wait > 0.5:
		_step_aside(w, o)


func _step_aside(o: Dictionary, w: Dictionary) -> void:
	if not o.steps.is_empty() and o.steps[0][0] != "go":
		return
	var best := []
	var near := INF
	for q: Array in _spare + crew.map(func(c: Dictionary) -> Array: return [c.home, c.turn, c.z]):
		if q[2] != o.z or q[0].distance_to(o.at) > near or q[0].distance_to(o.at) < 1.0:
			continue
		if crew.any(func(c: Dictionary) -> bool: return c != o and FloorMap.touch(c.at, c.yaw, q[0], q[1], 1.2)):
			continue
		if not w.run.is_empty() and range(0, w.run.p.size(), 3).any(func(i: int) -> bool: return FloorMap.touch(w.run.p[i], w.run.y[i], q[0], q[1], 1.2)):
			continue
		near = q[0].distance_to(o.at)
		best = q
	if best.is_empty():
		return
	var run := map.drive(o.at, o.yaw, best[0], best[1], _standing(o, true))
	if run.is_empty():
		return
	o.steps.push_front(["go", best[0], best[1]])
	o.run = run
	o.ask = {}
	o.aside = true
	o.wait = 0.0
	o.look = 0.0


# ================================================================= drawing ==
## Is there nothing to prepare before it can be drawn?
func is_settled() -> bool:
	return _hired and _seen >= 0.0 and not is_old()


func draw() -> void:
	_draw(0.0)


func _draw(_k: float) -> void:
	if _changed:
		_changed = false
		_draw_still()
	for w: Dictionary in crew:
		_draw_fork(w)
	for p: Dictionary in packs:
		if p.key != "":
			fleet.goods(p.key, _xf * Transform3D(Basis(Vector3.UP, p.a), p.p + HallFloor.ahead(p.a) * (1.0 - p.t) * 1.9))
	for f: Dictionary in feeds:
		if f.key != "":
			fleet.goods(f.key, _xf * Transform3D(Basis(Vector3.UP, f.turn), f.p + HallFloor.ahead(f.a) * (1.0 - f.t) * 1.9))


func draw_carts() -> void:
	for c: Dictionary in carts:
		var at := _xf * Transform3D(Basis(Vector3.UP, c.yaw), c.at)
		fleet.put("gun_cart", "body", at)
		if c.key != "":
			fleet.goods(c.key, at.translated_local(Vector3(0, CART, 0)))


func _draw_still() -> void:
	if _still:
		_still.queue_free()
	_still = Node3D.new()
	_still.transform = _xf
	fleet.add_child(_still)
	var xfs := {}
	for s: Dictionary in slots:
		var y := 0.0
		for i in s.keys.size():
			var k: String = s.keys[i]
			var at := Transform3D(Basis(Vector3.UP, s.turns[i]), s.p + Vector3(0, y, 0))
			xfs.get_or_add("empty_pallet", []).append(at)
			xfs.get_or_add("item_" + Defs.base_of(k), []).append(at.translated_local(Vector3(0, FleetView.PALLET, 0)))
			y += fleet.height(k)
	for id: String in xfs:
		Models.multi(id, xfs[id], _still, false)


func _draw_fork(w: Dictionary) -> void:
	var id: String = FleetView.MODEL[w.type]
	var wheels: Array = FleetView.WHEELS[w.type]
	var xf := _xf * Transform3D(Basis(Vector3.UP, w.yaw), w.at)
	fleet.put(id, "body", xf, fposmod(w.odo, TAU * wheels[2]))
	for side: float in [-1.0, 1.0]:
		fleet.put(id, "steer", xf.translated_local(Vector3(wheels[0] * side, wheels[1], -AXLE)), fposmod(w.odo / wheels[1] * 0.2, TAU * 0.2))
	fleet.put(id, "rail", xf.translated_local(fleet._parts(id)["rail"].at.origin))
	fleet.put(id, "mast", xf.translated_local(Vector3(0, maxf(0.0, w.lift - 0.2) * 0.5, 0)))
	fleet.put(id, "forks", xf.translated_local(Vector3(0, w.lift - 0.06, 0)))
	if w.key != "":
		fleet.goods(w.key, xf * Transform3D(Basis(Vector3.UP, w.twist), Vector3(0, w.lift, -_reach(w))))


func clear() -> void:
	crew = []
	_hired = false
	carts = []
	if _still:
		_still.queue_free()
		_still = null
	_seen = -1.0
