extends "res://tests/scenarios/player.gd"
## Milliseconds of script work per picture and per tick in a factory from a file, without a window. CPU=<file>
func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	var f := OS.get_environment("CPU")
	Game.start_demo(f if f else "res://assets/demo_factory.dat")
	await enter(tree)
	await t.wait(4.0)
	print("buildings %d connections %d vehicles %d day %.0f" % [s.buildings.size(), s.transport.routes.size(), s.transport.traffic.rigs.size(), s.day])
	w.set_process(false)
	Game.set_speed(0)
	for d: float in [60.0, 120.0, 180.0, 300.0]:
		w.camera.dist = d
		w.camera.target = Vector3(-60, 0, 20)
		await t.wait(0.4)
		for i in 12:   # the halls that come into the picture open one by one
			w._update_floors(0.04)
		var sum := [0, 0, 0, 0, 0, 0]
		var worst := 0
		for i in 120:
			var a := Time.get_ticks_usec()
			s._tick(0.1)
			var b := Time.get_ticks_usec()
			w.fleet.begin()
			w.fleet.update()
			var c := Time.get_ticks_usec()
			w.yard.update(0.04)
			var e := Time.get_ticks_usec()
			w._update_floors(0.04)
			var e2 := Time.get_ticks_usec()
			worst = maxi(worst, e2 - e)
			w.heavy.update(0.04)
			var e3 := Time.get_ticks_usec()
			w.fleet.finish()
			var g := Time.get_ticks_usec()
			for x: Array in [[0, b - a], [1, c - b], [2, e - c], [3, g - e3], [4, e2 - e], [5, e3 - e2]]: sum[x[0]] += x[1]
		var a := Time.get_ticks_usec()
		for i in 60: w._update_views(0.04, 0.04)
		var b := Time.get_ticks_usec()
		for i in 60: w._update_people(0.04)
		var c := Time.get_ticks_usec()
		print("dist %3.0f: tick %.2f  vehicles %.2f  bays %.2f  finish %.2f  buildings %.2f  people %.2f  halls %.2f (%d open, worst %.1f)  heavy %.2f ms" % [d, sum[0] / 120000.0, sum[1] / 120000.0, sum[2] / 120000.0, sum[3] / 120000.0, (b - a) / 60000.0, (c - b) / 60000.0, sum[4] / 120000.0, w.yard.floors.size(), worst / 1000.0, sum[5] / 120000.0])
