extends "res://tests/scenarios/late.gd"
## Every kind of test on the proving ground. ONLY=tank,apc limits it.

func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	for b: Building in s.buildings.values():
		if b.def.cat == "range": print(b.def_id, b.pos, " ", b.yaw)
	s.sandbox = true
	for x: Array in [["blast_pit", Vector2(150, -120)], ["arty_pad", Vector2(160, -66)], ["bunker_target", Vector2(92, -138)]]:
		var b := s.build(x[0], x[1], 0.2)
		print(x[0], " ", b != null, " ", s.check_place(x[0], x[1], 0.2) if b == null else "")
	var only := OS.get_environment("ONLY").split(",", false)
	for p: String in ["rifle", "grenade", "howitzer", "spg", "apc", "tank", "corvette"]:
		if only.size() and not p in only: continue
		var plan := s.plan_test(p)
		print(p, " ", plan)
		if plan.error != "": continue
		s.start_test(p)
		hud.watch_test()
		var d: float = s.test.dur
		for i in 4:
			await t.wait(d * 0.2)
			await t.shot("r_%s_%d" % [p, i])
			if w._show and w._show._rover:
				print("   leg ", w._show._leg, " v ", w._show._rover.speed, " at ", w._show._rover.position, " err ", w._show._rover.aim_error())
		while not s.test.is_empty(): await t.process_frame
		await t.wait(3.0)
