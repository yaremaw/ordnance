extends "res://tests/scenarios/field.gd"
## Close pictures of the grass, its wind, a keep-off zone made while playing, and the proving ground from a tank.
func inside(z: PackedVector2Array) -> int:
	var n := 0
	for q: GrassField.Square in w.land.grass._squares.values():
		if not Geo.bounds(z).intersects(Rect2(Vector2(q.key) * 32.0, Vector2.ONE * 32.0)):
			continue
		if true:
			for i in range(0, q.buf.size(), GrassField.ROW):
				if Geometry2D.is_point_in_polygon(Vector2(q.buf[i + 3], q.buf[i + 11]) + Vector2(q.key) * 32.0, z):
					n += 1
	return n


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.grass = 2
	Settings.v.resolution = 1
	Settings.v.antialiasing = 4
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	go("tank")
	await secs(2.0)
	f.seat.throttle = 1.0
	await secs(2.0)
	await t.shot("tank")
	print("NEAR in the field ", w.land.grass.count(w.camera), " waiting ", w.land.grass._want.size())
	f.press(KEY_ESCAPE)
	await secs(1.0)
	hud.visible = false
	var c: OrbitCamera = w.camera
	c.yaw = 0.3
	for v: Array in [["low", 14.0, 0.3], ["near", 22.0, 0.5], ["mid", 45.0, 0.6]]:
		c.focus(Vector3(-28, 0, -208), v[1])
		c.pitch = v[2]
		await secs(2.0)
		for i in 3:
			await t.shot("%s%d" % [v[0], i])
			await secs(0.6)
	var z := PackedVector2Array([Vector2(-36, -214), Vector2(-20, -214), Vector2(-20, -204), Vector2(-36, -204)])
	while not w.land.grass._rest.is_empty(): await t.process_frame
	var before := inside(z)
	w.land.keep_off["test"] = z
	w.ground_changed()
	await secs(2.0)
	print("NEAR clumps in the zone: %d, kept off: %d" % [before, inside(z)])
	await t.shot("zone")
