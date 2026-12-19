class_name Sim
extends SimWorks
## The whole game state and its rules. Runs without any scene, so it can be tested headless.
## Views listen to the signals and read the public fields; they never write to them.

const TICK := 0.1
const SURPLUS := 0.7  ## share of the price paid for goods nobody ordered

var company := "Ordnance Works"
var difficulty := "standard"
var day := 0.0
var trust := 20.0
var morale := 60.0
var workforce := 14
var wage := 1
var overtime := false
var rp := 0.0
var stage := 0           ## size of the company, see Company.STAGES
var turnover := 0.0      ## everything customers have paid so far
var news := -1           ## a stage that has just been reached, until the player has read about it
var orders := []         ## accepted contracts
var offers := []
var market := {"steel": 1.0, "chemicals": 1.0, "electronics": 1.0}
var mods := []           ## [{label,until,mul}]
var event := {}          ## pending event, waits for the player
var field_day := -1          ## day on which field_rp was earned
var field_rp := 0.0
var demo_until := -1.0
var wanted := 0              ## people still to be hired for new buildings
var models := {}         ## base -> {cert:{stat:lvl}, draft:{stat:lvl}, repeat:int}
var made := {}
var delivered := {}
var tests_done := {}
var ledger_prev := {}
var next_event := 5.0
var next_offer := 1.0
var bailouts := 0

var frac := 0.0          ## seconds since the last tick, for smooth drawing
var power_supply := 0.0
var power_demand := 0.0
var busy_workers := 0
var rng := RandomNumberGenerator.new()
var _open := []          ## demand not yet covered by goods in transit
var _slow := 0.0
var _rot := 0


# ================================================================== set-up ==
func new_game(diff := "standard", company_name := "Ordnance Works", seed_value := 0, free := false) -> void:
	sandbox = free
	difficulty = diff
	company = company_name
	money = float(Defs.DIFFICULTY[diff].money)
	if seed_value:
		rng.seed = seed_value
	else:
		rng.randomize()
	for p: String in Defs.PRODUCTS:
		var z := {}
		for s: String in Defs.PRODUCTS[p].stats:
			z[s] = 0
		models[p] = {"cert": z.duplicate(), "draft": z.duplicate(), "repeat": 0}
	Company.size = 4 if sandbox else 0
	_old_site()
	_changed()
	_refresh_topology()
	if sandbox:
		make_sandbox()


const HQ_AT := Vector2(-150, 112)


## What was bought: the cracked road of the old plant with its corner, the office and two run-down sheds.
func _old_site() -> void:
	var road := start_road()
	_lay(plan_road(road, true))
	var d := (road[-1] - road[-2]).normalized()
	var corner := road[-1] + d * 92.0
	for l: Array in [[road[-1], corner], [corner, corner + d.orthogonal() * 78.0], [corner, corner - d.orthogonal() * 66.0]]:
		var plan := plan_road(PackedVector2Array(l), true, "asphalt")
		if plan.error == "":
			_lay(plan)
	for x: Array in [["site_office", road[-1] - d * 14.0, 1.0, 70.0], ["supply_shed", road[-1] + d * 26.0, -1.0, 45.0], ["gun_hangar", road[-1] + d * 58.0, 1.0, 38.0]]:
		var spot := beside_road(x[0], (x[1] as Vector2) + d.orthogonal() * x[2] * 12.0)
		if not spot.is_empty():
			var b := _place(x[0], spot[0], spot[1])
			b.condition = x[3]
			if b.role != "hq":   # left behind by the old owners
				b.stock = {"steel": 48 if b.role == "raw_yard" else 12}


## The forest road goes on into the clearing, passes the headquarters and ends there.
static func start_road() -> PackedVector2Array:
	var pts := Geo.arc(Geo.GATE, -Geo.road_dir(0.0), Geo.GATE + Vector2(46, -4), 1.5)
	pts.append_array(Geo.arc(pts[-1], (pts[-1] - pts[-2]).normalized(), Vector2(-120, 94), 1.5).slice(1))
	return pts


## Until version 5 there was a highway along the whole land. What was joined to it apart from the gate gets a road there.
func _old_highway() -> void:
	var lo := Geo.GATE.y
	var hi := lo
	for r: Dictionary in roads.values():
		for p: Vector2 in [r.pts[0], r.pts[-1]]:
			if absf(p.x - Geo.old_highway_x(p.y)) < 2.0:
				lo = minf(lo, p.y)
				hi = maxf(hi, p.y)
	for b: Building in buildings.values():
		if b.def.cat in ["production", "logistics"] and absf(b.pos.x - Geo.old_highway_x(b.pos.y)) < b.half.y + 24.0 \
				and not roads.values().any(func(r: Dictionary) -> bool: return b.distance(Geo.closest_on_line(b.pos, r.pts)) < Defs.ROAD_REACH):
			lo = minf(lo, b.pos.y - b.half.x)
			hi = maxf(hi, b.pos.y + b.half.x)
	for to: float in [lo, hi]:
		if absf(to - Geo.GATE.y) < 12.0:
			continue
		var pts := PackedVector2Array()
		for i in 41:
			var z := lerpf(Geo.GATE.y, to, i / 40.0)
			pts.append(Vector2(Geo.old_highway_x(z), z))
		var plan := plan_road(pts, true)
		if plan.error == "":
			_lay(plan)


## Version 6 was played for a day, with the forest road from the south and that old road to the north, which led nowhere.
func _new_gate() -> void:
	for id: int in roads.keys():
		var l: PackedVector2Array = roads[id].pts
		if l[0].distance_to(Geo.GATE) > 2.0:
			continue
		if l[-1].distance_to(_out(Vector2(-268, -154))) < 4.0:
			roads.erase(id)
		elif l[-1].distance_to(_out(Vector2(-150, 20))) < 1.5:
			var to := l[-1]
			roads[id].pts = start_road()
			roads[id].pts[-1] = to


## There are no ships any more. What older saves know of them is taken out before anything is read, and paid back.
static func _without_ships(d: Dictionary) -> void:
	var gone := {}
	for b: Dictionary in d.buildings:
		if not Defs.BUILDINGS.has(b.def_id):
			gone[b.id] = true
	var is_gone := func(k: String) -> bool: return Defs.base_of(k) in ["patrol_boat", "corvette"]
	if gone.size() > 0:
		d.money = float(d.money) + 1400000.0
	d.buildings = d.buildings.filter(func(b: Dictionary) -> bool: return not gone.has(b.id))
	for id: int in d.get("cables", {}).keys():
		if gone.has(d.cables[id].a) or gone.has(d.cables[id].b):
			d.cables.erase(id)
	if d.has("transport"):
		var t: Dictionary = d.transport
		var cut := {}
		for r: Dictionary in t.routes:
			if gone.has(r.a) or gone.has(r.b):
				cut[r.id] = true
		t.routes = t.routes.filter(func(r: Dictionary) -> bool: return not cut.has(r.id))
		t.rigs = t.rigs.filter(func(v: Dictionary) -> bool: return not cut.has(v.get("route", 0)))
		for id: int in gone:
			t.stalls.erase(id)
			t.gates.erase(id)
	for k: String in ["made", "delivered", "tests_done", "models", "market"]:
		if d.get(k) is Dictionary:
			for x: String in d[k].keys():
				if is_gone.call(x):
					d[k].erase(x)
	for k: String in ["orders", "offers"]:
		d[k] = d.get(k, []).filter(func(o: Dictionary) -> bool: return not o.items.any(func(it: Dictionary) -> bool: return is_gone.call(it.base)))
	if is_gone.call(d.get("test", {}).get("base", "")):
		d.test = {}
	for x: Dictionary in d.get("sections", []):
		if not Sections.KINDS.has(x.kind):
			x.kind = "services"


