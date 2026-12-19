extends "res://tests/scenarios/player.gd"
## The illustrated look (2026-12-18): one factory, a tank, a lorry, the forest and the gravel road at the gate, seen close,
## from the usual strategic distance and from far. OLD=1 takes the same pictures without the look, for comparison.
## ONLY=<view names>.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Ordnance Works")
	await enter(tree)
	s.money = 9e6
	for c in hud.get_children():
		if c is Dialog: c.close()
	hud.visible = false
	Pace.set_process(false)
	w.cutaway = 2
	var hq: Vector2 = s.buildings.values().filter(func(b: Building) -> bool: return b.role == "hq")[0].pos
	var at := hq
	var why := ""
	for i in 120:   # the nearest free place, going round the office
		var q := hq + Vector2.from_angle(i * 0.9) * (45.0 + i * 1.5)
		why = s.check_place("small_foundry", q, 0.3)
		if why in ["", "Not enough money"]:
			at = q
			s._place("small_foundry", at, 0.3)
			break
	print("factory at %s (%s)" % [at, why])
	s._changed()
	# a tank and a lorry on the forest road just before the gate
	for v: Array in [["tank", Vector2(-24, 1.2), 1.62], ["truck", Vector2(-11, 1.2), 1.62]]:
		var p: Vector2 = Geo.GATE + v[1]
		var n := Models.make(v[0])
		n.position = Vector3(p.x, w.roads.lift(p), p.y)
		n.rotation.y = v[2]
		w.add_child(n)
		print("%s at %s" % [v[0], n.global_position])
	if OS.get_environment("OLD") != "":   # the look before 2026-12-18
		Screen3D.tune.merge({"paint": 0.0, "ink": 0.0, "olive": 0.0, "colour": 0.14, "contrast": 0.13, "daylight": 1.0, "shoulder": 0.0})
	for k: String in ["paint", "ink", "olive", "colour", "contrast", "daylight", "shoulder"]:   # e.g. PAINT=0.5 to try a value
		if OS.get_environment(k.to_upper()) != "":
			Screen3D.tune[k] = float(OS.get_environment(k.to_upper()))
	await t.wait(4.0)
	var env := w.camera.get_world_3d().environment
	print("quality %d plain %s exposure %.3f tonemap %d glow %s" % [Settings.v.quality, env.get_meta("plain", false), env.tonemap_exposure, env.tonemap_mode, env.glow_enabled])
	var g := Vector3(Geo.GATE.x - 30, 1.5, Geo.GATE.y)
	var f := Vector3(at.x, 4.0, at.y)
	var lorry := Geo.GATE + Vector2(-11, 1.2)
	for v: Array in [["vehicles", g, 34.0, 2.2, 0.45], ["lorry", Vector3(lorry.x, 1.5, lorry.y), 34.0, 0.6, 0.5], ["factory", f, 60.0, 0.9, 0.5], ["strategic", (g + f) * 0.5, 120.0, 1.3, 0.82],
			["wide", (g + f) * 0.5, 300.0, 1.0, 0.7], ["inside", f, 34.0, 0.9, 0.9]]:
		if OS.has_environment("ONLY") and not v[0] in OS.get_environment("ONLY").split(","):
			continue
		w.cutaway = 0 if v[0] == "inside" else 2
		w.camera.focus(v[1], v[2]); w.camera.yaw = v[3]; w.camera.pitch = v[4]
		await t.wait(3.0)
		var n0 := Engine.get_frames_drawn()
		var t0 := Time.get_ticks_usec()
		await t.wait(1.5)
		print("%s %.1f fps" % [v[0], (Engine.get_frames_drawn() - n0) * 1e6 / (Time.get_ticks_usec() - t0)])
		await t.shot(v[0])
