class_name Sim
extends SimLand
## The whole game state and its rules. Runs without any scene, so it can be tested headless.
## Views listen to the signals and read the public fields; they never write to them.

const TICK := 0.1
const SURPLUS := 0.7  ## share of the price paid for goods nobody ordered

var company := "Ordnance Works"
var difficulty := "standard"
var day := 0.0
var trust := 50.0
var morale := 60.0
var workforce := 30
var wage := 1
var overtime := false
var rp := 0.0
var directive := 0
var goal_done := []      ## delivered units per goal of the current directive
var directive_ready := false
var orders := []         ## accepted contracts
var offers := []
var market := {"steel": 1.0, "chemicals": 1.0, "electronics": 1.0}
var mods := []           ## [{label,until,mul}]
var event := {}          ## pending event, waits for the player
var field_day := -1          ## day on which field_rp was earned
var field_rp := 0.0
var demo_until := -1.0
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
	for u: String in Defs.START_UNLOCKS:
		unlocked[u] = true
	for p: String in Defs.PRODUCTS:
		var z := {}
		for s: String in Defs.PRODUCTS[p].stats:
			z[s] = 0
		models[p] = {"cert": z.duplicate(), "draft": z.duplicate(), "repeat": 0}
	_begin_directive(0)
	_lay(plan_road(start_road(), true))
	var spot := beside_road("hq", HQ_AT)
	_place("hq", spot[0], spot[1])
	_place("power_plant", Vector2(-176, -62), -0.2)
	_changed()
	_refresh_topology()
	if sandbox:
		make_sandbox()


const HQ_AT := Vector2(-188, 14)


## The road every plant starts with, from the highway past the headquarters.
static func start_road() -> PackedVector2Array:
	var pts := Geo.arc(Vector2(Geo.road_x(38), 38), Vector2(1, 0.12).normalized(), Vector2(-206, 34), 1.5)
	pts.append_array(Geo.arc(pts[-1], (pts[-1] - pts[-2]).normalized(), Vector2(-150, 52), 1.5).slice(1))
	return pts


## Older saves have loose roads and a headquarters that stands on one.
func _mend() -> void:
	_weave_roads()
	var hq := first_of("hq")
	var on_road := func(r: Dictionary) -> bool:
		return range(r.pts.size() - 1).any(func(i: int) -> bool: return hq.crosses(r.pts[i], r.pts[i + 1], Geo.ROAD_W))
	if hq == null or not roads.values().any(on_road):
		return
	buildings.erase(hq.id)
	for p: Vector2 in [HQ_AT, HQ_AT + Vector2(6, 0), HQ_AT + Vector2(-6, 0), Vector2(-190, 48), Vector2(-178, 50), Vector2(-204, 50), Vector2(-212, 16)]:
		var spot := beside_road("hq", p)
		if not spot.is_empty() and check_place("hq", spot[0], spot[1]) in ["", "Not enough money"]:
			hq.pos = spot[0]
			hq.yaw = spot[1]
			break
	var order := buildings.duplicate()   # it stays the first in the list
	buildings.clear()
	buildings[hq.id] = hq
	buildings.merge(order)


## Everything unlocked, nothing costs anything, no directives.
func make_sandbox() -> void:
	sandbox = true
	money = 999999999.0
	rp = 9999.0
	trust = 80.0
	morale = 90.0
	directive = Defs.DIRECTIVES.size()
	directive_ready = false
	event = {}
	next_offer = day


## Sandbox: fills every building with what it needs.
func fill_stocks() -> void:
	for b: Building in buildings.values():
		b.condition = 100.0
		if b.recipe != "":
			for k: String in Defs.RECIPES[b.recipe]["in"]:
				b.stock[k] = maxi(int(b.stock.get(k, 0)), int(Defs.RECIPES[b.recipe]["in"][k]) * 8)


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
		_update_mods()
		_update_open_demand()
		_update_directive()
		_update_orders()
	_update_power(dt)
	for b: Building in buildings.values():
		_update_building(b, dt)
	transport.advance(dt)
	_update_movers(dt)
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
	if money < -60000.0:
		bailouts += 1
		earn(220000, "Bailout")
		trust = maxf(0, trust - 12)
		toast.emit("bad", "The ministry covered your debts with $220,000. Trust has dropped.")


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
	if sandbox:
		return 5
	return int(Defs.DIRECTIVES[mini(directive, Defs.DIRECTIVES.size() - 1)].tier)