## Older saves have loose roads and a headquarters that stands on one.
func _mend() -> void:
	_weave_roads()
	var hq := first_role("hq")
	var on_road := func(r: Dictionary) -> bool:
		return range(r.pts.size() - 1).any(func(i: int) -> bool: return hq.crosses(r.pts[i], r.pts[i + 1], Geo.ROAD_W))
	if hq == null or not roads.values().any(on_road):
		return
	buildings.erase(hq.id)
	for p: Vector2 in [Vector2(-188, 14), Vector2(-182, 14), Vector2(-194, 14), Vector2(-190, 48), Vector2(-178, 50), Vector2(-204, 50), Vector2(-212, 16)]:
		var spot := beside_road("hq", p)
		if not spot.is_empty() and check_place("hq", spot[0], spot[1]) in ["", "Not enough money"]:
			hq.pos = spot[0]
			hq.yaw = spot[1]
			break
	var order := buildings.duplicate()   # it stays the first in the list
	buildings.clear()
	buildings[hq.id] = hq
	buildings.merge(order)


## Everything unlocked, nothing costs anything, no goals.
func make_sandbox() -> void:
	sandbox = true
	money = 999999999.0
	rp = 9999.0
	trust = 80.0
	morale = 90.0
	stage = 4
	news = -1
	Company.size = 4
	event = {}
	next_offer = day


## Sandbox: fills every building with what it needs.
func fill_stocks() -> void:
	for b: Building in buildings.values():
		b.condition = 100.0
		if b.recipe != "":
			for k: String in b.rec["in"]:
				b.stock[k] = maxi(int(b.stock.get(k, 0)), int(b.rec["in"][k]) * 8)


func advance(dt: float) -> void:
	frac += dt
	var guard := 0
	while frac >= TICK and guard < 40:
		frac -= TICK
		guard += 1
		_tick(TICK)
	if guard >= 40:
		frac = 0.0


func _tick(dt: float) -> void:
	var old_day := int(day)
	day += dt / Defs.DAY
	if int(day) != old_day:
		_new_day()
	if _topology_dirty:
		_refresh_topology()
	_slow -= dt
	if _slow <= 0.0:
		_slow = 0.5
		_update_people(0.5)
		if wanted > 0:
			_find_people()
		_update_mods()
		_update_open_demand()
		_update_company()
		_update_links()
		_update_orders()
	_update_power(dt)
	for b: Building in buildings.values():
		_update_building(b, dt)
	transport.advance(dt)
	rail.advance(dt)
	_update_rollouts(dt)
	_update_train(dt)
	_update_test(dt)
	_update_events()


# ================================================================= finance ==
func _new_day() -> void:
	ledger_prev = ledger
	ledger = {}
	transport.new_day()
	for k: String in market:
		market[k] = clampf(market[k] + rng.randf_range(-0.08, 0.08) + (1.0 - market[k]) * 0.15, 0.7, 1.4)
	var loan := float(Company.STAGES[stage].loan)
	if money < -loan * 0.4:
		bailouts += 1
		earn(loan, "Bailout")
		trust = maxf(0, trust - 8)
		toast.emit("bad", "The bank has lent you %s. Your reputation has suffered." % Defs.money(loan))


func price_of(kind: String) -> float:
	return float(Defs.ITEMS[kind].price) * float(market[kind]) * mod(kind)


func unit_price(base: String) -> float:
	var lv := 0
	for v: int in models[base].cert.values():
		lv += v
	return float(Defs.PRODUCTS[base].price) * (1.0 + 0.03 * lv) * float(Defs.DIFFICULTY[difficulty].pay)


func mod(key: String) -> float:
	var m := 1.0
	for x: Dictionary in mods:
		m *= float(x.mul.get(key, 1.0))
	return m


func _update_mods() -> void:
	for i in range(mods.size() - 1, -1, -1):
		if day >= float(mods[i].until):
			mods.remove_at(i)


func tier() -> int:
	return 5 if sandbox else stage + 1


# =============================================================== buildings ==
func upgrade_cost(b: Building) -> float:
	return float(b.def.cost) * (0.8 if b.level == 1 else 1.5)


## Empty string when the building can be upgraded, otherwise why not.
func check_upgrade(b: Building) -> String:
	if b.level >= 3 or b.def.get("flat", false):
		return "Fully upgraded"
	if tier() < b.level + 2:
		return "For a %s" % Company.STAGES[b.level + 1].name.to_lower()
	return "" if can_pay(upgrade_cost(b)) else "Not enough money"


## What a building can be rebuilt into, "" when it is as big as it gets.
func next_size(b: Building) -> String:
	return str(b.def.get("into", ""))


## Price of the bigger building, half of what stands there is kept.
func extend_cost(b: Building) -> float:
	return maxf(0.0, float(Defs.BUILDINGS[next_size(b)].cost) - float(b.def.cost) * 0.5)


## Where the bigger building fits on the place of the old one, with its front where it was: [position, yaw] or [].
func extend_place(b: Building) -> Array:
	var id := next_size(b)
	var h: Vector2 = Defs.BUILDINGS[id].size * 0.5
	buildings.erase(b.id)
	var out := []
	var back := (h.y - b.half.y) + (Transport.setback(id) - Transport.setback(b.def_id))
	for push: float in [0.0, 1.5]:
		for x: float in [0.0, 2.0, -2.0, 4.0, -4.0, 7.0, -7.0, 10.0, -10.0, 14.0, -14.0, 18.0, -18.0]:
			var p := b.to_world(Vector2(x, -back - push))
			var why := check_place(id, p, b.yaw, b.id)
			if out.is_empty() and why in ["", "Not enough money"]:
				out = [p, b.yaw]
	buildings[b.id] = b
	var order := buildings.keys()   # it keeps its place in the list
	order.sort()
	var sorted := {}
	for k: int in order:
		sorted[k] = buildings[k]
	buildings.clear()
	buildings.merge(sorted)
	return out


func check_extend(b: Building) -> String:
	var id := next_size(b)
	if id == "":
		return "As big as it gets"
	if not unlock(id):
		return "For a %s" % Company.STAGES[Company.stage_of(id)].name.to_lower()
	if not can_pay(extend_cost(b)):
		return "Not enough money"
	return "" if not extend_place(b).is_empty() else "No room. A %s needs %d × %d m" % [Defs.BUILDINGS[id].name, Defs.BUILDINGS[id].size.x, Defs.BUILDINGS[id].size.y]


## Pulls the small building down and puts the bigger one in its place. Goods, people and settings stay.
func extend(b: Building) -> Building:
	if check_extend(b) != "":
		return null
	var id := next_size(b)
	var at := extend_place(b)
	spend(extend_cost(b), "Construction")
	_abort_job(b)
	_gone(b)
	var n := _place(id, at[0], at[1])
	n.stock = b.stock
	n.crew_xp = b.crew_xp
	n.priority = b.priority
	n.import_kind = b.import_kind
	n.pace = b.pace
	if b.recipe in n.def.get("recipes", []):
		n.recipe = b.recipe
		n.spec = b.spec
	return n


func upgrade(b: Building) -> bool:
	if check_upgrade(b) != "":
		return false
	spend(upgrade_cost(b), "Construction")
	b.level += 1
	if b.role in ["truck_depot", "raw_yard"]:
		_fit_trucks(b)
		transport.dirty = true
	_topology_dirty = true
	building_changed.emit(b)
	return true


func set_recipe(b: Building, recipe: String) -> void:
	if b.recipe == recipe:
		return
	_abort_job(b)
	b.recipe = recipe
	if not b.spec in Defs.specs_for(recipe):
		b.spec = ""
	b.retool = 10.0
	_links_due = true
	building_changed.emit(b)


