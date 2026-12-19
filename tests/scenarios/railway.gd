extends "res://tests/scenarios/player.gd"
## The works railway as pictures: a track with a turnout and a siding, two stops and a train under way.
const P := preload("res://tests/plans.gd")


func run(t: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Ordnance Works")
	await enter(t)
	s.money = 9e6
	s.stage = 2
	var lines: Array = P.streets(s)
	P.fill(s, P.EARLY, lines)
	for c in hud.get_children():
		if c is Dialog: c.close()
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	var hq: Building = s.first_role("hq")
	var o := Vector2.INF
	var d := Vector2.ZERO
	for r in range(60, 420, 20):   # a free place for 240 m of track
		for k in 16:
			var a := TAU * k / 16.0
			var q := hq.pos + Vector2.from_angle(a) * r
			for dir: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
				if o == Vector2.INF and s.rail.plan(PackedVector2Array([q, q + dir * 240.0])).error == "":
					var side := q + dir * 70.0 + Vector2(-dir.y, dir.x) * 14.0
					if s.rail.plan(PackedVector2Array([side, side + dir * 100.0])).error == "":
						o = q
						d = dir
	print("track at ", o, " ", d)
	s.rail.build(PackedVector2Array([o, o + d * 240.0]))
	var n := Vector2(-d.y, d.x)
	var a0 := o + d * 30.0
	var e := o + d * 130.0 + n * 14.0
	var sid := PackedVector2Array()
	for i in 41:
		var u := i / 40.0
		var v := 1.0 - u
		sid.append(a0 * v * v * v + (a0 + d * 42.0) * 3.0 * v * v * u + (e - d * 42.0) * 3.0 * v * u * u + e * u * u * u)
	sid.append(e + d * 70.0)
	print("siding ", s.rail.plan(sid).error, " ", s.rail.build(sid))
	var b1: Building = null
	var b2: Building = null
	for x in [200.0, 180.0, 220.0, 160.0]:
		for side in [-1.0, 1.0]:
			if b1 == null:
				var st := s.rail.place_stop("rail_platform", o + d * x - n * 20.0 * side)
				if not st.is_empty() and s.check_place("rail_platform", st[0], st[1]) == "":
					b1 = s.build("rail_platform", st[0], st[1])
	for x in [180.0, 160.0, 140.0]:
		if b2 == null:
			var st := s.rail.place_stop("rail_gantry", e + d * (x - 130.0) + n * 20.0)
			if not st.is_empty():
				print("gantry ", s.check_place("rail_gantry", st[0], st[1]))
				if s.check_place("rail_gantry", st[0], st[1]) == "":
					b2 = s.build("rail_gantry", st[0], st[1])
	print("stops ", b1 != null, " ", b2 != null)
	if b1 and b2:
		print("line ", s.rail.plan_line(b1, b2).error)
		s.rail.add_line(b1, b2)
	var cam := w.camera
	for v: Array in [["rail_far", o + d * 120.0, 150.0, 0.5, 0.75], ["rail_switch", a0 + d * 22.0, 45.0, 0.9, 0.75], ["rail_stop", b1.pos if b1 else o, 30.0, 2.4, 0.5], ["rail_deck", b1.to_world(Vector2(9.0, 1.0)) if b1 else o, 13.0, 2.0, 0.62], ["rail_yard", b2.to_world(Vector2(6.0, 0.0)) if b2 else o, 15.0, 0.6, 0.55], ["rail_train", Vector2.ZERO, 42.0, 1.2, 0.5]]:
		if v[0] == "rail_train":
			await t.wait(14.0)
			var l: Dictionary = s.rail.lines.values()[0] if not s.rail.lines.is_empty() else {}
			v[1] = Way.at(l.path, float(l.s) - 30.0) if not l.is_empty() else o
		cam.focus(Vector3(v[1].x, 0, v[1].y), v[2]); cam.yaw = v[3]; cam.pitch = v[4]
		hud.visible = false
		await t.wait(3.0)
		var f := Engine.get_frames_drawn()
		var t0 := Time.get_ticks_usec()
		await t.wait(2.0)
		print("%s %.1f fps" % [v[0], (Engine.get_frames_drawn() - f) * 1e6 / (Time.get_ticks_usec() - t0)])
		await t.shot(v[0])
	for l: Dictionary in s.rail.lines.values():
		print("train ", l.state, " ", l.at, " ", l.error)