# =============================================================== buildings ==
func upgrade_cost(b: Building) -> float:
	return float(b.def.cost) * (0.8 if b.level == 1 else 1.5)


## Empty string when the building can be upgraded, otherwise why not.
func check_upgrade(b: Building) -> String:
	if b.level >= 3:
		return "Fully upgraded"
	if tier() < b.level + 1:
		return "Available after directive %d" % _first_directive_of_tier(b.level + 1)
	return "" if can_pay(upgrade_cost(b)) else "Not enough money"


func _first_directive_of_tier(t: int) -> int:
	for i in Defs.DIRECTIVES.size():
		if int(Defs.DIRECTIVES[i].tier) >= t:
			return i
	return Defs.DIRECTIVES.size()


func upgrade(b: Building) -> bool:
	if check_upgrade(b) != "":
		return false
	spend(upgrade_cost(b), "Construction")
	b.level += 1
	if b.def_id == "truck_depot":
		_fit_trucks(b)
	_topology_dirty = true
	building_changed.emit(b)
	return true


func set_recipe(b: Building, recipe: String) -> void:
	if b.recipe == recipe:
		return
	_abort_job(b)
	b.recipe = recipe
	b.retool = 10.0
	building_changed.emit(b)


func set_spec(b: Building, spec: String) -> void:
	if b.spec == spec:
		return
	b.spec = spec
	b.retool = maxf(b.retool, 5.0)
	building_changed.emit(b)


## Hands unfinished material back so switching never destroys goods.
func _abort_job(b: Building) -> void:
	if b.working:
		for k: String in Defs.RECIPES[b.recipe].in:
			b.add(k, int(Defs.RECIPES[b.recipe].in[k]))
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
	if b.def_id in ["raw_yard", "warehouse"]:
		return true
	if not b.def.has("recipes"):
		return false
	if Defs.is_product(key) and (Defs.PRODUCTS[Defs.base_of(key)].ship == "sea" or Fleet.self_driving(key)):
		return false
	return not Defs.RECIPES[b.recipe].in.has(key)


## Highest amount of a good the building wants to hold, counting what is on the way.
func capacity_for(b: Building, key: String) -> int:
	if b.def_id == "warehouse":
		if Defs.is_product(key) and Defs.PRODUCTS[Defs.base_of(key)].ship != "light":
			return 0
		return maxi(40, Fleet.pallet(key) * 4) * b.level
	if b.def.has("recipes"):
		var need: int = int(Defs.RECIPES[b.recipe].in.get(key, 0))
		return need * 2 + Fleet.pallet(key) * 2 if need > 0 else 0
	if b.def_id in ["truck_depot", "rail_station"]:
		var base := Defs.base_of(key)
		if not Defs.PRODUCTS.has(base) or Defs.PRODUCTS[base].ship == "sea":
			return 0
		if b.def_id == "truck_depot":
			if Defs.PRODUCTS[base].ship != "light" or b.highway_path.is_empty():
				return 0
		elif int(Defs.PRODUCTS[base].rail) > b.level:
			return 0
		var have := b.count(key) + int(b.inbound.get(key, 0))
		var wanted := _open_for(key)
		if b.sell and b.total() < 80 * b.level:
			wanted = maxi(wanted, 40 * b.level - have if Defs.PRODUCTS[base].ship == "light" else (2 - have if wanted <= 0 else 0))
		return have + wanted if b.total() < 120 * b.level else 0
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
			_nets[b.net].demand += b.power_need()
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
				spend((300.0 + 1500.0 * load_) * b.level * (2.0 if b.boost else 1.0) * mod("fuel") / Defs.DAY * dt, "Fuel")
		else:
			b.power = ratio


func plant_output(b: Building) -> float:
	if not b.active:
		return 0.0
	var staff := float(b.staffed) / maxf(1, b.slots())
	return float(b.def.supply) * (1.0 + 0.6 * (b.level - 1)) * (1.3 if b.boost else 1.0) * staff * mod("power")


