extends "res://tests/scenarios/late.gd"
## Runs headless. Feeds the field camera pictures of uneven length, as a slow computer makes them, and measures jerks.
var f: FieldMode
var rng := RandomNumberGenerator.new()

func slice() -> float:
	return [0.012, 0.028, 0.030, 0.043, 0.035, 0.080][rng.randi_range(0, 5)]

## step(time, dt) sets up the picture; returns [biggest side step of the player on the screen, biggest change of camera speed]
func feed(sec: float, step: Callable) -> Array:
	var x := 0.0
	var shown := []
	var last_v := Vector3.INF
	var last_p := w.camera.position
	var worst := 0.0
	var first := 0.0
	var off := PackedFloat32Array()
	while x < sec:
		var dt := slice()
		x += dt
		step.call(x, dt)
		f._process(dt)
		var v := (w.camera.position - last_p) / dt
		if first == 0.0:
			first = v.length() * dt
		if last_v.is_finite():
			worst = maxf(worst, (v - last_v).length() * dt)
		last_v = v
		last_p = w.camera.position
		if x > sec * 0.5:
			off.append((f._subject() - f._pos).length())
	var lo := 9.9
	var hi := 0.0
	for o in off:
		lo = minf(lo, o)
		hi = maxf(hi, o)
	return [hi - lo, worst, first]

