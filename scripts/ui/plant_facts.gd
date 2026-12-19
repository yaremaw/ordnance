class_name PlantFacts
extends RefCounted
## What the interface knows about the plant beyond the plain numbers: how busy a building has been, how much of a good is
## made and needed, why something stands still and what helps. Only reads the simulation. The HUD keeps it up to date.
##
## A finding is {text, at: building to look at, bad: 2 alarm, 1 warning, 0 note, act: text of the button, do: [what, ...]};
## Hud.act(do) carries it out. Empty means nothing is wrong.

const DAYS := 12           ## length of the little curves
const MEMORY := 2.5        ## days over which a share of work is averaged

## Where a good is made: depth in the flow sheet, from left to right.
const DEPTH := {"steel": 0, "chemicals": 0, "electronics": 0, "parts": 1, "explosives": 1, "castings": 1, "engine": 2}

var sim: Sim
var busy := {}             ## building id -> share of the time at work, 0..1
var past := {}             ## building id -> units a day, the last days
var sold := {}             ## product -> units delivered a day, averaged
var _today := {}
var _hauls := {}           ## [route id, good] -> [when, result], following a road takes a while
var _ways := {}            ## good -> its connections, for the picture _ways_at
var _ways_at := -1
var _pace := {}            ## building id -> units a day, averaged
var _had := {}             ## yard id -> goods sent until the last look
var _made := {}            ## good -> made until the last look
var _gone := {}            ## product -> delivered until this morning
var _last := 0.0
var _day := 0


func _init(s: Sim) -> void:
	sim = s
	_last = s.day
	_day = int(s.day)
	_gone = s.delivered.duplicate()
	_made = s.made.duplicate()


## A few times a second. Costs about as much as one panel.
func tick() -> void:
	var d := sim.day - _last
	if d <= 0.0:
		return
	_last = sim.day
	if int(sim.day) != _day:
		_day = int(sim.day)
		for id: int in _today:
			var l: PackedFloat32Array = past.get(id, PackedFloat32Array())
			l.append(_today[id])
			past[id] = l.slice(maxi(0, l.size() - DAYS))
		_today = {}
		for p: String in sim.delivered:
			var n := float(sim.delivered[p]) - float(_gone.get(p, 0))
			sold[p] = lerpf(sold.get(p, n), n, 0.4)
		_gone = sim.delivered.duplicate()
	var k := 1.0 - exp(-d / MEMORY)
	var share := {}            # good -> [[building, its part of the work]]
	for b: Building in sim.buildings.values():
		if b.role == "raw_yard":
			var now := 0
			for r: Dictionary in sim.transport.of_building(b.id):
				now += int(r.sent)
			_count(b, maxf(0.0, now - float(_had.get(b.id, now))), d, k)
			_had[b.id] = now
		elif b.recipe != "":
			var on := 1.0 if b.status in ["ok", "low_power"] else 0.0
			busy[b.id] = lerpf(busy.get(b.id, on), on, k)
			if not share.has(b.recipe):
				share[b.recipe] = []
			share[b.recipe].append([b, rate(b) * on + 0.001])
	for key: String in share:   # the simulation counts what is made of each good, not where
		var n := float(sim.made.get(key, 0)) - float(_made.get(key, 0))
		var all := 0.0
		for e: Array in share[key]:
			all += e[1]
		for e: Array in share[key]:
			_count(e[0], n * e[1] / all, d, k)
	_made = sim.made.duplicate()


func _count(b: Building, units: float, d: float, k: float) -> void:
	_today[b.id] = float(_today.get(b.id, 0.0)) + units
	_pace[b.id] = lerpf(_pace.get(b.id, _guess(b)), units / d, k)


## Units a day before anything has been seen.
func _guess(b: Building) -> float:
	if b.role != "raw_yard":
		return most(b) if b.status in ["ok", "low_power"] else 0.0
	var n := 0.0
	for r: Dictionary in sim.transport.of_building(b.id):
		n += float(r.flow)
	return n