func set_spec(b: Building, spec: String) -> void:
	if b.spec == spec:
		return
	b.spec = spec
	b.retool = maxf(b.retool, 5.0)
	building_changed.emit(b)


## Hands unfinished material back so switching never destroys goods.
func _abort_job(b: Building) -> void:
	if Assembly.STATIONS.has(b.def_id):   # what stands on the line is finished first
		return
	if b.working:
		for k: String in b.rec.in:
			b.add(k, int(b.rec.in[k]))
	b.working = false
	b.progress = 0.0


func service_cost(b: Building) -> float:
	return (100.0 - b.condition) * 40.0 * b.level + 500.0


func service(b: Building) -> void:
	if b.condition < 99.0 and can_pay(service_cost(b)):
		spend(service_cost(b), "Maintenance")
		b.condition = 100.0
		building_changed.emit(b)


# =================================================================== goods ==
## Does a building hand out this good now?
func gives(b: Building, key: String) -> bool:
	if b.role in ["raw_yard", "warehouse"]:
		return true
	if not b.def.has("recipes"):
		return false
	if Defs.is_product(key) and Fleet.self_driving(key):
		return false
	return not b.rec.in.has(key)


## Highest amount of a good the building wants to hold, counting what is on the way.
func capacity_for(b: Building, key: String) -> int:
	if b.role == "warehouse":
		if Defs.is_product(key) and Defs.PRODUCTS[Defs.base_of(key)].ship != "light" and not b.def.get("heavy", false):
			return 0
		return int(maxi(40, Fleet.pallet(key) * 4) * b.level * (1.0 + aid(b, "store")))
	if b.def.has("recipes"):
		var need: int = int(b.rec.in.get(key, 0))
		return int((need * 2 + int(b.def.get("hold", Fleet.pallet(key) * 2))) * (1.0 + aid(b, "store"))) if need > 0 else 0
	if b.role in ["truck_depot", "rail_station"]:
		var base := Defs.base_of(key)
		if not Defs.PRODUCTS.has(base):
			return 0
		if b.role == "truck_depot":
			if Defs.PRODUCTS[base].ship != "light" or b.highway_path.is_empty():
				return 0
		elif int(Defs.PRODUCTS[base].rail) > b.level:
			return 0
		var have := b.count(key) + int(b.inbound.get(key, 0))
		var wanted := _open_for(key)
		var room := 1.5 if b.role == "rail_station" and trains.helper("rail_warehouse") else 1.0
		if b.sell and b.total() < int(80 * b.level * room):
			wanted = maxi(wanted, int(40 * b.level * room) - have if Defs.PRODUCTS[base].ship == "light" else (2 - have if wanted <= 0 else 0))
		if Fleet.self_driving(key):   # no more than there are places for
			var here := b.rollout.size()
			for k: String in b.inbound:
				here += int(b.inbound[k]) if Fleet.self_driving(k) else 0
			wanted = mini(wanted, Assembly.PLACES - here)
		return have + maxi(0, wanted) if b.total() < int(120 * b.level * room) else 0
	return 0


# =================================================================== power ==
func _update_power(dt: float) -> void:
	for net: Dictionary in _nets.values():
		net.supply = 0.0
		net.demand = 0.0
	power_supply = 0.0
	power_demand = 0.0
	for b: Building in buildings.values():
		if b.net < 0:
			b.power = 1.0 if b.def.power == 0 else 0.0
			continue
		if b.def.has("supply"):
			_nets[b.net].supply += plant_output(b)
		elif b.active:
			_nets[b.net].demand += b.power_need() * (1.0 + aid(b, "draw"))
	for net: Dictionary in _nets.values():
		power_supply += net.supply
		power_demand += net.demand
	for b: Building in buildings.values():
		if b.net < 0:
			continue
		var net: Dictionary = _nets[b.net]
		var ratio := 1.0 if net.demand <= 0.0 else minf(1.0, net.supply / net.demand)
		if b.def.has("supply"):
			b.power = 1.0
			if net.supply > 0.0:
				var load_ := minf(1.0, net.demand / net.supply)
				var fuel: Array = b.def.get("fuel", [300, 1500])
				spend((float(fuel[0]) + float(fuel[1]) * load_) * b.level * (2.0 if b.boost else 1.0) * (1.0 - aid(b, "fuel")) * mod("fuel") / Defs.DAY * dt, "Fuel")
		else:
			b.power = ratio


func plant_output(b: Building) -> float:
	if not b.active or not b.road_link:
		return 0.0
	var staff := float(b.staffed) / maxf(1, b.slots())
	return float(b.def.supply) * (1.0 + 0.6 * (b.level - 1)) * (1.3 if b.boost else 1.0) * staff * mod("power") * (1.0 + aid(b, "output"))


func check_permit() -> String:
	if permit >= Defs.PERMITS.size() - 1:
		return "Highest permit"
	var p: Dictionary = Defs.PERMITS[permit + 1]
	if tier() < int(p.tier):
		return "For a %s" % Company.STAGES[int(p.tier) - 1].name.to_lower()
	return "" if can_pay(p.cost) else "Not enough money"


func upgrade_permit() -> bool:
	if check_permit() != "":
		return false
	permit += 1
	spend(permit_info().cost, "Construction")
	return true


## Finds the structures for a test and the distance between them.
func plan_test(base: String) -> Dictionary:
	var t: Dictionary = Defs.TESTS[base]
	var res := {"error": "", "missing": [], "dist": 0.0, "from": 0, "to": 0, "zone": 0, "tele": 0, "cost": test_cost(base)}
	if zones.is_empty():
		res.error = "Mark out a proving ground first"
		return res
	res.zone = zones.keys()[0]
	var by := {}
	for b: Building in zone_structs(res.zone):
		if not by.has(b.def_id):
			by[b.def_id] = []
		by[b.def_id].append(b)
	res.tele = mini(2, by.get("telemetry", []).size())
	for n: String in t.need:
		if not by.has(n):
			res.missing.append(n)
	if not res.missing.is_empty():
		res.error = "Needs a %s" % Defs.BUILDINGS[res.missing[0]].name
		return res
	res.from = by[t.need[0]][0].id
	res.to = by[t.need[-1]][0].id
	if t.need.size() > 1:
		for a: Building in by[t.need[0]]:
			for b: Building in by[t.need[-1]]:
				var d := a.pos.distance_to(b.pos)
				if d > res.dist:
					res.dist = d
					res.from = a.id
					res.to = b.id
		if res.dist < float(t.min):
			res.error = "Distance is %d m, needs %d m" % [res.dist, t.min]
			return res
	if not test.is_empty():
		res.error = "A test is already running"
	elif not can_pay(res.cost):
		res.error = "Not enough money"
	return res


func test_cost(base: String) -> float:
	return clampf(Defs.PRODUCTS[base].price * 0.35, 2000, 60000)


func start_test(base: String) -> bool:
	var p := plan_test(base)
	if p.error != "":
		return false
	spend(p.cost, "Testing")
	test = {"base": base, "t": 0.0, "dur": float(Defs.TESTS[base].time), "from": p.from, "to": p.to, "zone": p.zone, "dist": p.dist, "tele": p.tele}
	test_started.emit()
	return true


