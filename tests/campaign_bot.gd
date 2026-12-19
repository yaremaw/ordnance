extends SceneTree
## Plays the whole campaign without graphics and prints pacing and cash.
##   godot --headless --path . -s tests/campaign_bot.gd
## Exits with code 1 if a rule breaks or the campaign cannot be finished.

const SLACK := 1.25        ## carrying goods through the houses takes its time

var s: Sim
var ok := true
var tool: TestBuilder
var log_toasts := false
var last_event_day := 0.0
var blocks := {}
var spent := {}               ## what the vehicles of every connection do, in tenths of a second


func _init() -> void:
	s = Sim.new()
	s.event_fired.connect(func(e: Dictionary) -> void: s.choose.call_deferred(0))
	s.toast.connect(func(k: String, t: String) -> void:
		if log_toasts or k == "bad": print("   [%s d%.1f] %s" % [k, s.day, t]))
	s.new_game("standard", "Bot", 12345)
	tool = TestBuilder.new(s)
	var t0 := Time.get_ticks_msec()
	run()
	save_load_check()
	ok = ok and tool.errors.is_empty()
	print("real time %d ms, sim days %.1f, %s" % [Time.get_ticks_msec() - t0, s.day, "PASS" if ok else "FAIL"])
	quit(0 if ok else 1)


func fail(t: String) -> void:
	ok = false
	print("!! FAIL d%.1f: %s" % [s.day, t])


func put(id: String, x: float, z: float, yaw := 0.0) -> Building:
	var need := float(Defs.BUILDINGS[id].cost)
	if not until(func() -> bool: return s.money > need + 9000, 60, "money for " + id):
		return null
	return tool.put(id, x, z, yaw)


## A building of the layout, beside its street.
func site(id: String) -> Building:
	var x: Array = TestLayout.SITES[id]
	var need := float(Defs.BUILDINGS[x[0]].cost)
	if not until(func() -> bool: return s.money > need + 9000, 60, "money for " + id):
		return null
	return tool.put_by(x[0], x[1], x[2])


func street(id: String) -> void:
	until(func() -> bool: return s.money > 45000, 60, "money for a road")
	tool.road(TestLayout.STREETS[id])


func link(a: Building, b: Building, count := 1, type := "") -> void:
	var p := s.transport.plan(a, b, type)
	var need: float = p.cost * (1 + count) + 15000
	until(func() -> bool: return s.money > need, 60, "money for vehicles")
	tool.link(a, b, count, type)


func more(a: Building, b: Building, count := 1) -> void:
	var r := s.transport.between(a.id, b.id)
	for i in count:
		until(func() -> bool: return s.money > Fleet.TYPES[r.type].cost + 15000, 60, "money for a vehicle")
		if not s.transport.buy(r.id):
			fail("vehicle %s->%s: %s" % [a.def_id, b.def_id, s.transport.check_buy(r.id)])


## Other goods need another machine.
func machine(a: Building, b: Building, type: String, count: int) -> void:
	var r := s.transport.between(a.id, b.id)
	until(func() -> bool: return s.money > Fleet.TYPES[type].cost + 15000, 60, "money for a vehicle")
	if r.type != type and not s.transport.set_type(r.id, type):
		fail("%s %s->%s: %s" % [type, a.def_id, b.def_id, s.transport.check_type(r.id, type)])
	more(a, b, count - 1)


func wire(a: Building, b: Building) -> void:
	until(func() -> bool: return s.money > 25000, 60, "money for a power line")
	tool.wire(a, b)


func zone(corners: Array) -> void:
	var p := PackedVector2Array(corners)
	until(func() -> bool: return s.money > 130000, 60, "money for land")
	if not s.set_zone(p):
		fail("zone: %s, %d m2" % [s.check_zone(p).error, Geo.area(p)])


func staff() -> void:
	while s.workforce < s.jobs() and s.workforce < s.beds() and s.money > 3000:
		if s.hire(mini(5, s.jobs() - s.workforce)) == 0:
			break