# =============================================================== one building ==
## Units a day while it works.
static func rate(b: Building, speed := -1.0) -> float:
	if b.recipe == "":
		return 0.0
	var r: Dictionary = b.rec
	var sp := b.speed if speed < 0.0 else speed
	if b.role in ["machine_shop", "engine_works", "chem_plant"]:
		sp *= Defs.PACES[b.pace][1]
	elif b.role == "foundry" and speed < 0.0:
		sp *= 0.35 + 0.65 * b.heat
	return Defs.DAY / float(r.time) * int(r.out) * sp


## Units a day with all its workers, power and material.
func most(b: Building) -> float:
	var sp := sim.productivity() * (1.0 + 0.1 * b.stars()) * (1.0 + 0.4 * (b.level - 1)) * (1.1 if b.road_link else 1.0) * sim.mod("speed") * (1.0 + sim.aid(b, "speed"))
	if b.role == "raw_yard":
		return Defs.DAY * sp / (0.75 if b.import_kind != "electronics" else 2.2)
	return rate(b, sp) if b.active else 0.0


## Units a day it really made of late.
func output(b: Building) -> float:
	return _pace.get(b.id, _guess(b))


## Units a day, the last days and today so far, for the little curve.
func curve(b: Building) -> PackedFloat32Array:
	var l: PackedFloat32Array = past.get(b.id, PackedFloat32Array())
	var part := sim.day - int(sim.day)
	if part > 0.3 or l.is_empty():
		l = l + PackedFloat32Array([float(_today.get(b.id, 0.0)) / maxf(part, 0.3)])
	return l


# =================================================================== goods ==
static func depth(key: String) -> int:
	return DEPTH.get(key, 3)


## Everything that goes into a product, the raw material first.
static func tree(product: String) -> Array:
	var out := []
	var q := [product]
	while not q.is_empty():
		var k: String = q.pop_front()
		if k in out:
			out.erase(k)
		out.append(k)
		if Defs.RECIPES.has(k):
			q.append_array(Defs.recipe(Defs.BUILDINGS[maker_of(k)], k).in.keys())
	out.reverse()
	return out


## The kind of building that brings a good into the plant.
static func maker_of(key: String) -> String:
	if key in Defs.RAW:
		return Company.pick("raw_yard")
	for id: String in Defs.BUILDINGS:
		if key in Defs.BUILDINGS[id].get("recipes", []):
			return Company.pick(Company.role_of(id), key)
	return ""


func makers(key: String) -> Array:
	return sim.buildings.values().filter(func(b: Building) -> bool:
		return b.import_kind == key if b.role == "raw_yard" else Defs.base_of(b.recipe) == key and b.def.has("recipes"))


## Buildings that could make it but make something else now.
func others(key: String) -> Array:
	return sim.buildings.values().filter(func(b: Building) -> bool: return key in b.def.get("recipes", []) and b.recipe != key)


func users(key: String) -> Array:
	return sim.buildings.values().filter(func(b: Building) -> bool: return b.recipe != "" and b.rec.in.has(key))


## The numbers of one stage, units a day: {key, makers, made, most, need, used, stock, busy, ordered, rush}.
func stage(key: String) -> Dictionary:
	var s := {"key": key, "makers": makers(key), "made": 0.0, "most": 0.0, "need": 0.0, "used": 0.0, "stock": 0, "ordered": 0, "busy": 0.0}
	for b: Building in s.makers:
		s.made += output(b)
		s.most += most(b)
	for b: Building in users(key):
		var r: Dictionary = b.rec
		s.need += most(b) / int(r.out) * int(r.in[key])
		s.used += output(b) / int(r.out) * int(r.in[key])
	for b: Building in sim.buildings.values():
		for k: String in b.stock:
			if Defs.base_of(k) == key and (b in s.makers or b.role in ["warehouse", "truck_depot", "rail_station"]):
				s.stock += int(b.stock[k])
	if Defs.PRODUCTS.has(key):
		for it: Dictionary in sim._demand_items():
			if it.base == key:
				s.ordered += maxi(0, int(it.need) - int(it.done))
		for o: Dictionary in sim.orders:
			for it: Dictionary in o.items:
				if it.base == key:
					s.need += (int(it.need) - int(it.done)) / maxf(0.5, float(o.deadline) - sim.day)
	s.busy = clampf(s.made / s.most, 0.0, 1.0) if s.most > 0.0 else 0.0
	return s


