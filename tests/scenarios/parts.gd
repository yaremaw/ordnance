extends "res://tests/scenarios/look.gd"
## Milliseconds of every part of the frame scripts, in the running game.
func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	Pace.set_process(false); Pace.calm = false
	Engine.max_fps = 0
	await t.wait(3.0)
	w.set_process(false)
	for d: float in [60.0, 100.0, 150.0, 330.0]:
		w.camera.focus(Vector3(-60, 0, -10), d)
		await t.wait(1.5)
		var sum := {}
		var n := 60
		for i in n:
			await t.process_frame
			var k := 0.025
			var parts := [["catch up", w._catch_up], ["views", func() -> void: w._update_views(k, k)], ["train", func() -> void: w.rail.update(k)],
				["begin", w.fleet.begin], ["vehicles", w.fleet.update], ["refresh", w.yard.refresh], ["halls", func() -> void: w._update_floors(k)], ["heavy", func() -> void: w.heavy.update(k)],
				["bays", func() -> void: w.yard.update(k)], ["finish", w.fleet.finish], ["people", func() -> void: w._update_people(k)], ["focus", func() -> void: w.land.set_shadow_reach(d); w.land.set_focus(w.camera.global_position)]]
			for p: Array in parts:
				var a := Time.get_ticks_usec()
				p[1].call()
				sum[p[0]] = sum.get(p[0], 0) + Time.get_ticks_usec() - a
		var s_ := ""
		var all := 0.0
		for q: String in sum:
			all += sum[q] / 1000.0 / n
			s_ += "  %s %.2f" % [q, sum[q] / 1000.0 / n]
		print("COST dist %3.0f  %.1f ms: %s" % [d, all, s_])
	for x: Node in [Game, hud, w.land, w.camera, w.roads, w]:
		pass
	var a := Time.get_ticks_usec()
	for i in 20: s._tick(0.1)
	print("COST tick %.2f ms" % ((Time.get_ticks_usec() - a) / 20000.0))
	for x: Node in [hud, w.land, w.camera]:
		a = Time.get_ticks_usec()
		for i in 20: x._process(0.02)
		print("COST %s %.2f ms" % [x.name, (Time.get_ticks_usec() - a) / 20000.0])
