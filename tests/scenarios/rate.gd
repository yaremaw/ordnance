extends "res://tests/scenarios/look.gd"
## Frame rate as the player has it: with the interface, resting and moving, from several heights.
func rate(name_: String, move: Callable) -> void:
	var l: Array[float] = []
	var a := Time.get_ticks_usec()
	var last := a
	while last - a < 5000000:
		move.call()
		await t.process_frame
		var now := Time.get_ticks_usec()
		l.append((now - last) / 1000.0)
		last = now
	var n := l.size()
	l.sort()
	var sc: Screen3D = w.find_children("*", "Screen3D", true, false)[0]
	print("RATE %-18s %4.1f fps   median %.1f ms, slowest of 20: %.1f, worst %.0f   %s" % [name_, n / 5.0, l[n / 2], l[int(n * 0.95)], l[-1], sc._fast.size if sc.is_fast() else sc._vp.size])

func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	if OS.has_environment("Q"): Settings.v.grass = int(OS.get_environment("Q"))
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	await t.wait(2.0)
	for v: Array in VIEWS:
		var c: OrbitCamera = w.camera
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]; c.pitch = v[4]
		await t.wait(4.0)
		await rate(v[0] + " resting", func() -> void: pass)
		await rate(v[0] + " panning", func() -> void: c.target += Vector3(0.25, 0, 0.1) * v[2] / 150.0)
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		await rate(v[0] + " turning", func() -> void: c.yaw += 0.006; c._screen.moving = true)
