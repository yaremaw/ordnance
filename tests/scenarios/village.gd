extends "res://tests/scenarios/player.gd"
## The small start with a street of workshops, as pictures. ONLY=corner,start takes some of them, BIG=1 builds what comes later too.
const P := preload("res://tests/plans.gd")


func run(t: SceneTree) -> void:
	Settings.v.hints = false
	var demo := OS.get_environment("DEMO") != ""
	if demo: Game.start_demo("res://assets/demo_factory.dat")
	else: Game.start_new("standard", "Ordnance Works")
	await enter(t)
	var lines: Array = s.roads.values().map(func(r: Dictionary) -> PackedVector2Array: return r.pts)
	if not demo:
		s.money = 9e6
		lines = P.streets(s)
		if OS.get_environment("ROADS") == "": P.fill(s, P.EARLY, lines)
	var only := OS.get_environment("ONLY").split(",", false)
	var cam := w.camera
	if not demo:
		await t.wait(1.0)
		await t.shot("intro")
	for c in hud.get_children():
		if c is Dialog: c.close()
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	var corner: Vector2 = lines[4][-1]
	for v: Array in [["start", Vector2(-78, 70), 130.0, 0.45, 0.75], ["hangar", Vector2(-75, 62), 52.0, 2.9, 0.5], ["corner", corner, 46.0, 0.5, 0.9], ["tee", lines[1][-1], 60.0, 0.4, 0.8], ["village", lines[4][0].lerp(corner, 0.5), 190.0, 0.6, 0.7], ["street", lines[4][0].lerp(corner, 0.4), 70.0, 1.4, 0.35], ["halls", Vector2(80, -10), 130.0, 2.6, 0.55], ["halls2", Vector2(60, -30), 95.0, -0.6, 0.5], ["homes", Vector2(105, 180), 85.0, 0.3, 0.5], ["all", Vector2(30, 70), 330.0, 0.3, 0.85], ["street2", lines[5][0].lerp(lines[5][-1], 0.5), 80.0, -0.4, 0.4]]:
		if not only.is_empty() and not v[0] in only: continue
		hud.visible = v[0] in ["start", "village"]
		cam.focus(Vector3(v[1].x, 0, v[1].y), v[2]); cam.yaw = v[3]; cam.pitch = v[4];
		await t.wait(6.0 if v[0] == "start" else 3.0)
		var n := Engine.get_frames_drawn()
		var t0 := Time.get_ticks_usec()
		await t.wait(2.0)
		print("%s %.1f fps" % [v[0], (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - t0)])
		await t.shot(v[0])
	if not demo:
		hud.visible = true
		cam.focus(Vector3(-60, 0, 70), 110.0); cam.yaw = 0.45; cam.pitch = 0.8
		await t.wait(1.5)
		hud._open_shelf()
		await t.wait(0.5)
		await t.shot("shelf")
		hud._close_shelf()
		var tools: Tools = w.find_children("*", "Tools", true, false)[0]
		await _rate(t, "shelf closed")
		tools.set_mode("build", "lathe_shop")
		for m: Array in [["free", Vector2(560, 620)], ["snap", Vector2(900, 380)]]:
			tools.mouse = m[1]
			await _rate(t, m[0])
			var u := Time.get_ticks_usec()
			for i in 10: s.beside_road("lathe_shop", tools._plan.pos)
			var u2 := Time.get_ticks_usec()
			for i in 10: s.check_place("lathe_shop", tools._plan.pos, tools._plan.yaw)
			print("beside %.2f ms, check %.2f ms" % [(u2 - u) / 10000.0, (Time.get_ticks_usec() - u2) / 10000.0])
			await t.shot(m[0])
		tools.set_mode("", "")
		await _rate(t, "tool off")
		hud.go_to(s.first_of("gun_hangar"))
		await _rate(t, "inspect")
		await t.shot("inspect")
		w.select(0)
		await _rate(t, "nothing")
	print(s.transport.routes.values().map(func(r): return [s.buildings[r.a].def_id, s.buildings[r.b].def_id, r.error]))
	for b in s.buildings.values(): print(b.def_id, " ", b.status)


func _rate(t: SceneTree, what: String) -> void:
	await t.wait(0.5)
	var n := Engine.get_frames_drawn()
	var t0 := Time.get_ticks_usec()
	await t.wait(2.0)
	print("%s %.1f fps, script %.1f ms" % [what, (Engine.get_frames_drawn() - n) * 1e6 / (Time.get_ticks_usec() - t0), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