func _update_test(dt: float) -> void:
	if test.is_empty():
		return
	test.t += dt
	if test.t < test.dur:
		return
	var base: String = test.base
	var t: Dictionary = Defs.TESTS[base]
	var m: Dictionary = models[base]
	var improved: bool = m.draft != m.cert
	var rel := int(m.draft.get("Reliability", m.draft.get("Seakeeping", 1)))
	var fail := rng.randf() < 0.14 - 0.025 * rel and tests_done.has(base)
	var dist_k := 1.0 if t.ideal == 0 else clampf(test.dist / float(t.ideal), 0.4, 1.2)
	if improved:
		m.repeat = 0
	var gain: float = float(t.rp) * dist_k * (1.0 + 0.25 * test.tele) / (1.0 + float(m.repeat)) * (0.5 if fail else 1.0)
	m.repeat = int(m.repeat) + 1
	rp += gain
	var res := {"base": base, "ok": not fail, "rp": gain, "dist": test.dist, "tele": test.tele, "certified": improved and not fail, "demo": false}
	if not fail:
		m.cert = m.draft.duplicate()
		tests_done[base] = int(tests_done.get(base, 0)) + 1
	if day < demo_until:
		demo_until = -1.0
		res.demo = true
		earn(90000, "Events")
		trust = minf(100, trust + 5)
	test = {}
	models_changed.emit()
	test_finished.emit(res)


## Research from targets the player hits in person, up to a limit a day. Returns what was added.
func field_research(points: float, most: float) -> float:
	if field_day != int(day):
		field_day = int(day)
		field_rp = 0.0
	var g := clampf(most - field_rp, 0.0, points)
	field_rp += g
	rp += g
	return g


# ================================================================= designs ==
func stat_value(base: String, stat: String, which := "cert") -> int:
	return Defs.STAT_BASE + Defs.STAT_STEP * int(models[base][which].get(stat, 0))


func mark_of(base: String) -> int:
	var lv := 0
	for v: int in models[base].cert.values():
		lv += v
	return 1 + lv / 3


func upgrade_stat_cost(base: String, stat: String) -> Dictionary:
	var lv := int(models[base].draft[stat])
	var tier_k := 1.0 + 0.5 * (int(Defs.PRODUCTS[base].tier) - 1)
	return {"rp": roundi((8 + 6 * lv) * tier_k), "money": roundf(Defs.PRODUCTS[base].price * (1.2 + lv * 0.6) / 500.0) * 500.0}


func check_stat(base: String, stat: String) -> String:
	if int(models[base].draft[stat]) >= Defs.STAT_MAX:
		return "Maximum reached"
	var c := upgrade_stat_cost(base, stat)
	if rp < c.rp and not sandbox:
		return "Needs %d research points" % c.rp
	return "" if can_pay(c.money) else "Not enough money"


func upgrade_stat(base: String, stat: String) -> bool:
	if check_stat(base, stat) != "" or test.get("base", "") == base:
		return false
	var c := upgrade_stat_cost(base, stat)
	if not sandbox:
		rp -= c.rp
	spend(c.money, "Research")
	models[base].draft[stat] += 1
	if sandbox:
		models[base].cert = models[base].draft.duplicate()
	models_changed.emit()
	return true


func certified_levels() -> int:
	var n := 0
	for m: Dictionary in models.values():
		for v: int in m.cert.values():
			n += v
	return n


# ================================================================== people ==
const HOMES := 14            ## people from the village who need no bed here


func beds() -> int:
	var n := HOMES
	for b: Building in buildings.values():
		if b.def.has("beds") and b.road_link:
			n += int(b.def.beds) * b.level
	return n


## New buildings look for their people by themselves, as long as there are beds.
func _find_people() -> void:
	wanted = mini(wanted, jobs() - workforce)
	if wanted > 0:
		wanted -= hire(wanted)
	else:
		wanted = 0


func hire(n: int) -> int:
	n = mini(n, beds() - workforce)
	n = mini(n, int(money / Defs.HIRE_COST))
	if n > 0:
		workforce += n
		spend(n * Defs.HIRE_COST, "Wages")
		_update_people(0.0)
	return maxi(n, 0)


func fire(n: int) -> void:
	workforce = maxi(0, workforce - n)
	_update_people(0.0)


func jobs() -> int:
	var n := 0
	for b: Building in buildings.values():
		n += b.slots() if b.active and _reached(b) else 0
	return n


func morale_parts() -> Array:
	var canteens := 0.0
	for b: Building in buildings.values():
		if b.def.has("serves") and b.road_link:
			canteens += float(b.def.serves) * b.level * b.power * (float(b.staffed) / maxf(1, b.slots()))
	var parts := [["Base", 55.0], [Defs.WAGES[wage][0] + " wages", Defs.WAGES[wage][2]],
		["Canteen", 17.0 * minf(1.0, canteens / maxf(1, workforce))]]
	if count_def("parking"):
		parts.append(["Parking", 4.0 * mini(2, count_def("parking"))])
	var warm := _heated_homes()
	if warm > 0.0:
		parts.append(["Warm homes", 5.0 * warm])
	if overtime:
		parts.append(["Overtime", -20.0])
	if jobs() > workforce:
		parts.append(["Understaffed", -8.0 * clampf(float(jobs() - workforce) / maxf(1, workforce) * 3.0, 0.0, 1.0)])
	return parts


## Share of the houses with a heating pipe.
func _heated_homes() -> float:
	var homes := buildings.values().filter(func(b: Building) -> bool: return b.def.has("beds"))
	return 0.0 if homes.is_empty() else float(homes.filter(func(b: Building) -> bool: return aid(b, "heat") > 0.0).size()) / homes.size()


func morale_target() -> float:
	var t := 0.0
	for p: Array in morale_parts():
		t += p[1]
	return clampf(t, 0, 100)


func productivity() -> float:
	return (0.65 + 0.6 * morale / 100.0) * (1.2 if overtime else 1.0)


func _update_people(dt: float) -> void:
	spend(workforce * float(Defs.WAGES[wage][1]) * (1.3 if overtime else 1.0) / Defs.DAY * dt, "Wages")
	morale = move_toward(morale, morale_target(), dt * 0.35)
	var list := buildings.values()
	list.sort_custom(func(a: Building, b: Building) -> bool:
		return a.priority > b.priority if a.priority != b.priority else a.id < b.id)
	if sandbox:
		workforce = jobs()
		morale = maxf(morale, 80.0)
	var left := workforce
	busy_workers = 0
	for b: Building in list:
		b.staffed = mini(left, b.slots()) if b.active and _reached(b) else 0
		left -= b.staffed
		busy_workers += b.staffed


## A building works only with a road at its door.
static func _reached(b: Building) -> bool:
	return b.road_link or b.def.get("fixed", false) or b.def.cat == "range" or b.role in ["hq", "substation", "water_tower"] \
		or b.def.has("module_of")   # a module belongs to its plant, the plant has the road


# ============================================================== production ==
func _update_building(b: Building, dt: float) -> void:
	if b.def.cat == "range" or b.role == "hq":
		return
	b.cooldown = maxf(0, b.cooldown - dt)
	var staff := float(b.staffed) / maxf(1, b.slots())
	var cond := 1.0 if b.condition >= 60.0 else 0.4 + b.condition / 100.0
	b.speed = staff * b.power * productivity() * (1.0 + 0.1 * b.stars()) * (1.0 + 0.4 * (b.level - 1)) \
		* cond * (1.1 if b.road_link else 1.0) * mod("speed") * (1.0 + aid(b, "speed"))
	if b.condition < 60.0 and b.auto_service:
		service(b)
	if not b.active:
		b.status = "paused"
		b.speed = 0.0
		return
	if not _reached(b):
		b.status = "no_road"
		b.speed = 0.0
		_cool(b, dt)
		return
	if b.def.has("supply"):
		b.status = "ok" if b.staffed > 0 else "no_workers"
		return
	if b.def.power > 0 and b.power <= 0.0:
		b.status = "no_power"
		_cool(b, dt)
		return
	if b.slots() > 0 and b.staffed == 0:
		b.status = "no_workers"
		_cool(b, dt)
		return
	if staff >= 0.5:
		b.crew_xp += dt * staff
	if b.def.has("module_of"):
		b.status = "ok" if plant_of(b) != null else "no_plant"
		return
	if not missing_modules(b).is_empty():
		b.status = "no_modules"
		b.speed = 0.0
		_cool(b, dt)
		return
	match b.role:
		"raw_yard":
			_update_yard(b, dt)
		"design_bureau":
			rp += 0.16 * float(b.def.get("pace", 1.0)) * b.speed * mod("research") * dt
			b.status = "ok"
		"truck_depot":
			_update_depot(b, dt)
		"rail_station":
			b.status = "ok"
		_:
			b.status = "ok"
			if b.recipe != "":
				_update_line(b, dt)