func check_permit() -> String:
	if permit >= Defs.PERMITS.size() - 1:
		return "Highest permit"
	var p: Dictionary = Defs.PERMITS[permit + 1]
	if tier() < int(p.tier):
		return "Available after directive %d" % _first_directive_of_tier(int(p.tier))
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
func beds() -> int:
	var n := 40
	for b: Building in buildings.values():
		if b.def.has("beds"):
			n += int(b.def.beds) * b.level
	return n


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
		n += b.slots() if b.active else 0
	return n


func morale_parts() -> Array:
	var canteens := 0.0
	for b: Building in buildings.values():
		if b.def.has("serves"):
			canteens += float(b.def.serves) * b.level * b.power * (float(b.staffed) / maxf(1, b.slots()))
	var parts := [["Base", 55.0], [Defs.WAGES[wage][0] + " wages", Defs.WAGES[wage][2]],
		["Canteen", 17.0 * minf(1.0, canteens / maxf(1, workforce))]]
	if overtime:
		parts.append(["Overtime", -20.0])
	if jobs() > workforce:
		parts.append(["Understaffed", -8.0 * clampf(float(jobs() - workforce) / maxf(1, workforce) * 3.0, 0.0, 1.0)])
	return parts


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
		b.staffed = mini(left, b.slots()) if b.active else 0
		left -= b.staffed
		busy_workers += b.staffed


# ============================================================== production ==
func _update_building(b: Building, dt: float) -> void:
	if b.def.cat == "range" or b.def_id == "hq":
		return
	b.cooldown = maxf(0, b.cooldown - dt)
	var staff := float(b.staffed) / maxf(1, b.slots())
	var cond := 1.0 if b.condition >= 60.0 else 0.4 + b.condition / 100.0
	b.speed = staff * b.power * productivity() * (1.0 + 0.1 * b.stars()) * (1.0 + 0.4 * (b.level - 1)) \
		* cond * (1.1 if b.road_link else 1.0) * mod("speed")
	if b.condition < 60.0 and b.auto_service:
		service(b)
	if not b.active:
		b.status = "paused"
		b.speed = 0.0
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
	match b.def_id:
		"raw_yard":
			_update_yard(b, dt)
		"design_bureau":
			rp += 0.16 * b.speed * mod("research") * dt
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
	if b.def_id == "foundry":
		b.heat = maxf(0.0, b.heat - dt / 45.0)


func _update_yard(b: Building, dt: float) -> void:
	if b.count(b.import_kind) >= Fleet.pallet(b.import_kind) * 2 * b.level:
		b.status = "output_full"
		return
	if money < price_of(b.import_kind):
		b.status = "no_money"
		return
	b.status = "ok"
	b.progress += dt * b.speed / (0.75 if b.import_kind != "electronics" else 2.2)
	while b.progress >= 1.0:
		b.progress -= 1.0
		spend(price_of(b.import_kind), "Materials")
		b.add(b.import_kind, 1)


func _update_line(b: Building, dt: float) -> void:
	if b.retool > 0.0:
		b.retool = maxf(0.0, b.retool - dt)
		b.status = "retool"
		return
	var r: Dictionary = Defs.RECIPES[b.recipe]
	var key := b.product_key()
	if not b.working:
		var cap := 14
		if Defs.PRODUCTS.has(b.recipe) and Defs.PRODUCTS[b.recipe].ship != "light":
			cap = {"heavy": 2, "sea": 1}[Defs.PRODUCTS[b.recipe].ship]
		else:
			cap = maxi(14, Fleet.pallet(b.recipe) * 3)
		if b.count(key) >= cap * (b.level if cap > 2 else 1):
			b.status = "output_full"
			_cool(b, dt)
			_send_heavy(b)
			return
		for k: String in r.in:
			if b.count(k) < int(r.in[k]):
				b.status = "no_input"
				_cool(b, dt)
				_send_heavy(b)
				return
		for k: String in r.in:
			b.add(k, -int(r.in[k]))
		if b.spec != "":
			spend(Defs.PRODUCTS[b.recipe].price * 0.5 * (Defs.SPECS[b.spec].cost - 1.0) * int(r.out), "Materials")
		b.working = true
		b.progress = 0.0
	b.status = "ok" if b.power > 0.99 else "low_power"
	var sp := b.speed
	if b.def_id in ["machine_shop", "engine_works", "chem_plant"]:
		sp *= Defs.PACES[b.pace][1]
		if b.def_id == "chem_plant":
			if rng.randf() < [0.0, 0.015, 0.09][b.pace] * dt / Defs.DAY:
				_chem_accident(b)
				return
		else:
			b.condition = maxf(0.0, b.condition - 0.13 * Defs.PACES[b.pace][2] * dt)
	elif b.def_id == "foundry":
		b.heat = minf(1.0, b.heat + dt * b.power / 30.0)
		sp *= 0.35 + 0.65 * b.heat
	b.progress += dt * sp / float(r.time)
	if b.progress >= 1.0:
		b.working = false
		b.progress = 0.0
		b.add(key, int(r.out))
		made[b.recipe] = int(made.get(b.recipe, 0)) + int(r.out)
	_send_heavy(b)


