extends "res://tests/scenarios/field.gd"
## The grass in motion: frame times while the camera crosses the land, pictures of one zoom in small steps, of the wind,
## of every quality and from the ground, the numbers of F3 and the settings page.
func fly(name_: String, a: Vector2, b: Vector2, dist: float, sec: float) -> void:
	var c: OrbitCamera = w.camera
	var l: Array[float] = []
	c.focus(Geo.v3(a), dist)
	c.pitch = 0.6
	await secs(2.0)
	var from := Time.get_ticks_usec()
	var last := from
	var waiting := 0
	while last - from < sec * 1e6:
		c.focus(Geo.v3(a.lerp(b, (last - from) / (sec * 1e6))), dist)
		await t.process_frame
		var now := Time.get_ticks_usec()
		l.append((now - last) / 1000.0)
		last = now
		waiting = maxi(waiting, w.land.grass._want.size())
	l.sort()
	print("MOVE %-18s middle %.1f ms, 99 %% %.1f, worst %.1f, over 50 ms: %d, squares waiting at most %d" % [name_, l[l.size() / 2], l[int(l.size() * 0.99)], l[-1], l.filter(func(x: float) -> bool: return x > 50.0).size(), waiting])


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.grass = 2
	Settings.v.resolution = 1
	Settings.v.antialiasing = 4
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	var a := Time.get_ticks_msec()
	while not w.land.grass._rest.is_empty(): await t.process_frame
	print("MOVE whole land after %.1f s more, %s, memory %.0f MB" % [(Time.get_ticks_msec() - a) / 1000.0, w.land.grass.count(w.camera), Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6])
	for q: int in [0, 2]:
		Settings.put("grass", q)
		await fly("grass %d, works" % q, Vector2(-250, -20), Vector2(180, 40), 50.0, 10.0)
		await fly("grass %d, rim" % q, Vector2(-250, -190), Vector2(180, -190), 50.0, 10.0)
	var c: OrbitCamera = w.camera
	c.yaw = 0.3
	c.pitch = 0.5
	for i in 8:
		c.focus(Vector3(-40, 0, -215), 45.0 + i * 8.0)
		await secs(1.5)
		await t.shot("zoom%d" % i)
	c.focus(Vector3(-70, 0, -190), 22.0)
	await secs(2.0)
	for i in 4:
		await t.shot("wind%d" % i)
		await secs(0.7)
	for q in 4:
		Settings.put("grass", q)
		c.focus(Vector3(-50, 0, -195), 45.0)
		await secs(4.0)
		await t.shot("q%d" % q)
	hud.visible = true
	var dbg := GrassDebug.new(w)
	tree.root.add_child(dbg)
	Settings.put("grass", 2)
	dbg.visible = true
	await secs(3.0)
	await t.shot("debug")
	dbg.visible = false
	for v: String in ["tank", "soldier"]:
		go(v)
		await secs(2.5)
		if f.seat:
			f.seat.throttle = 1.0
			await secs(3.0)
		await t.shot("f_" + v)
		f.press(KEY_ESCAPE)
		await secs(1.0)
	Dialog.settings(hud)
	await secs(1.0)
	await t.shot("settings")