func _cool(b: Building, dt: float) -> void:
	if b.role == "foundry":
		b.heat = maxf(0.0, b.heat - dt / 45.0)


func _update_yard(b: Building, dt: float) -> void:
	if transport.has_stall(b):
		_update_supply(b, dt)
		return
	# no way for lorries from the highway: the material comes as if by hand
	if b.count(b.import_kind) >= int(b.def.get("lot", Fleet.pallet(b.import_kind))) * 2 * b.level:
		b.status = "output_full"
		return
	if money + credit() < price_of(b.import_kind):
		b.status = "no_money"
		return
	b.status = "ok"
	b.progress += dt * b.speed / (0.75 if b.import_kind != "electronics" else 2.2)
	while b.progress >= 1.0:
		b.progress -= 1.0
		spend(price_of(b.import_kind), "Materials")
		b.add(b.import_kind, 1)


## Suppliers wait for their money for a while, or a plant without a coin could never earn one again.
func credit() -> float:
	return float(Company.STAGES[stage].loan) * 0.3


## Lorries of the suppliers bring the material from the highway. It is paid when it is ordered.
func _update_supply(b: Building, dt: float) -> void:
	var pallet := mini(int(b.def.get("lot", 9999)), Fleet.pallet(b.import_kind))
	var lots := mini(int(b.def.get("lots", SUPPLY)) + (stage if b.def.has("lots") else 0), SUPPLY)   # a bigger company gets bigger loads
	var most := pallet * lots * b.level * (3 if b.def.has("lots") else 1)
	var each := 0.75 if b.import_kind != "electronics" else 2.2
	b.wait = minf(float(most), b.wait + dt * b.speed / each)   # the supplier sends no more than this
	var have := b.count(b.import_kind)
	for t: Dictionary in b.trucks:
		have += int(t.cargo.get(b.import_kind, 0))
	b.status = "ok"
	if have >= most:
		b.status = "output_full" if b.count(b.import_kind) >= most else "ok"
	for i in b.trucks.size():
		var t: Dictionary = b.trucks[i]
		if t.state == "idle":
			if transport.lorry_ready(b.id, i):
				transport.send_lorry(b.id, i, {})
				t.state = "out"
		elif t.state == "away":
			t.t -= dt * mod("truck")
			var n := mini(mini(lots, (most - have) / pallet), int(b.wait) / pallet) * pallet
			if t.t > 0.0 or n < maxi(1, lots / 2) * pallet:
				continue
			if money + credit() < price_of(b.import_kind) * n:
				b.status = "no_money"
				continue
			if transport.return_lorry(b.id, i, {b.import_kind: n}):
				t.state = "back"
				t.cargo = {b.import_kind: n}
				b.wait -= n
				have += n
				spend(price_of(b.import_kind) * n, "Materials")


## Vehicles and guns: the line moves on by one station, every station does its work, the last one hands out.
func _update_assembly(b: Building, dt: float) -> void:
	var stations: int = Assembly.STATIONS[b.def_id]
	while b.line.size() < stations:
		b.line.append("")
	if b.retool > 0.0:
		b.retool = maxf(0.0, b.retool - dt)
		b.status = "retool"
		return
	var r: Dictionary = b.rec
	if not b.working:
		var feed: bool = r.in.keys().all(func(k: String) -> bool: return b.count(k) >= int(r.in[k]))
		if Assembly.cars(b) == 0 and not feed:
			b.status = "no_input"
			return
		if Assembly.finished(b) >= Assembly.FINISHED and (b.line[-2] != "" or Assembly.cars(b) == 0):
			b.status = "output_full"
			return
		b.status = "ok"
		if not Assembly.is_free(b):
			return
		Assembly.step(b, b.product_key() if feed else "")
		if feed:
			for k: String in r.in:
				b.add(k, -int(r.in[k]))
			if b.spec != "":
				spend(Defs.PRODUCTS[b.recipe].price * 0.5 * (Defs.SPECS[b.spec].cost - 1.0), "Materials")
		b.working = true
		b.progress = 0.0
	b.status = "ok" if b.power > 0.99 else "low_power"
	b.progress += dt * b.speed / Assembly.cycle(b)
	if b.progress < 1.0:
		return
	b.working = false
	b.progress = 0.0
	var key: String = b.line[-1]
	if key == "":
		return
	b.line[-1] = ""
	b.add(key, 1)
	made[Defs.base_of(key)] = int(made.get(Defs.base_of(key), 0)) + 1
	if Fleet.self_driving(key):
		Assembly.enter(b, key)


## Finished vehicles drive out of the hall and on to the station, the station parks them under its gantry.
func _update_rollouts(dt: float) -> void:
	for b: Building in buildings.values():
		if not b.def_id in Assembly.HOMES:
			continue
		Assembly.match_stock(b)
		if b.rollout.is_empty():
			continue
		var gate: Dictionary = transport.gate(b.id)
		Assembly.drive(b, gate, dt)
		if b.role == "rail_station" or not b.active or b.cooldown > 0.0 or not Assembly.is_out(b, gate):
			continue
		var key: String = b.rollout[0].key
		var st := first_of("rail_station")
		if st == null or capacity_for(st, key) <= st.count(key) + int(st.inbound.get(key, 0)):
			continue
		b.cooldown = 1.0
		if transport.send_armour(b, st, key):
			b.rollout.remove_at(0)
			b.add(key, -1)
			_cover(key, 1)


func _update_line(b: Building, dt: float) -> void:
	if Assembly.STATIONS.has(b.def_id):
		_update_assembly(b, dt)
		return
	if b.retool > 0.0:
		b.retool = maxf(0.0, b.retool - dt)
		b.status = "retool"
		return
	var r: Dictionary = b.rec
	var key := b.product_key()
	if not b.working:
		var cap := 14
		if Defs.PRODUCTS.has(b.recipe) and Defs.PRODUCTS[b.recipe].ship != "light":
			cap = 2
		else:
			cap = maxi(14, Fleet.pallet(b.recipe) * 3)
		if b.count(key) >= cap * (b.level * (1.0 + aid(b, "store")) if cap > 2 else 1.0):
			b.status = "output_full"
			_cool(b, dt)
			return
		for k: String in r.in:
			if b.count(k) < int(r.in[k]):
				b.status = "no_input"
				_cool(b, dt)
				return
		for k: String in r.in:
			b.add(k, -int(r.in[k]))
		if b.spec != "":
			spend(Defs.PRODUCTS[b.recipe].price * 0.5 * (Defs.SPECS[b.spec].cost - 1.0) * int(r.out), "Materials")
		b.working = true
		b.progress = 0.0
	b.status = "ok" if b.power > 0.99 else "low_power"
	var sp := b.speed
	if b.role in ["machine_shop", "engine_works", "chem_plant"]:
		sp *= Defs.PACES[b.pace][1]
		if b.role == "chem_plant":
			if rng.randf() < [0.0, 0.015, 0.09][b.pace] * (1.0 - aid(b, "calm")) * dt / Defs.DAY:
				_chem_accident(b)
				return
		else:
			b.condition = maxf(0.0, b.condition - 0.13 * Defs.PACES[b.pace][2] * maxf(0.25, 1.0 - aid(b, "care")) * dt)
	elif b.role == "foundry":
		b.heat = minf(1.0, b.heat + dt * b.power / 30.0 * (1.0 + aid(b, "warm")))
		sp *= 0.35 + 0.65 * b.heat
	b.progress += dt * sp / float(r.time)
	if b.progress >= 1.0:
		b.working = false
		b.progress = 0.0
		b.add(key, int(r.out))
		made[b.recipe] = int(made.get(b.recipe, 0)) + int(r.out)


