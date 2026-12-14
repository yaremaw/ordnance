extends "res://tests/scenarios/late.gd"
## Where does the frame time go?


func measure(name_: String) -> void:
	await t.wait(0.5)
	var n := 0
	var cpu := 0.0
	var rc := 0.0
	var rg := 0.0
	var t0 := Time.get_ticks_usec()
	for vp: SubViewport in w.find_children("*", "SubViewport", true, false):
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	while Time.get_ticks_usec() - t0 < 1500000:
		await t.process_frame
		cpu += Performance.get_monitor(Performance.TIME_PROCESS) * 1000
		for vp: SubViewport in w.find_children("*", "SubViewport", true, false):
			rc += RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid())
			rg += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
		n += 1
	print("%-14s %5.1f ms  process %5.1f  render cpu %5.1f gpu %5.1f  draws %d prims %dk" % [name_, 1500.0 / n, cpu / n, rc / n, rg / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	cam(Vector2(-30, -20), 34, 0.4, 0.6)
	await measure("all")
	hud.visible = false
	await measure("no hud")
	Game.set_speed(0)
	await measure("paused")
	w.set_process(false)
	await measure("no world")
	w.land.set_process(false)
	await measure("no land")
	w.fleet.visible = false
	w.yard.visible = false
	await measure("fleet hidden")
	w.land.visible = false
	await measure("land hidden")