## Units of a good that a connection carries a day and could carry: [now, most].
func haul(r: Dictionary, key: String) -> Array:
	var old: Array = _hauls.get([r.id, key], [])
	if not old.is_empty() and Time.get_ticks_msec() - int(old[0]) < 2000:
		return old[1]
	var h := _haul(r, key)
	_hauls[[r.id, key]] = [Time.get_ticks_msec(), h]
	return h


func _haul(r: Dictionary, key: String) -> Array:
	var t := sim.transport
	var rigs := t.rigs_of(r.id).size()
	if r.error != "" or rigs == 0 or r.bays[0].is_empty() or r.bays[1].is_empty():
		return [0.0, 0.0]
	var way: Array = t._leg(r.type, r.bays[0][0], r.bays[1][0], 1)
	if way.is_empty():
		return [float(r.flow), 0.0]
	var spec: Dictionary = Fleet.TYPES[r.type]
	var pace := 0.0
	var m: Dictionary = way[0].metres()
	var all := 0.0
	for id: int in m:
		if sim.roads.has(id):
			pace += m[id] * Fleet.pace(r.type, sim.roads[id].kind)
			all += m[id]
	pace = pace / all if all > 0.0 else 1.0
	var round_trip: float = 2.0 * way[0].length / (float(spec.speed) * pace * 0.8) + 2.0 * Transport.handling(r.type, spec.pallets) + 8.0
	return [float(r.flow), rigs * float(spec.pallets) * Fleet.pallet(key) * Defs.DAY / round_trip]


## Connections that bring a good to its users, over the warehouse or straight: [route, from, to].
func ways(key: String) -> Array:
	if _ways_at != Engine.get_process_frames():
		_ways_at = Engine.get_process_frames()
		_ways = {}
	if _ways.has(key):
		return _ways[key]
	var out := []
	_ways[key] = out
	for r: Dictionary in sim.transport.routes.values():
		for e: Array in [[r.a, r.b], [r.b, r.a]]:
			var a: Building = sim.buildings[e[0]]
			var b: Building = sim.buildings[e[1]]
			var gives: bool = a.role == "warehouse" or (a.import_kind == key if a.role == "raw_yard" else a.recipe == key)
			var takes: bool = b.role == "warehouse" or (b.role in ["truck_depot", "rail_station"] and sim.wants(b, key)) or (b.recipe != "" and b.rec.in.has(key))
			if gives and takes and not (b.role == "warehouse" and not sim.wants(b, key)):
				out.append([r, a, b])
	return out


# ================================================================== causes ==
static func _the(b: Building) -> String:
	return "The " + b.def.name


static func _good(key: String) -> String:
	return Defs.item_name(Defs.base_of(key)).to_lower()


func _build(def_id: String, text: String) -> Dictionary:
	if not Defs.BUILDINGS[def_id].has("recipes"):
		def_id = Company.pick(Company.role_of(def_id))
	if not sim.unlock(def_id):
		return {"text": "%s The %s is for a %s." % [text, Defs.BUILDINGS[def_id].name, Company.STAGES[Company.stage_of(def_id)].name.to_lower()], "at": 0, "bad": 1, "act": "", "do": []}
	return {"text": text, "at": 0, "bad": 2, "act": "Build " + Defs.BUILDINGS[def_id].name, "do": ["build", def_id]}


## The smallest generator that covers a need.
func _generator(need: float) -> String:
	for id: String in ["diesel_generator", "diesel_station"]:
		if Defs.BUILDINGS[id].supply >= need and sim.unlock(id):
			return id
	return Company.pick("power_plant")