func _chem_accident(b: Building) -> void:
	_abort_job(b)
	damage(b, 65)
	morale = maxf(0, morale - 8)
	var hit := 0
	for o: Building in buildings.values():
		if o != b and o.def.cat != "range" and Building.overlap(b.poly(b.def.get("hazard", Defs.HAZARD)), o.poly()):
			damage(o, 45)
			hit += 1
	exploded.emit(b.center() + Vector3(0, 3, 0), 2.2)
	toast.emit("bad", "Explosion at the %s." % b.def.name + (" %d buildings nearby were damaged." % hit if hit else " Nothing else was close enough to be hurt."))


func damage(b: Building, amount: float) -> void:
	b.condition = maxf(5.0, b.condition - amount * (1.0 - aid(b, "safe")))
	building_changed.emit(b)


# =============================================================== logistics ==
## Every unit still wanted, contracts by deadline.
func _demand_items() -> Array:
	var out := []
	var by_date := orders.duplicate()
	by_date.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.deadline < b.deadline)
	for o: Dictionary in by_date:
		for it: Dictionary in o.items:
			out.append(it)
	return out


func _matches(it: Dictionary, key: String) -> bool:
	if it.base != Defs.base_of(key) or int(it.done) >= int(it.need):
		return false
	if it.spec != "*" and it.spec != Defs.spec_of(key):
		return false
	return not it.has("stat") or stat_value(it.base, it.stat) >= int(it.min)


func _update_open_demand() -> void:
	_open = []
	for it: Dictionary in _demand_items():
		var left := int(it.need) - int(it.done)
		if left > 0 and _matches(it, Defs.make_key(it.base, "" if it.spec == "*" else it.spec)):
			_open.append({"base": it.base, "spec": it.spec, "left": left})
	for b: Building in buildings.values():
		if b.role in ["truck_depot", "rail_station"]:
			for k: String in b.stock:
				_cover(k, b.stock[k])
			for k: String in b.inbound:
				_cover(k, b.inbound[k])
			for t: Dictionary in b.trucks:
				if t.state == "out":
					for k: String in t.cargo:
						_cover(k, t.cargo[k])
	var rolling := trains.cargo()
	for k: String in rolling:
		_cover(k, rolling[k])


func _cover(key: String, n: int) -> void:
	for o: Dictionary in _open:
		if n <= 0:
			return
		if o.base == Defs.base_of(key) and (o.spec == "*" or o.spec == Defs.spec_of(key)):
			var k := mini(n, o.left)
			o.left -= k
			n -= k


func _open_for(key: String) -> int:
	var n := 0
	for o: Dictionary in _open:
		if o.base == Defs.base_of(key) and (o.spec == "*" or o.spec == Defs.spec_of(key)):
			n += int(o.left)
	return n


func _reserve(to: Building, key: String, n: int) -> void:
	if to.role in ["truck_depot", "rail_station"]:
		_cover(key, n)


## Hands goods to the customer. Returns the money they brought.
func _deliver(key: String, n: int, pos: Vector3) -> float:
	var base := Defs.base_of(key)
	var got := 0.0
	var surplus := 0
	var items := _demand_items()
	for i in n:
		var hit := {}
		for it: Dictionary in items:
			if _matches(it, key):
				hit = it
				break
		if hit.is_empty():
			surplus += 1
			got += unit_price(base) * SURPLUS
		else:
			hit.done = int(hit.done) + 1
			got += unit_price(base) * float(hit.get("pay", 1.0)) * mod("pay")
	delivered[base] = int(delivered.get(base, 0)) + n
	earn(got, "Sales")
	turnover += got
	sold.emit(pos, got)
	orders_changed.emit()
	return got


func _update_depot(b: Building, dt: float) -> void:
	b.status = "ok" if not b.highway_path.is_empty() and not transport.stalls.get(b.id, []).is_empty() else "no_road"
	for i in b.trucks.size():
		var t: Dictionary = b.trucks[i]
		if t.state == "away":
			t.t -= dt * mod("truck")
			if t.t <= 0.0 and transport.return_lorry(b.id, i):
				t.state = "back"
	var n := b.total()
	if n == 0 or b.status == "no_road":
		b.wait = 0.0
		return
	b.wait += dt
	var cap := int(Defs.lorries(b.def, b.level).cap)
	if b.cooldown > 0.0 or (n < cap and b.wait < 7.0):
		return
	for i in b.trucks.size():
		var t: Dictionary = b.trucks[i]
		if t.state == "idle" and transport.lorry_ready(b.id, i):
			t.cargo = _take(b, cap)
			t.state = "out"
			b.wait = 0.0
			b.cooldown = 3.0
			spend(250, "Transport")
			transport.send_lorry(b.id, i, t.cargo)
			return


static func _take(b: Building, cap: int) -> Dictionary:
	var out := {}
	for k: String in b.stock.keys():
		var n := mini(cap, b.count(k))
		if n > 0:
			out[k] = n
			b.add(k, -n)
			cap -= n
	return out


func _update_train(dt: float) -> void:
	var st := first_of("rail_station")
	if st:
		var guns := 0
		for k: String in st.stock:
			if Fleet.LOADS.get(Defs.base_of(k), {}).get("gun", false):
				guns += st.count(k)
		gun_rest = GUN_REST if guns > _guns_were else gun_rest - dt
		_guns_were = guns
	trains.update(dt)


# ================================================================== company ==
## What the company still needs for its next size: [{id, name, have, need, text, do}], empty at the top.
func growth() -> Array:
	if sandbox or stage + 1 >= Company.STAGES.size():
		return []
	var n: Dictionary = Company.STAGES[stage + 1].need
	return [
		{"id": "turnover", "name": "Sales", "have": turnover, "need": float(n.turnover), "text": "Everything your customers have paid so far. Contracts pay best, spare goods sell for less.", "do": ["panel", "contracts"]},
		{"id": "trust", "name": "Reputation", "have": trust, "need": float(n.trust), "text": "Grows with every contract delivered in time, falls with every one that is late.", "do": ["panel", "contracts"]},
		{"id": "workers", "name": "Workers", "have": float(workforce), "need": float(n.workers), "text": "More workshops need more hands, and hands need beds.", "do": ["panel", "workers"]},
	]


func _update_company() -> void:
	var g := growth()
	if g.is_empty() or g.any(func(x: Dictionary) -> bool: return x.have < x.need):
		return
	stage += 1
	news = stage
	Company.size = stage
	trust = minf(100, trust + 4)
	next_offer = minf(next_offer, day + 0.1)
	_links_due = true
	orders_changed.emit()
	grown.emit(stage)


# ========================================================= goods on their own ==
var _links_due := true
var _unlinked := {}          ## pairs the player has taken apart, "a:b"


