extends "res://tests/scenarios/logistics.gd"
## Nothing appears or vanishes in the open: vehicles grow on the line, drive out through the gate, park at the station
## and are lifted on the train. Suppliers bring the raw material on lorries.

const FAST := 12.0           ## metres a second nothing on the grounds is faster than


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	s.next_event = 999.0
	var b := plant(s)
	for x: Building in s.buildings.values():
		x.net = 0
	s.make_sandbox()
	if not OS.has_environment("LOOK"):
		_rules(b)
	await _watch(b)
	if not OS.has_environment("SHORT"):
		await _look(b)


func _rules(b: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	b.rs.level = 3
	var gate := s.transport.gate(b.va.id)
	expect(not gate.is_empty() and Assembly.is_door("vehicle_assembly", gate.side, gate.x), "the hall has its gate at the end of the line: %s" % gate.get("x", "none"))
	var into := s.transport.gate(b.rs.id)
	expect(not into.is_empty() and Assembly.is_door("rail_station", into.side, into.x), "the station has a gate for tanks: %s" % into.get("x", "none"))
	for k: String in ["y1", "y2", "y3", "y4"]:
		print("  supplier of ", k, ": ", "lorries" if s.transport.has_stall(b[k]) else "none", " ", s.transport.stalls.get(b[k].id, []).map(func(y: Dictionary) -> String: return "%d %.1f" % [y.side, y.x]))
	s.set_recipe(b.va, "tank")
	b.va.retool = 0.0
	var seen := {}
	var jumps := 0
	var was := {}
	var most := 0
	var keys := {}
	for i in 12000:
		if i % 50 == 0:
			s.fill_stocks()
		if i == 4000:
			s.set_recipe(b.va, "apc")
		s._tick(Sim.TICK)
		# every vehicle is one step further or on the next piece of its way
		most = maxi(most, b.rs.rollout.size())
		for h: Building in [b.va, b.rs]:
			var last := INF
			for c: Dictionary in h.rollout:
				if h == b.va and not (float(c.s) < last):
					jumps += 1
				last = c.s
				keys[c.key] = true
			if h.rollout.size() != h.stock.keys().reduce(func(n: int, k: String) -> int: return n + (h.count(k) if Fleet.self_driving(k) else 0), 0):
				jumps += 1
		for c: String in b.va.line:
			seen[c] = int(seen.get(c, 0)) + 1
		was[s.train.state] = true
	print("  %d ms, made %s, delivered %s, train %s, parked %d, yards %s" % [Time.get_ticks_msec() - t0, s.made, s.delivered, was.keys(), b.rs.rollout.size(),
		["y1", "y2", "y3", "y4"].map(func(k: String) -> String: return "%s %s" % [b[k].stock, b[k].status])])
	expect(int(s.made.get("tank", 0)) > 2 and int(s.made.get("apc", 0)) > 2, "tanks and then carriers come off the line: %s" % s.made)
	expect(seen.has("tank") and seen.has("apc"), "both stand on the line as real cars")
	expect(jumps == 0 and most <= Assembly.PLACES, "the places of vehicles and the stock agree (%d faults), at most %d parked" % [jumps, most])
	expect(int(s.delivered.get("tank", 0)) > 0, "tanks left by train: %s" % s.delivered)


const HALLS := ["ms", "sa", "mu", "fo", "ap", "ew", "cp", "va", "wh", "td", "rs", "y1"]


## Looks into one hall after the other and watches every pallet and every vehicle from picture to picture.
func _look(b: Dictionary) -> void:
	s.set_recipe(b.va, "tank")
	b.va.retool = 0.0
	Game.speed = 1
	for i in 3000:   # the plant is at work
		if i % 50 == 0:
			s.fill_stocks()
		s._tick(Sim.TICK)
	var only := OS.get_environment("VIEWS").split(",", false)
	for k: String in HALLS:
		if only.size() and not only.has(k):
			continue
		var x: Building = b[k]
		s.fill_stocks()
		w.camera.focus(x.center(), 50)
		await t.wait(1.2)
		var f: FloorView = w.yard.floors.get(x.id)
		if f == null:
			expect(false, "%s: nobody works in the hall" % k)
			continue
		var was := {}
		var far := 0
		var trips := 0
		var solid := 0
		var last := {}
		for i in int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 1800:
			if i % 60 == 0:
				s.fill_stocks()
			await t.process_frame
			for j in f.crew.size():
				var c: Dictionary = f.crew[j]
				if was.has(j) and was[j].distance_to(c.at) > 1.2:
					far += 1
				was[j] = c.at
				if c.key != last.get(j, ""):
					trips += 1
				last[j] = c.key
				if not c.steps.is_empty() and f.map.cost_at(c.at.x, c.at.z, c.yaw) > 28.0 and c.steps[0][0] == "go" and not c.run.is_empty() and c.run.now > 1.0 and c.run.now < c.run.t[-1] - 1.0:
					solid += 1
		var lost := f.plan.lost.size()
		print("  %s: %d places (%d off), %d bays with %d ways in, %d carried, want %s have %s, jumps %d, in walls %d" % [x.def_id, f.slots.size(), f.slots.filter(func(q: Dictionary) -> bool: return q.off).size(),
			w.yard.bays_of(x.id).size(), f.ends.size(), trips, f.wanted(), f.shown(), far, solid])
		expect(far == 0 and lost == 0 and solid == 0, "%s: no forklift jumps or drives through a wall, every bay has its way" % x.def_id)


## Every vehicle in the picture, whoever draws it: [[what, place], ...]
func _vehicles(va: Building) -> Array:
	var out := []
	var plant: PlantView = w._views[va.id].plant
	if plant and plant._line:
		for c: Variant in plant._line.cars:
			if c:
				out.append(["line " + c.key, c.node.global_position])
	for k: String in w.heavy._pool:
		for n: Array in w.heavy._pool[k]:
			if n[0].visible:
				out.append(["yard " + k, n[0].global_position])
	for o: Dictionary in w.fleet._own.values():
		if o.node and o.node.visible:
			out.append(["road", o.node.global_position])
	for l: Array in w.fleet._guns.values():
		for n: Node3D in l:
			if n.visible:
				out.append(["gun", n.global_position])
	for c: Dictionary in w.rail._cars.values():
		if c.cargo:
			out.append(["train", c.cargo.global_position])
	return out


## Follows the vehicles from picture to picture: each one was close by a moment ago and is close by a moment later.
func _watch(b: Dictionary) -> void:
	if OS.has_environment("VIEWS"):
		return
	s.set_recipe(b.va, "tank")
	b.va.retool = 0.0
	b.rs.level = 3
	Game.speed = 1
	for x: Building in [b.va, b.ap, b.rs]:
		w.camera.focus(x.center(), 60)
		await t.wait(1.5)
		var was := _vehicles(x if x == b.ap else b.va)
		var faults := {}
		var seen := {}
		var cell: Vector3 = w._views[x.id].node.to_global(Vector3(-33, 0.2, 3) if x == b.va else Vector3(-18.4, 0.2, 0))
		for i in 9000:
			if i % 60 == 0:
				s.fill_stocks()
			await t.process_frame
			var now := _vehicles(x if x == b.ap else b.va)
			for pair: Array in [[now, was, "comes from nowhere"], [was, now, "is gone"]]:
				for v: Array in pair[0]:
					seen[v[0]] = true
					if not w.camera.is_position_in_frustum(v[1]):
						continue
					if Geo.v2(v[1]).distance_to(x.pos) > 48.0 or v[1].distance_to(cell) < 1.0:
						continue
					if not pair[1].any(func(o: Array) -> bool: return o[1].distance_to(v[1]) < 1.0):
						var l: Vector3 = w._views[x.id].node.to_local(v[1])
						var k := "%s %s" % [v[0], pair[2]]
						faults[k] = faults.get(k, []) + [[i, l.round(), s.train.state]]
			was = now
		print("  %s saw %s, made %s, delivered %s" % [x.def_id, seen.keys(), s.made.get("tank", 0), s.delivered])
		for k: String in faults:
			print("    ", k, " ", faults[k].size(), " times ", faults[k].slice(0, 4))
		expect(faults.is_empty() and seen.size() >= 2, "%s: vehicles never appear or vanish in the open" % x.def_id)