func _chem_accident(b: Building) -> void:
	_abort_job(b)
	damage(b, 65)
	morale = maxf(0, morale - 8)
	var hit := 0
	for o: Building in buildings.values():
		if o != b and o.def.cat != "range" and Building.overlap(b.poly(Defs.HAZARD), o.poly()):
			damage(o, 45)
			hit += 1
	exploded.emit(b.center() + Vector3(0, 3, 0), 2.2)
	toast.emit("bad", "Explosion at the Chemical Plant." + (" %d buildings nearby were damaged." % hit if hit else " Nothing else was close enough to be hurt."))


func damage(b: Building, amount: float) -> void:
	b.condition = maxf(5.0, b.condition - amount)
	building_changed.emit(b)


# =============================================================== logistics ==
## Every unit still wanted: the directive first, then contracts by deadline.
func _demand_items() -> Array:
	var out := []
	var by_date := orders.duplicate()
	by_date.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.deadline < b.deadline)
	if directive < Defs.DIRECTIVES.size():
		var goals: Array = Defs.DIRECTIVES[directive].goals
		for i in goals.size():
			if goals[i].k == "deliver":
				out.append({"base": goals[i].a, "spec": "*", "need": goals[i].n, "done": goal_done[i], "goal": i})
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
		if b.def_id in ["truck_depot", "rail_station"]:
			for k: String in b.stock:
				_cover(k, b.stock[k])
			for k: String in b.inbound:
				_cover(k, b.inbound[k])
			for t: Dictionary in b.trucks:
				if t.state == "out":
					for k: String in t.cargo:
						_cover(k, t.cargo[k])
	for k: String in train.cargo:
		_cover(k, train.cargo[k])
	for m: Dictionary in movers.values():
		if m.kind == "ship":
			_cover(m.key, 1)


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
	if to.def_id in ["truck_depot", "rail_station"]:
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
			if hit.has("goal"):
				goal_done[hit.goal] = hit.done
				got += unit_price(base)
			else:
				got += unit_price(base) * float(hit.get("pay", 1.0)) * mod("pay")
	delivered[base] = int(delivered.get(base, 0)) + n
	earn(got, "Sales")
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
	var cap := int(Defs.TRUCKS[b.level - 1].cap)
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


func _add_mover(m: Dictionary) -> void:
	m.id = _new_id()
	m.s = 0.0
	m.len = Geo.length3(m.pts)
	movers[m.id] = m
	mover_added.emit(m)


func _update_movers(dt: float) -> void:
	for id: int in movers.keys():
		var m: Dictionary = movers[id]
		m.s += float(m.speed) * dt
		if m.s < m.len:
			continue
		_deliver(m.key, 1, m.pts[m.pts.size() - 1])
		_drop_mover(id)


## Armour drives to the station by itself, ships leave on their own keel. Guns need a connection like other goods.
func _send_heavy(b: Building) -> void:
	if b.cooldown > 0.0 or b.stock.is_empty():
		return
	for key: String in b.stock.keys():
		var base := Defs.base_of(key)
		if not Defs.PRODUCTS.has(base):
			continue
		if Defs.PRODUCTS[base].ship == "sea":
			if _open_for(key) > 0 or b.sell:
				b.add(key, -1)
				b.cooldown = 4.0
				_cover(key, 1)
				_add_mover({"kind": "ship", "key": key, "owner": b.id, "speed": 6.0,
					"pts": PackedVector3Array([b.at(10, 0), b.at(70, 0), b.at(130, 12), b.at(190, 50), b.at(330, 220)])})
			return
		if not Fleet.self_driving(key):
			continue
		var st := first_of("rail_station")
		if st == null or capacity_for(st, key) <= st.count(key) + int(st.inbound.get(key, 0)):
			continue
		b.cooldown = 2.5
		if transport.send_armour(b, st, key):
			b.add(key, -1)
			_cover(key, 1)
		return