func step(secs: float) -> void:
	for i in int(secs / 0.1):
		s._tick(0.1)
		if OS.has_environment("BOT_LOG") and int(s.day * 2) != int((s.day - 0.1 / Defs.DAY) * 2):
			print("  d%.1f money %s" % [s.day, Defs.money(s.money)])
			for b: Building in s.buildings.values():
				if b.def.cat != "people" and b.def_id not in ["hq", "power_plant"]:
					print("      %-14s %-12s sp %.2f %s in %s" % [b.def_id, b.status, b.speed, b.stock, b.inbound])
			for v: Rig in s.transport.traffic.rigs.values():
				print("      %s %s side %d %.0f/%.0f %s idle %.0f" % [v.type, v.state, v.side, v.s, v.leg.length if v.leg else 0, v.load, v.idle])
		if OS.has_environment("SPENT"):
			for v: Rig in s.transport.traffic.rigs.values():
				if v.route:
					var r: Dictionary = s.transport.routes[v.route]
					var st := s.transport.stage(r, v.side, v.bay)
					var k := "%s>%s %s" % [s.buildings[r.a].def_id, s.buildings[r.b].def_id, v.type]
					var what: String = v.state + ("%d" % v.side)
					if v.state == "wait":
						what += "+" if st.go else ("~" if not st.list.is_empty() else "")
					if v.state == "load" and v.t <= 0.0:
						what += " no bay" if s.transport._free_bay(r, 1 - v.side) < 0 else " road"
					if what.ends_with(" road"):
						var o: Rig = s.transport.traffic.rigs.get(v.blocked[0]) if not v.blocked.is_empty() else null
						var who := "polite" if o == null else "%s%d of %s" % [o.state, o.side, "%s>%s" % [s.buildings[s.transport.routes[o.route].a].def_id, s.buildings[s.transport.routes[o.route].b].def_id] if o.route else o.type]
						blocks.get_or_add(k, {})[who] = int(blocks[k].get(who, 0)) + 1
					spent.get_or_add(k, {})[what] = int(spent[k].get(what, 0)) + 1
		if i % 20 == 0:
			staff()
			take_orders()


## Signs only what a line is already making in the standard specification.
func take_orders() -> void:
	var making := {}
	for b: Building in s.buildings.values():
		if b.def.has("recipes"):
			making[b.recipe] = true
	for o: Dictionary in s.offers.duplicate():
		var it: Dictionary = o.items[0]
		if making.has(it.base) and it.spec == "" and (not it.has("stat") or s.stat_value(it.base, it.stat) >= it.min):
			s.accept_offer(o.id)


func until(cond: Callable, days: float, what: String) -> bool:
	var end := s.day + days * SLACK
	while not cond.call():
		step(1.0)
		if s.day > end:
			fail("timeout waiting for " + what)
			rigs_now()
			return false
	return true


func claim() -> void:
	var i := s.directive
	var d: Dictionary = Defs.DIRECTIVES[i]
	if not until(func() -> bool: return s.directive_ready, 60, d.title):
		for k in d.goals.size():
			print("     ", d.goals[k].t, " ", s.goal_progress(k), "/", d.goals[k].n)
		for b: Building in s.buildings.values():
			print("     ", b.def_id, " ", b.status, " ", b.stock, " in ", b.inbound, " pw %.2f sp %.2f staff %d/%d" % [b.power, b.speed, b.staffed, b.slots()])
	if OS.has_environment("BOT_ROUTES"):
		routes()
	print("d%6.1f  %-22s money %-8s trust %.0f morale %.0f workers %d power %.0f/%.0f rp %.0f" % [s.day, d.title, Defs.money(s.money), s.trust, s.morale, s.workforce, s.power_demand, s.power_supply, s.rp])
	s.claim_directive()