func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	hud.start_field("soldier", "range", [])
	f = w.field
	f.bot = true
	await t.wait(1.5)
	expect(w.field != null and f.trooper != null, "field works headless")
	f.set_process(false)
	f.set_physics_process(false)
	f.trooper.set_process(false)
	f.trooper.set_physics_process(false)
	f.view.set_process(false)
	var rig := f.trooper.rig
	var mid := Vector2(800, 450)
	f.pointer = mid
	feed(1.0, func(_x: float, _dt: float) -> void: pass)
	var r := feed(2.0, func(_x: float, _dt: float) -> void: pass)
	expect(r[1] < 0.002, "stands still: %.4f m" % r[1])
	r = feed(2.0, func(_x: float, dt: float) -> void: rig.global_position.x -= 5.0 * dt)
	expect(r[0] < 0.005, "runs at 5 m/s: the player wanders by %.3f m in the picture" % r[0])
	feed(1.5, func(_x: float, _dt: float) -> void: pass)
	f.pointer = Vector2(1100, 120)
	f.view.looking = true
	r = feed(2.0, func(_x: float, _dt: float) -> void: pass)
	expect(r[1] < 0.8, "starts to aim: first step %.2f m, biggest change of speed %.2f m per picture" % [r[2], r[1]])
	for shot: Array in [["rifle", 0.012, 0.1], ["tank gun", 0.35, 9.0]]:
		var next := [0.0]
		var far := [0.0]
		var biggest := [0.0]
		var old := [Vector3.ZERO]
		feed(2.0, func(x: float, _dt: float) -> void:
			far[0] = maxf(far[0], f._kick.length())
			biggest[0] = maxf(biggest[0], (f._kick - old[0]).length())
			old[0] = f._kick
			if x >= next[0]:
				next[0] = x + float(shot[2])
				f._recoil(Vector3(1, 0, 0), shot[1]))
		expect(far[0] < 0.4, "%s: pushes back %.3f m, at most %.3f m from one picture to the next" % [shot[0], far[0], biggest[0]])
		feed(1.5, func(_x: float, _dt: float) -> void: pass)
	w.camera._shake = 0.8
	var jump := [0.0]
	feed(1.0, func(_x: float, _dt: float) -> void: pass)
	f.set_process(true)
	# turning while aiming, then letting go: the sight may not leave its place for a single picture
	f.set_physics_process(true)
	f.bot = false
	warp(Vector2(1100, 200))
	await t.wait(1.0)
	await press(true, Vector2(1100, 200), MOUSE_BUTTON_RIGHT)
	await t.wait(1.5)
	var away := 0.0
	var old_way := 0.0
	var swing := 0.0
	for turn in 4:
		press(true, Vector2(1100, 200), MOUSE_BUTTON_MIDDLE)
		var yaw0 := f.yaw
		for i in 90:
			await t.process_frame
			if i > 2 and i < 80 and f._turning:
				MouseGrip.cursor.put(MouseGrip.cursor.at + Vector2i(-6, 2))
			if i == 80:
				press(false, Vector2(MouseGrip.cursor.at), MOUSE_BUTTON_MIDDLE)   # Windows reports the hidden cursor here
			away = maxf(away, f.pointer.distance_to(Vector2(1100, 200)))
			if not f._turning:
				old_way = maxf(old_way, t.root.get_mouse_position().distance_to(Vector2(1100, 200)))
		swing = maxf(swing, absf(f.yaw - yaw0))
		await t.wait(0.3)
	expect(swing > 0.2, "turns by %.2f rad while aiming" % swing)
	expect(away < 2.0, "the sight moves by at most %.0f px while turning and letting go (position of the last event: %.0f px)" % [away, old_way])
	# a worn button that lets go for a moment
	await t.wait(1.5)
	var lost := 0
	var least := f._lead.length()
	for gap: float in [0.03, 0.06, 0.12]:
		press(false, Vector2(1100, 200), MOUSE_BUTTON_RIGHT)
		var end := Time.get_ticks_msec() + int(gap * 1000.0)
		while Time.get_ticks_msec() < end:
			await t.process_frame
			lost += int(not f.view.looking)
			least = minf(least, f._lead.length())
		await press(true, Vector2(1100, 200), MOUSE_BUTTON_RIGHT)
		await t.wait(0.1)
	expect(lost == 0 and least > f._lead.length() - 0.05, "aiming survives a worn button: %d pictures without aim, the view gives way by %.2f m" % [lost, f._lead.length() - least])
	await press(false, Vector2(1100, 200), MOUSE_BUTTON_RIGHT)
	await t.wait(0.25)
	expect(not f.view.looking, "a real release ends aiming within 0.25 s")
	f.bot = true
	# the waiting rule: a busy chip, then an idle one
	for i in 300: Pace.measure(8.0 + maxf(0.0, 30.0 - Pace.wait) * randf_range(0.9, 1.1))
	expect(Pace.wait > 15.0 and Pace.wait <= 25.0, "waits %.0f ms while the chip is busy" % Pace.wait)
	Pace.wait = 0.0
	for i in 300: Pace.measure(8.0 * randf_range(0.9, 1.1))
	expect(Pace.wait < 7.0, "waits %.1f ms when it is not" % Pace.wait)
	Pace.wait = 0.0
	# the recorder
	var tr := Trace.new(w)
	w.add_child(tr)
	await t.wait(0.5)
	tr.queue_free()
	await t.wait(0.2)
	var file := FileAccess.open("user://trace.csv", FileAccess.READ)
	var head := file.get_line()
	var line := file.get_line()
	expect(head.split(",").size() == line.split(",").size(), "recorder writes %d columns" % line.split(",").size())
	f.quit()
	await t.wait(0.3)
	expect(w.field == null and w.camera.enabled, "back at the factory")
	var c := w.camera
	var m := MouseGrip.cursor
	var p := Vector2(1000, 500)
	await move(p)
	await t.wait(0.3)
	var y0 := c.yaw
	await press(true, p, MOUSE_BUTTON_RIGHT)
	lost = 0
	for i in 120:
		m.put(m.at + Vector2i(4, 0))
		if i in [40, 80]:
			press(false, Vector2(m.at), MOUSE_BUTTON_RIGHT)
		if i in [44, 86]:
			press(true, Vector2(m.at), MOUSE_BUTTON_RIGHT)
		await t.process_frame
		lost += int(not c._grip.held)
	await t.wait(0.3)   # the view glides through what it missed during the second slip
	expect(lost == 0, "turning survives a worn button: cursor shown in %d pictures" % lost)
	var px := absf(c.yaw - y0) / (OrbitCamera.TURN * float(Settings.v.rotate_speed))
	expect(absf(px - 480.0) < 14.0, "no movement is lost: %.0f of 480 px" % px)
	press(false, Vector2(m.at), MOUSE_BUTTON_RIGHT)
	await t.process_frame
	await t.process_frame
	y0 = c.yaw
	m.put(m.at + Vector2i(30, 10))   # it may still be a slip, but the view must not turn
	await t.wait(0.25)
	expect(not c._grip.held and c._turning == 0 and c.yaw == y0 and Vector2(m.at).distance_to(p + Vector2(30, 10)) < 3.0, "a real release gives the cursor back at %s, the view stays" % m.at)

	# a slip right at the start of a turn is no right click
	hud.tools.set_mode("link")
	await move(p)
	await press(true, p, MOUSE_BUTTON_RIGHT)
	await press(false, p, MOUSE_BUTTON_RIGHT)
	await t.wait(0.05)
	await press(true, p, MOUSE_BUTTON_RIGHT)
	await t.wait(0.5)
	expect(hud.tools.mode == "link", "a slip keeps the tool")
	m.put(m.at + Vector2i(60, 0))
	await t.wait(0.1)
	await press(false, Vector2(m.at), MOUSE_BUTTON_RIGHT)
	await t.wait(0.5)
	expect(hud.tools.mode == "link", "turning keeps the tool")
	await press(true, p, MOUSE_BUTTON_RIGHT)
	await press(false, p, MOUSE_BUTTON_RIGHT)
	await t.wait(0.5)
	expect(hud.tools.mode == "", "a right click puts the tool away")
	# F11, without touching the settings of the player
	var keep := FileAccess.get_file_as_bytes(Settings.PATH)
	var full: bool = Settings.v.fullscreen
	await key(KEY_F11)
	expect(Settings.v.fullscreen != full, "F11 switches")
	await key(KEY_F11)
	expect(Settings.v.fullscreen == full, "F11 switches back")
	if keep.size():
		FileAccess.open(Settings.PATH, FileAccess.WRITE).store_buffer(keep)
	var r1 := Settings.fit(Vector2i(1600, 900), Rect2i(0, 0, 1920, 1040), Vector2i(16, 39), Vector2i(8, 31))
	var r2 := Settings.fit(Vector2i(1600, 900), Rect2i(0, 0, 1366, 728), Vector2i(16, 39), Vector2i(8, 31))
	expect(r1.size == Vector2i(1600, 900) and r1.position.y > 31 and r2.position.y >= 31 and r2.end.y <= 728 and r2.end.x <= 1366, "the window fits: %s, small screen %s" % [r1, r2])


func expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
