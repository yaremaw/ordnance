extends Node
## Average frame time with features switched off one at a time, on the finished demo factory.
var t: SceneTree

func measure(name_: String) -> void:
	await t.wait(0.7)
	var n := 0
	var t0 := Time.get_ticks_usec()
	var cpu := 0.0
	while Time.get_ticks_usec() - t0 < 2500000:
		await t.process_frame
		cpu += Performance.get_monitor(Performance.TIME_PROCESS)
		n += 1
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
	print("%-28s %6.1f ms  %5.1f fps   script+ui %5.1f ms  draws %d  prims %d" % [name_, ms, 1000.0 / ms, cpu / n * 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])

func run(tree: SceneTree) -> void:
	t = tree
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Game.sim = Sim.new()
	var f := FileAccess.open("res://assets/demo_factory.dat", FileAccess.READ)
	Game.sim.from_dict(f.get_var())
	t.change_scene_to_file("res://scenes/game.tscn")
	await t.wait(5)
	var w: World = t.current_scene.find_children("*", "World", true, false)[0]
	w.camera.target = Vector3(-40, 0, 0)
	w.camera.dist = 300
	var hud: Control = t.current_scene.find_children("*", "Hud", true, false)[0]
	await t.wait(1)
	await measure("all")
	var rt := w.get_viewport()
	for q in 3:
		Settings.v.quality = q
		w.land._apply_quality()
		rt.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
		await measure("quality %d" % q)
	Settings.v.quality = 1
	w.land._apply_quality()
	rt.msaa_3d = Viewport.MSAA_DISABLED
	Game.set_speed(3)
	await measure("4x speed")
	Game.set_speed(1)
	hud.visible = false
	await measure("no hud")
	w.land.sun.shadow_enabled = false
	await measure("no shadows")
	w.land.visible = false
	await measure("no landscape")
	w.land.visible = true
	w.fleet.visible = false
	w.yard.visible = false
	await measure("no vehicles")
	w.fleet.visible = true
	w.yard.visible = true
	for v in w._views.values(): v.node.visible = false
	await measure("no buildings")
	for v in w._views.values(): v.node.visible = true
	Game.set_speed(0)
	await measure("sim paused")
	w.set_process(false); w.land.set_process(false)
	await measure("no view updates")
	w.visible = false
	await measure("empty")