## Nobody has to connect workshops by hand: what a building needs comes from the nearest one that has it, and finished
## goods go to the nearest dispatch, as long as a road leads there. One connection each time, it takes a moment.
func _update_links() -> void:
	if not _links_due or _topology_dirty or transport.dirty or transport.old_bays:
		return
	for r: Dictionary in transport.routes.values():   # connections that have become useless
		if r.get("auto", false) and not _useful(buildings[r.a], buildings[r.b]):
			transport.remove(r.id, true)
			return
	for b: Building in buildings.values():
		if not b.active or not _reached(b):
			continue
		if b.recipe != "":
			for k: String in b.rec.in:
				if _sources(b, k).is_empty() and _link_best(b, k, true):
					return
			if not Fleet.self_driving(b.recipe) and _takers(b).is_empty() and Defs.PRODUCTS.has(b.recipe) and _link_best(b, b.recipe, false):
				return
	_links_due = false


func _useful(a: Building, b: Building) -> bool:
	for k: String in transport.cargo(a, b):
		if (a.role == "warehouse" or k == (a.import_kind if a.role == "raw_yard" else a.recipe)) and (b.recipe == "" or b.rec.in.has(k)):
			return true
	return false


func _gives_now(a: Building, key: String) -> bool:
	if a.role == "warehouse":
		return transport.of_building(a.id).any(func(r: Dictionary) -> bool: return r.b == a.id and key in transport.cargo(buildings[r.a], a)) \
			or RailNet.is_stop(a) and rail.brings(a, key)
	return a.active and key == (a.import_kind if a.role == "raw_yard" else a.recipe)


func _sources(b: Building, key: String) -> Array:
	return transport.of_building(b.id).filter(func(r: Dictionary) -> bool:
		return r.b == b.id and r.error == "" and _gives_now(buildings[r.a], key) and Fleet.can_carry(r.type, key))


func _takers(b: Building) -> Array:
	return transport.of_building(b.id).filter(func(r: Dictionary) -> bool:
		return r.a == b.id and r.error == "" and wants(buildings[r.b], b.recipe) and Fleet.can_carry(r.type, b.recipe))


func _link_best(b: Building, key: String, into: bool) -> bool:
	var list := buildings.values().filter(func(o: Building) -> bool:
		return o != b and _reached(o) and not _unlinked.has("%d:%d" % ([o.id, b.id] if into else [b.id, o.id])) and transport.between(o.id, b.id).is_empty() \
			and (_gives_now(o, key) if into else (o.role in ["truck_depot", "rail_station"] and wants(o, key))))
	list.sort_custom(func(x: Building, y: Building) -> bool: return x.pos.distance_squared_to(b.pos) < y.pos.distance_squared_to(b.pos))
	for o: Building in list.slice(0, 3):
		if not transport.link(o if into else b, b if into else o).is_empty():
			return true
	return false


# ================================================================ contracts ==
func max_orders() -> int:
	return 3


func _update_orders() -> void:
	if day >= next_offer:
		next_offer = day + rng.randf_range(1.2, 2.2)
		if offers.size() < 4:
			offers.append(make_contract())
			orders_changed.emit()
	for i in range(offers.size() - 1, -1, -1):
		if day > float(offers[i].expires):
			offers.remove_at(i)
			orders_changed.emit()
	for i in range(orders.size() - 1, -1, -1):
		var o: Dictionary = orders[i]
		var left := 0
		for it: Dictionary in o.items:
			left += int(it.need) - int(it.done)
		if left == 0:
			orders.remove_at(i)
			earn(o.bonus, "Bonuses")
			trust = minf(100, trust + float(o.trust))
			toast.emit("good", "%s paid a bonus of %s for a finished contract." % [o.client, Defs.money(o.bonus)])
			orders_changed.emit()
		elif day > float(o.deadline):
			orders.remove_at(i)
			spend(o.penalty, "Penalties")
			trust = maxf(0, trust - float(o.trust) - 3)
			toast.emit("bad", "Contract with %s expired. Penalty %s." % [o.client, Defs.money(o.penalty)])
			orders_changed.emit()


## What all the buildings that are set to a product can make of it in a day.
func per_day(base: String) -> float:
	var n := 0.0
	for b: Building in buildings.values():
		if b.recipe == base:
			n += Defs.DAY / float(b.rec.time) * int(b.rec.out) * (1.0 + 0.4 * (b.level - 1)) * (0.5 if b.def.has("stage") and Assembly.STATIONS.has(b.def_id) else 1.0)
	return n


func make_contract(rush := false) -> Dictionary:
	var pool := []
	for p: String in Defs.PRODUCT_ORDER:
		if not unlock(p):
			continue
		var weight := 3 if Company.stage_of(p) >= stage - 1 else 1
		if per_day(p) > 0.0:   # customers ask for what they see
			weight *= 4
		if rush and not made.has(p):
			continue
		for i in weight:
			pool.append(p)
	if pool.is_empty():
		pool = ["rifle"]
	var base: String = pool[rng.randi() % pool.size()]
	var pr: Dictionary = Defs.PRODUCTS[base]
	# size the job by how long one line needs for it
	var work := rng.randf_range(2.5, 5.5) if not rush else rng.randf_range(1.2, 2.2)
	var rate := per_day(base)
	if rate <= 0.0:
		var r := Defs.recipe(Defs.BUILDINGS[Company.pick(Company.role_of(PlantFacts.maker_of(base)), base)], base)
		rate = Defs.DAY / float(r.time) * int(r.out) * 0.7
	var n := maxi(1, roundi(rate * 0.7 * work))
	if n > 12:
		n = roundi(n / 5.0) * 5
	var pay := rng.randf_range(1.1, 1.3) + trust * 0.002
	var it := {"base": base, "spec": "", "need": n, "done": 0}
	var slack := 7.0
	if unlock("specs") and not rush and rng.randf() < 0.4:
		var which := Defs.specs_for(base).slice(1)
		it.spec = which[rng.randi() % which.size()]
		pay += 0.08 + float(Defs.SPECS[it.spec].cost) - 1.0
	if unlock("design_bureau") and not rush and rng.randf() < 0.35:
		var stats: Array = pr.stats
		it.stat = stats[rng.randi() % stats.size()]
		it.min = mini(90, stat_value(base, it.stat) + Defs.STAT_STEP * rng.randi_range(0, 1))
		pay += 0.22
		slack += 3.0
	if rush:
		pay = 2.0
		slack = 4.0
	it.pay = pay
	var value := unit_price(base) * n * pay
	var clients: Array = Company.STAGES[4 if sandbox else stage][pr.ship]
	return {"id": _new_id(), "client": clients[rng.randi() % clients.size()] if not rush else clients[0], "items": [it], "rush": rush,
		"bonus": roundf(value * 0.12 / 100.0) * 100.0, "penalty": roundf(value * 0.08 / 100.0) * 100.0, "trust": 3.0 if not rush else 5.0,
		"days": ceilf((work * 1.4 + slack) * float(Defs.DIFFICULTY[difficulty].deadline)), "deadline": 0.0, "expires": day + 5.0}


func accept_offer(id: int) -> bool:
	if orders.size() >= max_orders():
		return false
	for i in offers.size():
		if offers[i].id == id:
			var o: Dictionary = offers[i]
			offers.remove_at(i)
			o.deadline = day + float(o.days)
			orders.append(o)
			orders_changed.emit()
			return true
	return false


func decline_offer(id: int) -> void:
	offers = offers.filter(func(o: Dictionary) -> bool: return o.id != id)
	orders_changed.emit()