func run() -> void:
	var pp := s._place("power_plant", Vector2(-176, -62), -0.2)
	# 1 -------------------------------------------------------------
	street("main")
	var y1 := site("y1")
	var ms := site("ms")
	var sa := site("sa")
	for b: Building in [y1, ms, sa]:
		wire(pp, b)
	link(y1, ms)
	link(ms, sa)
	claim()
	# 2 -------------------------------------------------------------
	var td := site("td")
	wire(pp, td)
	link(sa, td, 2)
	claim()
	# 3 -------------------------------------------------------------
	street("south")
	var y2 := site("y2")
	y2.import_kind = "chemicals"
	var cp := site("cp")
	var wh := site("wh")
	var mu := site("mu")
	put("housing", -232, -30, 0.3)
	for b: Building in [y2, cp, wh, mu]:
		wire(pp, b)
	link(y2, cp)
	link(cp, wh)
	link(y1, wh)
	link(ms, wh)
	link(wh, mu, 2)
	link(mu, td, 2)
	until(func() -> bool: return s.goal_done[2] >= 30, 40, "ammo")
	s.set_recipe(mu, "grenade")
	claim()
	# 4 -------------------------------------------------------------
	var db := put("design_bureau", -222, -80, 0.4)
	wire(pp, db)
	zone([Vector2(92, -150), Vector2(160, -156), Vector2(172, -74), Vector2(150, -44), Vector2(98, -50)])
	var fl := put("firing_line", 135, -62, 0.1)
	var tr := put("target_row", 124, -136, 0.1)
	s.start_test("rifle")
	until(func() -> bool: return s.test.is_empty(), 5, "test")
	until(func() -> bool: return s.check_stat("rifle", "Accuracy") == "", 20, "rp")
	s.upgrade_stat("rifle", "Accuracy")
	until(func() -> bool:
		if s.test.is_empty() and s.certified_levels() == 0: s.start_test("rifle")
		return s.certified_levels() > 0, 10, "cert")
	claim()
	# 5 -------------------------------------------------------------
	contracts()
	put("housing", -232, -8, 0.1)
	wire(pp, put("canteen", -226, -52, -0.2))
	street("north")
	var pp2 := put("power_plant", -205, -130, 0.1)
	wire(pp, pp2)
	var y3 := site("y3")
	var fo := site("fo")
	var ap := site("ap")
	var rs := put("rail_station", -70, -190)
	for b: Building in [y3, fo, ap, rs]:
		wire(pp2, b)
	link(y3, fo)
	link(fo, wh, 2)
	link(wh, ap, 2)
	link(ap, rs)
	machine(wh, mu, "diesel", 2)
	s.set_recipe(mu, "shell")
	claim()
	contracts()
	# 6 -------------------------------------------------------------
	put("housing", -234, 128, -0.2)
	put("housing", -206, 124, 0.2)
	var pp3 := put("power_plant", -80, -64, -0.1)
	wire(pp, pp3)
	var y4 := site("y4")
	y4.import_kind = "electronics"
	var ms2 := site("ms2")
	var y5 := site("y5")
	var ew := site("ew")
	var va := site("va")
	for b: Building in [y4, ms2, y5, ew, va]:
		wire(pp3, b)
	link(y5, ms2)
	link(ms2, wh, 2)
	link(y4, wh)
	link(wh, ew, 2)
	link(ew, va)
	link(wh, va, 3)
	until(func() -> bool: return s.check_upgrade(rs) == "", 30, "station 2")
	s.upgrade(rs)
	until(func() -> bool: return s.check_permit() == "", 30, "permit")
	s.upgrade_permit()
	zone([Vector2(48, -146), Vector2(92, -152), Vector2(160, -156), Vector2(178, -74), Vector2(156, -52), Vector2(98, -52), Vector2(54, -96)])
	put("obstacle_course", 140, -90, -0.05)
	s.start_test("apc")
	claim()
	contracts()
	# 7 -------------------------------------------------------------
	s.set_recipe(va, "tank")
	var y6 := site("y6")
	var fo2 := site("fo2")
	wire(pp3, y6)
	wire(pp3, fo2)
	link(y6, fo2)
	link(fo2, va)
	link(fo2, wh)
	until(func() -> bool: return s.check_upgrade(rs) == "", 60, "station 3")
	s.upgrade(rs)
	put("hulk_target", 60, -120, 0.5)
	until(func() -> bool: return s.test.is_empty() and s.plan_test("tank").error == "", 20, "tank test")
	if not s.start_test("tank"):
		fail("tank test " + s.plan_test("tank").error)
	until(func() -> bool: return s.goal_done[1] >= 5, 80, "tanks")
	s.set_recipe(va, "spg")
	claim()
	contracts()
	# 8 -------------------------------------------------------------
	put("housing", -234, 154, 0.2)
	put("housing", -206, 150, 0.1)
	var pp4 := put("power_plant", -20, -64, 0.2)
	wire(pp3, pp4)
	until(func() -> bool: return s.check_permit() == "", 60, "permit 3")
	s.upgrade_permit()
	until(func() -> bool: return s.check_permit() == "", 60, "permit 4")
	s.upgrade_permit()
	claim()
	# 9 -------------------------------------------------------------
	claim()
	# money for bigger machines: every kind of vehicle at work
	machine(y2, cp, "tugger", 1)
	machine(y3, fo, "telehandler", 1)
	machine(y6, fo2, "heavy", 1)
	machine(y1, ms, "tugger", 1)
	step(48)
	contracts()
	routes()
	for k: String in spent:
		print("  ", k, " ", spent[k])
		print("        blocked by ", blocks.get(k, {}))
	for b: Building in s.buildings.values():   # every bay has its way into the house
		var p := BayWays.live(s, b)
		if not p.ways.is_empty():
			print("  %s: %d ways, without an end: %s" % [b.def_id, p.ways.size(), p.lost])
	print("made ", s.made, "\ndelivered ", s.delivered, "\nledger ", s.ledger_prev)