## Why a building does not work, followed back to where it starts.
func cause(b: Building, seen := []) -> Dictionary:
	if b.id in seen:
		return {}
	seen = seen + [b.id]
	var show := {"at": b.id, "act": "Show", "do": ["show", b.id], "bad": 2}
	match b.status:
		"no_power":
			var sets := sim.buildings.values().filter(func(x: Building) -> bool: return x.def.has("supply") and x.road_link)
			if sets.is_empty() or sets.all(func(x: Building) -> bool: return x.def.has("feeds")):
				return {"text": _the(b) + " has no power. It needs a generator in reach.", "at": b.id, "bad": 2, "act": "Build " + Defs.BUILDINGS[_generator(b.power_need())].name, "do": ["build", _generator(b.power_need())]}
			return show.merged({"text": _the(b) + " has no power. Draw a power line to it.", "act": "Power line", "do": ["tool", "cable"]}, true)
		"no_workers":
			return _hands(b)
		"no_road":
			return show.merged({"text": _the(b) + " has no road.", "act": "Draw a road", "do": ["tool", "road"]}, true)
		"no_modules":
			var id: String = sim.missing_modules(b)[0] if not sim.missing_modules(b).is_empty() else ""
			if id != "":
				return {"text": _the(b) + " needs its %s within %d m." % [Defs.BUILDINGS[id].name, int(Defs.MODULE_REACH)], "at": b.id, "bad": 2, "act": "Build " + Defs.BUILDINGS[id].name, "do": ["build", id]}
		"no_plant":
			return show.merged({"text": _the(b) + " stands too far from its plant.", "bad": 1, "act": ""}, true)
		"no_money":
			return show.merged({"text": "There is no money for new material.", "act": "Finance", "do": ["panel", "finance"]}, true)
		"paused":
			return show.merged({"text": _the(b) + " is switched off.", "bad": 1, "act": "Start it", "do": ["resume", b.id]}, true)
		"no_input":
			for k: String in b.rec.in:
				if b.count(k) < int(b.rec.in[k]):
					var c := supply(b, k, seen)
					if not c.is_empty():
						return c
		"output_full":
			return outlet(b)
	if b.condition < 45.0:
		return show.merged({"text": "%s is worn out, %d%% condition." % [_the(b), b.condition], "bad": 1}, true)
	return {}


func _hands(b: Building) -> Dictionary:
	var out := {"text": _the(b) + " has no workers.", "at": b.id, "bad": 2, "act": "Hire workers", "do": ["panel", "workers"]}
	if sim.beds() <= sim.workforce and sim.jobs() > sim.workforce:
		var more := _build("housing", _the(b) + " has no workers, and every bed is taken.")
		more.at = b.id
		return more
	return out


## Why a good does not reach a building.
func supply(b: Building, key: String, seen := []) -> Dictionary:
	var name_ := _good(key)
	var from := []
	for r: Dictionary in sim.transport.of_building(b.id):
		var o: Building = sim.buildings[r.b if r.a == b.id else r.a]
		if sim.makes(o, key) and sim.wants(b, key):
			from.append([r, o])
	if from.is_empty():
		var have := makers(key)
		if have.is_empty():
			return missing(key)
		for o: Building in sim.buildings.values():   # a store that has it is better than a long way
			if o.role == "warehouse" and o.count(key) > 0 and o != b:
				have = [o]
		return {"text": "Nothing brings %s to the %s." % [name_, b.def.name], "at": b.id, "bad": 2, "act": "Connect", "do": ["link", have[0].id, b.id]}
	var weak := {}
	for e: Array in from:
		var r: Dictionary = e[0]
		var o: Building = e[1]
		var way := {"at": b.id, "bad": 2, "act": "Show connection", "do": ["route", r.id]}
		if r.error != "":
			weak = way.merged({"text": "The connection from the %s to the %s is broken: %s." % [o.def.name, b.def.name, str(r.error).to_lower()]})
		elif not Fleet.can_carry(r.type, key):
			weak = way.merged({"text": "The %s from the %s cannot lift %s." % [Fleet.TYPES[r.type].name.to_lower(), o.def.name, name_]})
		elif o.count(key) >= mini(Fleet.pallet(key) / 4 + 1, 8):   # it is there and waits
			var h := haul(r, key)
			if h[0] < h[1] * 0.5:
				return {}   # it is on its way
			if sim.transport.rigs_of(r.id).size() < Fleet.MOST and sim.can_pay(Fleet.TYPES[r.type].cost):   # room for its bay is looked for when it is bought
				return way.merged({"text": "Too few vehicles bring %s from the %s to the %s." % [name_, o.def.name, b.def.name], "bad": 1,
					"act": "Add vehicle, %s" % Defs.money(Fleet.TYPES[r.type].cost), "do": ["vehicle", r.id]}, true)
			return way.merged({"text": "The vehicles with %s for the %s are too slow. Try a bigger kind." % [name_, b.def.name], "bad": 1}, true)
	if not weak.is_empty():
		return weak
	for e: Array in from:
		var o: Building = e[1]
		if o.role == "warehouse":
			if o.id in seen:
				continue
			var c := supply(o, key, seen + [o.id]) if o != b else {}
			if not c.is_empty():
				return c
		elif o.recipe != "" and o.recipe != key:
			return {"text": "The %s is set to %s, so no %s comes." % [o.def.name, Defs.item_name(o.recipe), name_], "at": o.id, "bad": 1, "act": "Show", "do": ["show", o.id]}
		else:
			var c := cause(o, seen)
			if not c.is_empty():
				return c
	return short(key)