func _update_train(dt: float) -> void:
	var st := first_of("rail_station")
	if st == null:
		return
	var stop := st.pos.x + 38.0
	match train.state:
		"away":
			train.t -= dt * mod("rail")
			if train.t <= 0.0 and mod("rail") > 0.0 and st.staffed > 0 and st.power > 0.0 and st.total() > 0:
				st.wait += dt
				if st.wait > 5.0 or st.total() >= 12:
					train.state = "in"
					train.x = -Geo.HX - 180.0
					st.wait = 0.0
		"in":
			var d: float = stop - train.x
			train.x += minf(d, clampf(d * 0.3, 1.0, 26.0) * dt)
			if d < 0.15:
				train.state = "load"
				train.t = 7.0
		"load":
			train.t -= dt * st.speed
			if train.t <= 0.0:
				var w: Dictionary = Defs.TRAINS[st.level - 1]
				var wagons := int(w.wagons)
				for k: String in st.stock.keys():
					var heavy: bool = Defs.PRODUCTS[Defs.base_of(k)].ship == "heavy"
					while wagons > 0 and st.count(k) > 0:
						var n := mini(st.count(k), 1 if heavy else int(w.cap))
						train.cargo[k] = int(train.cargo.get(k, 0)) + n
						st.add(k, -n)
						wagons -= 1
				spend(1500, "Transport")
				train.state = "out"
				train.t = 0.0
		"out":
			train.t += dt
			train.x -= minf(22.0, 1.0 + train.t * 3.0) * dt
			if train.x < -Geo.HX - 160.0:
				for k: String in train.cargo:
					_deliver(k, train.cargo[k], Vector3(-Geo.HX + 40.0, 0, Geo.rail_z(-Geo.HX + 40.0)))
				train.cargo = {}
				train.state = "away"
				train.t = 8.0


# =============================================================== directives ==
func _begin_directive(i: int) -> void:
	directive = i
	directive_ready = false
	goal_done = []
	if i < Defs.DIRECTIVES.size():
		for g: Dictionary in Defs.DIRECTIVES[i].goals:
			goal_done.append(0)


func goal_progress(i: int) -> int:
	var g: Dictionary = Defs.DIRECTIVES[directive].goals[i]
	var n := 0
	match g.k:
		"build":
			n = count_def(g.a)
		"powered":
			for b: Building in buildings.values():
				if b.net >= 0 and not b.def.has("supply") and b.power > 0.0:
					n += 1
		"route":
			n = transport.routes.size()
		"make":
			n = int(made.get(g.a, 0))
		"deliver":
			n = int(goal_done[i])
		"road":
			for b: Building in buildings.values():
				if b.def_id == "truck_depot" and not b.highway_path.is_empty():
					n = 1
		"zone":
			n = zones.size()
		"test":
			n = int(tests_done.get(g.a, 0))
		"certify":
			n = certified_levels()
	return mini(n, int(g.n))


func _update_directive() -> void:
	if directive >= Defs.DIRECTIVES.size() or directive_ready:
		return
	var goals: Array = Defs.DIRECTIVES[directive].goals
	for i in goals.size():
		if goal_progress(i) < int(goals[i].n):
			return
	directive_ready = true
	directive_done.emit(directive)


## Called when the player accepts the reward.
func claim_directive() -> void:
	if not directive_ready:
		return
	var d: Dictionary = Defs.DIRECTIVES[directive]
	earn(d.reward, "Rewards")
	trust = minf(100, trust + 6)
	for u: String in d.unlock:
		unlocked[u] = true
	_begin_directive(directive + 1)
	next_offer = minf(next_offer, day + 0.2)
	orders_changed.emit()


# ================================================================ contracts ==
func max_orders() -> int:
	return 3


func _update_orders() -> void:
	if directive >= 2 and day >= next_offer:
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