func routes() -> void:
	for r: Dictionary in s.transport.routes.values():
		print("  %-16s > %-16s %-9s x%d  bays %d+%d  %5.1f a day, %d in all %s" % [s.buildings[r.a].def_id, s.buildings[r.b].def_id, r.type, s.transport.rigs_of(r.id).size(), r.bays[0].size(), r.bays[1].size(), r.flow, r.sent, r.error])


func contracts() -> void:
	step(120)


func save_load_check() -> void:
	var d := s.to_dict()
	var f := FileAccess.open("user://bot_test.sav", FileAccess.WRITE)
	f.store_var(d)
	f.close()
	f = FileAccess.open("user://bot_test.sav", FileAccess.READ)
	var d2: Dictionary = f.get_var()
	f.close()
	DirAccess.remove_absolute("user://bot_test.sav")
	var t := Sim.new()
	t.from_dict(d2)
	if t.buildings.size() != s.buildings.size() or t.transport.routes.size() != s.transport.routes.size() or t.transport.traffic.rigs.size() != s.transport.traffic.rigs.size() or absf(t.money - s.money) > 0.01:
		fail("save/load mismatch")
	for i in 300:
		t._tick(0.1)
	if "--export-demo" in OS.get_cmdline_user_args():
		f = FileAccess.open("res://assets/demo_factory.dat", FileAccess.WRITE)
		f.store_var(d)
		f.close()
	print("save/load ok, buildings %d, connections %d, vehicles %d, sections %d, taken home %d" % [t.buildings.size(), t.transport.routes.size(), t.transport.traffic.rigs.size(), t.sections.list.size(), s.transport.traffic.jams])


## What every vehicle that is not on the move waits for.
func rigs_now() -> void:
	for v: Rig in s.transport.traffic.rigs.values():
		if v.route == 0:
			continue
		var r: Dictionary = s.transport.routes[v.route]
		var o: Rig = s.transport.traffic.rigs.get(v.blocked[0]) if not v.blocked.is_empty() else null
		print("     rig %d %s>%s %s side %d bay %d goal %d t %.0f stuck %.0f asked %d lets %d s %.0f/%.0f load %s at %s blocked by %s" % [v.id, s.buildings[r.a].def_id, s.buildings[r.b].def_id, v.state, v.side, v.bay, v.goal, v.t, v.stuck, v.asked, v.lets, v.s, v.leg.length if v.leg else 0.0, v.load, v.pose().snapped(Vector3.ONE), "nobody" if o == null else "%d %s side %d" % [o.id, o.state, o.side]])