## Nobody makes a good.
func missing(key: String) -> Dictionary:
	var idle := others(key)
	var def_id := maker_of(key)
	if not idle.is_empty():
		return {"text": "The %s could make this, but is set to %s." % [idle[0].def.name, Defs.item_name(idle[0].recipe)], "at": idle[0].id, "bad": 1, "act": "Show", "do": ["show", idle[0].id]}
	if key in Defs.RAW:
		return _build(def_id, "Nobody buys %s yet." % _good(key))
	return _build(def_id, "Nobody makes %s." % _good(key))


## All who make a good are at work, and it is still not enough.
func short(key: String) -> Dictionary:
	var s := stage(key)
	if s.makers.is_empty():
		return missing(key)
	if s.need <= s.most * 1.05 and s.made > s.most * 0.8 or s.need <= 0.0:
		return {}
	var b: Building = s.makers[0]
	if s.need <= s.most:
		return {"text": "%s comes slowly: %s of %s a day." % [Defs.item_name(key), amount(s.made), amount(s.need)], "at": b.id, "bad": 1, "act": "Show", "do": ["show", b.id]}
	var what := "%s buys" % _the(b) if key in Defs.RAW else "%s makes" % _the(b)
	if s.makers.size() > 1:
		what = "%d buildings make" % s.makers.size()
	var out := _build(b.def_id, "%s %s of the %s %s needed a day." % [what, amount(s.most), amount(s.need), _good(key)])
	out.at = b.id
	out.bad = 1
	for x: Building in s.makers:
		if sim.check_upgrade(x) == "":
			return out.merged({"act": "Upgrade, %s" % Defs.money(sim.upgrade_cost(x)), "do": ["upgrade", x.id], "at": x.id}, true)
	return out


## Why finished goods stay where they are.
func outlet(b: Building) -> Dictionary:
	var key := b.recipe if b.recipe != "" else b.import_kind
	for r: Dictionary in sim.transport.of_building(b.id):
		var o: Building = sim.buildings[r.b if r.a == b.id else r.a]
		if key in sim.transport.cargo(b, o):
			if r.error != "" or not Fleet.can_carry(r.type, key):
				return {"text": "The goods of the %s cannot get to the %s." % [b.def.name, o.def.name], "at": b.id, "bad": 2, "act": "Show connection", "do": ["route", r.id]}
			return {}   # they have enough for now
	if Defs.PRODUCTS.has(key):
		var heavy: bool = Defs.PRODUCTS[key].ship != "light"
		if Fleet.self_driving(key):
			if sim.count_def("rail_station"):
				return {}
		var gate := "rail_station" if heavy else "truck_depot"
		if not sim.buildings.values().any(func(x: Building) -> bool: return sim.wants(x, key) and x.role != "warehouse"):
			return _build(gate, "%s has no way out of the plant." % Defs.item_name(key)).merged({"at": b.id}, true)
	elif users(key).is_empty():
		for p: String in Defs.RECIPES:
			if Defs.RECIPES[p].in.has(key) and sim.unlock(maker_of(p)):
				return _build(maker_of(p), "Nobody uses the %s from the %s." % [_good(key), b.def.name]).merged({"at": b.id, "bad": 1}, true)
		return {}
	return {"text": "Nothing takes the %s away from the %s." % [_good(key), b.def.name], "at": b.id, "bad": 2, "act": "Connect", "do": ["link", b.id, 0]}


