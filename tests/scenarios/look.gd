extends "res://tests/scenarios/player.gd"
## Light and surfaces: the same views of the demo factory every time, to compare before and after. ONLY=<view names>.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	w.cutaway = 2   # roofs and walls stay on
	await t.wait(4.0)
	var views := []
	var found := {}
	for id: String in ["hq", "housing", "foundry", "canteen", "warehouse", "power_plant"]:
		var b: Building = s.first_role(id) if s.first_role(id) else null
		for x: Building in s.buildings.values():
			if x.def_id == id:
				b = x
		if b:
			found[id] = b
			var front := b.to_world(Vector2(0, b.half.y + 2.0))
			views.append([id, Vector3(front.x, 2.0, front.y), 60.0 if b.half.x < 15 else 85.0, b.yaw + PI, 0.3 if b.half.x < 15 else 0.5])
	for x: Building in s.buildings.values():
		if x.def_id == "warehouse":
			var g := x.to_world(Vector2(-12.0, x.half.y + 1.0))
			views.append(["glass", Vector3(g.x, 4.0, g.y), 30.0, x.yaw + 0.35, 0.16])
			break
	for want: Array in [["win_house", "housing", 13.0], ["win_works", "foundry", 24.0], ["win_canteen", "canteen", 14.0]]:
		if found.has(want[1]):
			var x: Building = found[want[1]]
			var g := x.to_world(Vector2(-x.half.x * 0.3, x.half.y + 1.0))
			views.append([want[0], Vector3(g.x, 2.5, g.y), want[2], x.yaw + 0.4, 0.1])
	var hq: Building = s.first_role("hq")
	views.append(["wide", hq.center(), 260.0, 0.7, 0.62])
	for v: Array in views:
		if OS.has_environment("ONLY") and not v[0] in OS.get_environment("ONLY").split(","):
			continue
		w.camera.focus(v[1], v[2]); w.camera.yaw = v[3]; w.camera.pitch = v[4]
		await t.wait(3.0)
		var f := Engine.get_frames_drawn()
		var t0 := Time.get_ticks_usec()
		await t.wait(1.5)
		print("%s %.1f fps" % [v[0], (Engine.get_frames_drawn() - f) * 1e6 / (Time.get_ticks_usec() - t0)])
		await t.shot(v[0])
