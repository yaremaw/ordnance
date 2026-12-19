extends "res://tests/scenarios/logistics.gd"
## The ready-made factory and saved games: every way has its end, and no picture takes long wherever the camera looks.
## SAVE=<file> looks at that one.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo(OS.get_environment("SAVE") if OS.has_environment("SAVE") else "res://assets/demo_factory.dat")
	var t1 := Time.get_ticks_msec()
	var worst0 := 0
	while Game.sim.transport.old_bays:   # an older save
		var t0 := Time.get_ticks_msec()
		await tree.process_frame
		worst0 = maxi(worst0, Time.get_ticks_msec() - t0)
	print("  rebuilt in %d ms, longest picture %d ms" % [Time.get_ticks_msec() - t1, worst0])
	await enter(tree)
	print("in the game")
	var lost := 0
	for x: Building in s.buildings.values():
		lost += BayWays.live(s, x).lost.size()
	expect(lost == 0, "every way has its end, %d have none" % lost)
	Game.speed = 1
	for x: Building in s.buildings.values():
		if not HallFloor.useful(x.def_id):
			continue
		if OS.has_environment("ONLY") and x.def_id != OS.get_environment("ONLY"):
			continue
		printerr("look at %s %d" % [x.def_id, x.id])
		w.camera.focus(x.center(), 60)
		var worst := 0
		for i in 400:
			var t0 := Time.get_ticks_msec()
			await t.process_frame
			worst = maxi(worst, Time.get_ticks_msec() - t0)
			if i % 50 == 0:
				printerr("  picture %d at %d ms" % [i, Time.get_ticks_msec()])
		expect(worst < 400, "%s: slowest picture %d ms" % [x.def_id, worst])