## What holds a product back most, followed from its last hall to the source. Empty when it runs well.
func bottleneck(product: String) -> Dictionary:
	var halls := makers(product)
	if halls.is_empty():
		for k: String in tree(product):   # the first step that does not exist
			if makers(k).is_empty():
				var m := missing(k)
				var gaps := tree(product).filter(func(x: String) -> bool: return makers(x).is_empty()).size()
				if gaps > 1:
					m.text = "%s  %d steps of this chain do not exist yet." % [m.text, gaps]
				return m
	halls.sort_custom(func(a: Building, b: Building) -> bool: return busy.get(a.id, 0.0) < busy.get(b.id, 0.0))
	for b: Building in halls:
		var c := cause(b)
		if not c.is_empty():
			return c
	var s := stage(product)
	if s.busy < 0.75:   # at work just now, but it often waits
		var low := {}
		for k: String in tree(product):
			if k != product:
				var x := stage(k)
				if x.need > 0.0 and (low.is_empty() or x.made / x.need < low.made / low.need):
					low = x
		if not low.is_empty() and low.made < low.need * 0.8:
			for b: Building in low.makers:
				var c := cause(b)
				if not c.is_empty():
					return c
			var c := short(low.key)
			if not c.is_empty():
				return c
	if s.need > s.most * 1.05:
		return short(product)
	for b: Building in halls:
		if b.count(b.product_key()) > 0 and s.ordered > 0:
			var c := outlet(b)
			if not c.is_empty():
				return c
	return {}


static func amount(v: float) -> String:
	return str(roundi(v)) if v >= 10.0 or is_equal_approx(v, roundf(v)) else "%.1f" % v


# ================================================================== advice ==
const GROUPS := [["no_power", "power", "No power"], ["no_workers", "workers", "No workers"], ["no_road", "road", "No road"], ["no_money", "money", "No money for material"],
	["broken", "wrench", "Worn out"], ["no_input", "box", "Waiting for goods"], ["output_full", "up", "Store is full"], ["paused", "pause", "Switched off"], ["no_modules", "production", "Shops missing"], ["no_plant", "production", "Away from its plant"]]


## Buildings with trouble, by kind: [{id, icon, name, list: buildings, bad}].
func alerts() -> Array:
	var by := {}
	for b: Building in sim.buildings.values():
		if b.def.cat == "range" or b.role == "hq":
			continue
		var st := "broken" if b.condition < 35.0 else b.status
		if st == "no_input" and busy.get(b.id, 0.0) > 0.55:
			continue   # waits now and then, as everybody does
		if st == "output_full" and (b.role == "raw_yard" or outlet(b).is_empty()):
			continue
		if not by.has(st):
			by[st] = []
		by[st].append(b)
	var out := []
	for g: Array in GROUPS:
		if by.has(g[0]):
			out.append({"id": g[0], "icon": g[1], "name": g[2], "list": by[g[0]], "bad": g[0] in ["no_power", "no_workers", "no_road", "no_money", "broken", "no_modules"]})
	return out