# =================================================================== events ==
func _update_events() -> void:
	if sandbox or not event.is_empty() or day < next_event:
		return
	next_event = day + rng.randf_range(4.0, 7.0)
	var pool := []
	for e: Dictionary in Defs.EVENTS:
		if int(e.tier) > tier() or (e.has("max_morale") and morale > float(e.max_morale)):
			continue
		if e.has("needs") and first_role(e.needs) == null:
			continue
		if e.has("needs_zone") and tests_done.is_empty():
			continue
		if e.id == "rush" and (orders.size() >= max_orders() or made.is_empty()):
			continue
		for i in int(e.w):
			pool.append(e)
	if not pool.is_empty():
		fire_event(pool[rng.randi() % pool.size()].id)


func fire_event(id: String) -> void:
	for e: Dictionary in Defs.EVENTS:
		if e.id == id:
			event = {"id": id, "target": 0}
			if e.has("needs_building"):
				var c := []
				for b: Building in buildings.values():
					if b.def.cat == "production":
						c.append(b.id)
				if c.is_empty():
					event = {}
					return
				event.target = c[rng.randi() % c.size()]
			event_fired.emit(event_def())
			return


func event_def() -> Dictionary:
	for e: Dictionary in Defs.EVENTS:
		if e.id == event.get("id", ""):
			return _to_scale(e)
	return {}


## The sums in an event suit the size of the company.
func _to_scale(e: Dictionary) -> Dictionary:
	var k := float(Company.STAGES[stage].scale)
	if sandbox or k == 1.0:
		return e
	var out := e.duplicate(true)
	var find := RegEx.create_from_string("\\$[0-9,]+")
	for c: Dictionary in out.choices:
		if c.fx.has("money"):
			c.fx.money = roundf(float(c.fx.money) * k / 100.0) * 100.0
			var was := find.search(c.d)
			if was:
				c.d = c.d.replace(was.get_string(), Defs.money(absf(c.fx.money)))
	return out


func choose(index: int) -> void:
	var e := event_def()
	if e.is_empty():
		return
	var target := int(event.target)
	event = {}
	_apply_fx(e.choices[index].fx, target)


func _apply_fx(fx: Dictionary, target: int) -> void:
	if fx.has("money"):
		if fx.money < 0:
			spend(-fx.money, "Events")
		else:
			earn(fx.money, "Events")
	if fx.has("per_worker"):
		spend(-fx.per_worker * workforce, "Events")
	trust = clampf(trust + float(fx.get("trust", 0)), 0, 100)
	morale = clampf(morale + float(fx.get("morale", 0)), 0, 100)
	rp = maxf(0, rp + float(fx.get("rp", 0)))
	if fx.has("mod"):
		mods.append({"label": fx.label, "until": day + float(fx.days), "mul": fx.mod})
	if fx.has("gamble_trust"):
		var v: float = fx.gamble_trust[rng.randi() % 2]
		trust = clampf(trust + v, 0, 100)
		toast.emit("good" if v > 0 else "bad", "The inspectors enjoyed it. Reputation +%d." % v if v > 0 else "The inspectors were not amused. Reputation %d." % v)
	if fx.has("damage") and buildings.has(target):
		damage(buildings[target], fx.damage)
		exploded.emit(buildings[target].center() + Vector3(0, 4, 0), 0.9)
	if fx.has("rush_order"):
		var o := make_contract(true)
		o.deadline = day + float(o.days)
		orders.append(o)
		orders_changed.emit()
	if fx.has("demo"):
		demo_until = day + 3.0


# ================================================================ save/load ==
var note := ""             ## what the player has to know after loading an old game
const SAVED := ["next_id", "sandbox", "roads", "pylons", "cables", "pipes", "company", "difficulty", "day", "money", "trust", "morale", "workforce", "wage", "overtime", "rp", "permit",
	"stage", "turnover", "news", "_unlinked", "orders", "offers", "market", "mods", "event", "demo_until", "models", "made",
	"delivered", "tests_done", "train", "ledger", "ledger_prev", "next_event", "next_offer", "bailouts", "zones", "test", "field_day", "field_rp"]


func to_dict() -> Dictionary:
	var d := {"version": 9}
	for k: String in SAVED:
		d[k] = get(k)
	d.buildings = buildings.values().map(func(b: Building) -> Dictionary: return b.to_dict())
	d.transport = transport.to_dict()
	d.rail = rail.to_dict()
	d.sections = sections.list.values()
	return d.duplicate(true)


## Call on a fresh Sim before any view is attached.
func from_dict(d: Dictionary) -> void:
	var version := int(d.get("version", 0))
	if version < 7:
		_without_ships(d)
	if version < 8 and version >= 4:
		_stretch(d)
	for k: String in SAVED:
		if d.has(k):
			set(k, d[k])
	for p: String in Defs.PRODUCTS:   # what is new since then
		if not models.has(p):
			var z := {}
			for x: String in Defs.PRODUCTS[p].stats:
				z[x] = 0
			models[p] = {"cert": z.duplicate(), "draft": z.duplicate(), "repeat": 0}
	Company.size = 4 if sandbox else stage
	for r: Dictionary in roads.values():   # older saves know only one kind of road
		if not r.has("kind"):
			r.kind = "asphalt"
	for bd: Dictionary in d.buildings:
		var b := Building.from_dict(bd)
		buildings[b.id] = b
	rail.from_dict(d.get("rail", {}))
	for x: Dictionary in d.get("sections", []):
		sections.list[x.id] = x
	if version < 3:
		_mend()
	if version < 6:
		_old_highway()
	if version == 6:
		_new_gate()
	if version < 8:
		_make_room()
	sections.fill()
	_changed()
	if version >= 4:
		transport.dirty = false
		_refresh_topology()
		transport.from_dict(d.transport)
		if version < 5:
			_start_line()
		if version < 8:
			_changed()   # gates and stalls have other places now
			transport.old_bays = true   # see Transport.mend
	else:
		_start_line()
		_from_conveyors(d)
	_update_people(0.0)
	_update_open_demand()


## Older saves have one job in an assembly hall, now it is a car on the line.
func _start_line() -> void:
	for b: Building in buildings.values():
		if Assembly.STATIONS.has(b.def_id) and b.working:
			b.line = []
			for i: int in Assembly.STATIONS[b.def_id]:
				b.line.append(b.product_key() if i == 0 else "")


## Saves from the time of the conveyors: every conveyor becomes a connection with two vehicles, roads included.
## Where no road fits the price of the conveyor comes back.
func _from_conveyors(d: Dictionary) -> void:
	for b: Building in buildings.values():
		for t: Dictionary in b.trucks:   # lorries are all at home again
			for k: String in t.cargo:
				b.add(k, t.cargo[k])
			t.state = "idle"
			t.cargo = {}
	for m: Dictionary in d.get("movers", []):
		if m.kind == "goods" and buildings.has(m.to):
			buildings[m.to].add(m.key, 1)
	_refresh_topology()
	var purse := money
	var books := ledger.duplicate()
	var lost := 0
	var back := 0.0
	for x: Dictionary in d.get("belts", []):
		for it: Array in x.items:
			buildings[x.b].add(it[0], 1)
		var a: Building = buildings[x.a]
		var b: Building = buildings[x.b]
		if not transport.between(a.id, b.id).is_empty():
			continue
		money = 1.0e9
		var made_ := transport.join(a, b)
		if made_.is_empty():
			lost += 1
			back += Geo.length(x.line) * 60.0
		else:
			transport.buy(made_.id, true)
	money = purse + back
	ledger = books
	if d.has("belts") and not d.belts.is_empty():
		note = "Conveyors are gone: forklifts and other vehicles do their work now, and roads were added for them."
		if lost:
			note += " %d could not be replaced, %s came back. Connect those buildings again." % [lost, Defs.money(back)]