func make_contract(rush := false) -> Dictionary:
	var pool := []
	for p: String in Defs.PRODUCT_ORDER:
		if not unlock(p):
			continue
		var weight := 3 if int(Defs.PRODUCTS[p].tier) >= tier() - 1 else 1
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
	var per_day := Defs.DAY / float(Defs.RECIPES[base].time) * int(Defs.RECIPES[base].out) * 0.8
	var n := maxi(1, roundi(per_day * work))
	if n > 12:
		n = roundi(n / 5.0) * 5
	if pr.ship == "sea":
		n = 1
		work = float(Defs.RECIPES[base].time) / Defs.DAY * 1.8
	var pay := rng.randf_range(1.1, 1.3) + trust * 0.002
	var it := {"base": base, "spec": "", "need": n, "done": 0}
	var slack := 4.5
	if unlock("specs") and not rush and rng.randf() < 0.4:
		it.spec = "arctic" if rng.randf() < 0.5 else "desert"
		pay += 0.2
	if unlock("design_bureau") and not rush and rng.randf() < 0.35:
		var stats: Array = pr.stats
		it.stat = stats[rng.randi() % stats.size()]
		it.min = mini(90, stat_value(base, it.stat) + Defs.STAT_STEP * rng.randi_range(0, 1))
		pay += 0.22
		slack += 3.0
	if rush:
		pay = 2.0
		slack = 2.0
	it.pay = pay
	var value := unit_price(base) * n * pay
	var clients: Array = Defs.CLIENTS[pr.ship]
	return {"id": _new_id(), "client": clients[rng.randi() % clients.size()] if not rush else "Front Command", "items": [it], "rush": rush,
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
	if sandbox or not event.is_empty() or directive < 1 or day < next_event:
		return
	next_event = day + rng.randf_range(4.0, 7.0)
	var pool := []
	for e: Dictionary in Defs.EVENTS:
		if int(e.tier) > tier() or (e.has("max_morale") and morale > float(e.max_morale)):
			continue
		if e.has("needs") and count_def(e.needs) == 0:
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
			event_fired.emit(e)
			return


func event_def() -> Dictionary:
	for e: Dictionary in Defs.EVENTS:
		if e.id == event.get("id", ""):
			return e
	return {}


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
		toast.emit("good" if v > 0 else "bad", "The inspectors enjoyed it. Trust +%d." % v if v > 0 else "The inspectors were not amused. Trust %d." % v)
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
const SAVED := ["next_id", "sandbox", "roads", "pylons", "cables", "company", "difficulty", "day", "money", "trust", "morale", "workforce", "wage", "overtime", "rp", "permit",
	"unlocked", "directive", "goal_done", "directive_ready", "orders", "offers", "market", "mods", "event", "demo_until", "models", "made",
	"delivered", "tests_done", "train", "ledger", "ledger_prev", "next_event", "next_offer", "bailouts", "zones", "test", "field_day", "field_rp"]


func to_dict() -> Dictionary:
	var d := {"version": 4}
	for k: String in SAVED:
		d[k] = get(k)
	d.buildings = buildings.values().map(func(b: Building) -> Dictionary: return b.to_dict())
	d.transport = transport.to_dict()
	d.sections = sections.list.values()
	d.movers = movers.values()
	return d.duplicate(true)


## Call on a fresh Sim before any view is attached.
func from_dict(d: Dictionary) -> void:
	for k: String in SAVED:
		if d.has(k):
			set(k, d[k])
	for bd: Dictionary in d.buildings:
		var b := Building.from_dict(bd)
		buildings[b.id] = b
	for m: Dictionary in d.movers:
		if m.kind == "ship":
			movers[m.id] = m
	for x: Dictionary in d.get("sections", []):
		sections.list[x.id] = x
	var version := int(d.get("version", 0))
	if version < 3:
		_mend()
	sections.fill()
	_changed()
	if version >= 4:
		transport.dirty = false
		_refresh_topology()
		transport.from_dict(d.transport)
	else:
		_from_conveyors(d)
	_update_people(0.0)
	_update_open_demand()


## Saves from the time of the conveyors: every conveyor becomes a connection with two vehicles, roads included.
## Where no road fits the price of the conveyor comes back.
func _from_conveyors(d: Dictionary) -> void:
	for b: Building in buildings.values():
		for t: Dictionary in b.trucks:   # lorries are all at home again
			for k: String in t.cargo:
				b.add(k, t.cargo[k])
			t.state = "idle"
			t.cargo = {}
	for m: Dictionary in d.movers:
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