## The one thing that helps most now. Empty when the plant runs well and there is nothing to do.
func advice() -> Dictionary:
	var all := sim.buildings.values().filter(func(b: Building) -> bool: return b.def.cat != "range" and b.role != "hq")
	if sim.stage == 0 and not sim.sandbox:   # the first steps
		if sim.first_role("power_plant") == null:
			return _build("power_plant", "The hangar is dark. A generator feeds everything around it.")
		if sim.first_role("truck_depot") == null:
			return _build("truck_depot", "Rifles have to get to the customers. Put a garage with lorries at the road.")
	if sim.money < 0.0:
		return {"text": "The company is in debt. Finish contracts, or sell spare goods at the depot.", "at": 0, "bad": 2, "act": "Finance", "do": ["panel", "finance"]}
	for st: String in ["no_power", "no_road", "no_workers"]:
		for b: Building in all:
			if b.status == st:
				return cause(b)
	if sim.power_demand > sim.power_supply + 0.5 and sim.power_supply > 0.0:
		var plant := sim.first_role("power_plant")
		var id := _generator(sim.power_demand - sim.power_supply)
		return {"text": "The plant needs %s and has %s. Everything runs slower." % [Defs.watts(sim.power_demand), Defs.watts(sim.power_supply)], "at": plant.id if plant else 0, "bad": 2, "act": "Build " + Defs.BUILDINGS[id].name, "do": ["build", id]}
	var late := _late()
	if not late.is_empty():
		return late
	for p: String in _wanted():   # what is ordered comes first
		var c := bottleneck(p)
		if not c.is_empty():
			return c
	var worst := {}
	for b: Building in all:
		if b.status in ["no_input", "no_money", "output_full"] and busy.get(b.id, 0.0) < 0.5:
			var c := cause(b)
			if not c.is_empty() and (worst.is_empty() or c.bad > worst.bad):
				worst = c
	if not worst.is_empty():
		return worst
	for b: Building in all:
		if b.condition < 45.0:
			return {"text": "The %s is worn out, %d%% condition." % [b.def.name, b.condition], "at": b.id, "bad": 1, "act": "Show", "do": ["show", b.id]}
	if not sim.offers.is_empty() and sim.orders.size() < sim.max_orders():
		return {"text": "%d contracts are on offer." % sim.offers.size() if sim.offers.size() > 1 else "A contract is on offer.", "at": 0, "bad": 0, "act": "Contracts", "do": ["panel", "contracts"]}
	return next_step()


## Ordered products, the most urgent first.
func _wanted() -> Array:
	var out := []
	for it: Dictionary in sim._demand_items():
		if int(it.done) < int(it.need) and not it.base in out and sim.unlock(it.base):
			out.append(it.base)
	return out


func _late() -> Dictionary:
	for o: Dictionary in sim.orders:
		var d := float(o.deadline) - sim.day
		for it: Dictionary in o.items:
			var left := int(it.need) - int(it.done)
			if d < 2.0 and left > 0:
				var name_ := Defs.item_name(it.base).to_lower()
				var c := bottleneck(it.base)
				if c.is_empty():
					return {"text": "%d × %s for the %s are due in %.1f days." % [left, name_, o.client, maxf(0.0, d)], "at": 0, "bad": 1, "act": "Contracts", "do": ["panel", "contracts"]}
				c.text = "%d × %s are due in %.1f days. %s" % [left, name_, maxf(0.0, d), c.text]
				return c
	return {}


## What keeps the company from growing, when nothing else is wrong.
func next_step() -> Dictionary:
	var low := {}
	for g: Dictionary in sim.growth():
		if g.have < g.need and (low.is_empty() or g.have / g.need < low.have / low.need):
			low = g
	if low.is_empty():
		return {}
	var what := {"turnover": "Sell more, or open another workshop.", "trust": "Deliver contracts in time to be trusted more.", "workers": "Open more workshops and hire people for them."}
	var to := {"turnover": ["panel", "contracts"], "trust": ["panel", "contracts"], "workers": ["panel", "workers"]}
	return {"text": "On the way to a %s: %s" % [Company.STAGES[sim.stage + 1].name.to_lower(), what[low.id].left(1).to_lower() + what[low.id].substr(1)], "at": 0, "bad": 0, "act": "Show", "do": to[low.id]}
