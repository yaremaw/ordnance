extends SceneTree
## A new game without a picture: from the one house in the woods to the first rifles that a lorry takes away.
## godot --headless --path . -s tests/first_steps.gd


func _init() -> void:
	var s := Sim.new()
	s.new_game("standard", "First", 7)
	s.next_event = 999.0
	print("begins with ", s.buildings.values().map(func(b: Building) -> String: return b.def_id), " at ", s.first_of("hq").pos, ", money ", s.money)
	var made := {}
	for x: Array in [["power_plant", Vector2(-95, -60)], ["raw_yard", Vector2(-100, 62)], ["machine_shop", Vector2(-30, 62)], ["small_arms", Vector2(-30, 0)], ["truck_depot", Vector2(-170, 62)]]:
		for d: Vector2 in [Vector2.ZERO, Vector2(8, 0), Vector2(0, 8), Vector2(-8, 0), Vector2(0, -8), Vector2(16, 8)]:
			if s.check_place(x[0], x[1] + d, 0.0) == "":
				s.spend(Defs.BUILDINGS[x[0]].cost, "Construction")
				made[x[0]] = s._place(x[0], x[1] + d, 0.0)
				break
		if not made.has(x[0]):
			print("no place for ", x[0], ": ", s.check_place(x[0], x[1], 0.0))
	s.first_of("power_plant").net = 1
	for id: String in ["raw_yard", "machine_shop", "small_arms", "truck_depot"]:
		var from: Building = made.power_plant
		var to: Building = made[id]
		var last := from.id
		var n := ceili(from.pos.distance_to(to.pos) / 24.0)
		for i in range(1, n):
			var q := from.pos.lerp(to.pos, float(i) / n)
			for d: Vector2 in [Vector2.ZERO, Vector2(6, 0), Vector2(0, 6), Vector2(-6, -6), Vector2(12, 0)]:
				if s.check_pylon(q + d) == "":
					var p: int = s._new_id()
					s.pylons[p] = {"id": p, "pos": q + d}
					s.cables[s._new_id()] = {"a": last, "b": p}
					last = p
					break
		s.cables[s._new_id()] = {"a": last, "b": to.id}
	s._changed()
	s._refresh_topology()
	for l: Array in [["raw_yard", "machine_shop"], ["machine_shop", "small_arms"], ["small_arms", "truck_depot"]]:
		var plan := s.transport.plan(made[l[0]], made[l[1]])
		print(l, " ", plan.error if plan.error != "" else "connected", " ", s.transport.join(made[l[0]], made[l[1]], "").is_empty())
	if made.truck_depot.highway_path.is_empty():
		var a: Vector2 = made.truck_depot.to_world(Vector2(0, made.truck_depot.half.y + 8.0))
		print("depot has no way out, gate at ", a)
	var t := 0.0
	while t < 2400.0 and s.delivered.is_empty():
		s.advance(0.1)
		t += 0.1
	print("after %.0f s: made %s, taken away %s, money %d, lorries %s" % [t, s.made, s.delivered, s.money, made.truck_depot.trucks.map(func(x: Dictionary) -> String: return x.state)])
	for b: Building in s.buildings.values():
		print("  ", b.def_id, " ", b.status, " power ", b.power, " ", b.stock, " way out ", not b.highway_path.is_empty())
	quit()
