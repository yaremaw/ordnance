extends "res://tests/scenarios/player.gd"
## The land of a new game from several places, with the frame rate there. ONLY=start,lake takes some of them, DEMO=1 the
## ready-made factory. Does not touch the mouse.
const PLACES := [["start", Vector2(-184, 10), 120.0, 0.45, 0.62], ["home", Vector2(-180, 8), 62.0, 0.7, 0.36], ["gate", Vector2(-226, 37), 42.0, 1.35, 0.28],
	["lake", Vector2(300, 250), 130.0, -1.5, 0.22], ["shore", Vector2(285, 250), 46.0, 1.5, 0.28], ["reeds", Vector2(300, 300), 190.0, -1.2, 0.4], ["hills", Vector2(-250, 250), 150.0, 0.8, 0.25], ["above", Vector2(500, 260), 600.0, 0.0, 0.75], ["road", Vector2(-480, 30), 380.0, 1.57, 0.42], ["edge", Vector2(-540, 300), 130.0, 1.4, 0.22], ["high", Vector2(60, 120), 420.0, 0.4, 0.6], ["woods", Vector2(-20, 60), 90.0, 0.3, 0.5],
	["rail", Vector2(40, -165), 110.0, 0.5, 0.42], ["track", Vector2(-40, -195), 45.0, 1.2, 0.3], ["railend", Vector2(400, -190), 260.0, -1.4, 0.3], ["boiler", Vector2(70, 120), 85.0, 0.5, 0.6], ["cast", Vector2(-20, -90), 100.0, 0.4, 0.6], ["pipes", Vector2(60, 100), 130.0, 0.2, 0.5]]


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	var t0 := Time.get_ticks_msec()
	if OS.has_environment("DEMO"):
		Game.start_demo("res://assets/demo_factory.dat")
	else:
		Game.start_new("standard", "Ordnance Works")
	await enter(tree)
	print("FOREST loaded in %.1f s, trees %d, plants %d, roads %s" % [(Time.get_ticks_msec() - t0) / 1000.0, w.land.flora.total, w.land.flora.plants.size(), s.roads.values().map(func(r: Dictionary) -> String: return "%s>%s" % [r.pts[0].round(), r.pts[-1].round()])])
	for c in hud.get_children():
		if c is Dialog: c.close()
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	var only := OS.get_environment("ONLY").split(",", false)
	for v: Array in PLACES:
		if not only.is_empty() and not v[0] in only: continue
		hud.visible = v[0] == "start"
		if v[0] == "woods":   # trees step aside for what is being built
			var tools: Tools = w.find_children("*", "Tools", true, false)[0]
			tools.set_mode("build", "machine_shop")
			tools.mouse = Vector2(800, 450)
		w.camera.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		w.camera.yaw = v[3]
		w.camera.pitch = v[4]
		await t.wait(3.5)
		var n := Engine.get_frames_drawn()
		var a := Time.get_ticks_usec()
		await t.wait(2.0)
		print("FOREST %-6s %.1f fps  %s" % [v[0], (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - a), w.land.flora.count(w.camera)])
		await t.shot(v[0])
