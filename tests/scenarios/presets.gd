extends "res://tests/scenarios/flora.gd"
## Low, Medium and High one after the other without a restart: frame rate and pictures from the lowest, a normal and the
## highest place of the camera. Then something is built on the ground and removed: the slowest picture, and what lay there.
const STOPS := [["in", Vector2(-40, -205), 16.0, 0.3, 0.35], ["normal", Vector2(-60, -10), 150.0, 0.5, 0.7], ["out", Vector2(-60, -20), 420.0, 0.5, 0.9]]


func pace(seconds: float) -> Array:
	var l: Array[float] = []
	var a := Time.get_ticks_usec()
	var last := a
	while last - a < seconds * 1e6:
		await t.process_frame
		var now := Time.get_ticks_usec()
		l.append((now - last) / 1000.0)
		last = now
	l.sort()
	return [l.size() / seconds, l[l.size() / 2], l[-1]]


func lying(b: Rect2) -> int:
	var n := 0
	for sq: ClutterField.Square in w.land.clutter._squares.values():
		for x: ClutterField.Thing in sq.things + sq.yard:
			if b.has_point(x.p) and (not x.ours or ClutterField._is_free(w.land._wear, x, false)):
				n += 1
	return n


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.show_fps = false
	Settings.v.day_night = false   # or every quality gets another light
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	var debug := GrassDebug.new(w)   # the game adds it only outside of tests
	tree.current_scene.add_child(debug)
	for q in [1, 0, 2, 1]:
		var first: bool = q == 1 and not debug.visible
		Settings.put("quality", q)
		await t.wait(2.0)
		for v: Array in STOPS:
			var c: OrbitCamera = w.camera
			c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
			c.yaw = v[3]
			c.pitch = v[4]
			await t.wait(4.0)
			var r: Array = await pace(4.0)
			var sc: Screen3D = w.find_children("*", "Screen3D", true, false)[0]
			print("PRESET %d %-7s %4.1f fps, median %.1f ms, worst %.0f, %d draws, %d k, %d MB  %s" % [q, v[0], r[0], r[1], r[2], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, sc._fast.size if sc.is_fast() else sc._vp.size])
			if first:
				debug.visible = true
				await t.wait(1.0)
				print(debug.text())
			else:
				hud.visible = false
				debug.visible = false
				await t.shot("p%d_%s" % [q, v[0]])
				hud.visible = true
				debug.visible = true
		if first:
			await t.shot("debug")
	s.money = 1e9
	w.camera.focus(Vector3(-60, 0, -10), 150.0)
	await t.wait(3.0)
	var quiet: Array = await pace(4.0)
	for id: String in ["warehouse", "housing"]:
		var at := Vector2.INF
		for sq: ClutterField.Square in w.land.clutter._squares.values():
			for x: ClutterField.Thing in sq.things:
				if x.ours and at == Vector2.INF and s.check_place(id, x.p, 0.4) == "":
					at = x.p
		if at == Vector2.INF:
			print("PRESET no place for ", id)
			continue
		w.camera.focus(Vector3(at.x, 0, at.y), 70.0)
		await t.wait(3.0)
		var area := Rect2(at - Vector2.ONE * 4, Vector2.ONE * 8)
		var before := lying(area)
		await t.shot("before_" + id)
		var b := s.build(id, at, 0.4)
		var r: Array = await pace(5.0)
		print("PRESET %s built at %s: worst picture %.0f ms (%.0f without building), things lying there %d, before %d" % [id, at, r[2], quiet[2], lying(area), before])
		await t.shot("built_" + id)
		s.demolish(b.id)
		r = await pace(5.0)
		print("PRESET %s removed: worst picture %.0f ms, things lying there %d" % [id, r[2], lying(area)])
