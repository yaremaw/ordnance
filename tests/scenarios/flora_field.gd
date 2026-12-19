extends "res://tests/scenarios/field.gd"
## The proving ground from a tank: frame rate while driving, and a tree that it runs into.
func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	go("tank")
	await secs(2.0)
	f.seat.throttle = 1.0
	var n := 0
	var a := Time.get_ticks_msec()
	var worst := 0
	var last := a
	while Time.get_ticks_msec() - a < 8000:
		await t.process_frame
		n += 1
		worst = maxi(worst, Time.get_ticks_msec() - last)
		last = Time.get_ticks_msec()
	print("FIELD %.1f fps, worst picture %d ms" % [n / 8.0, worst])
	await t.shot("field0")
	var flora: FloraField = w.land.flora
	var me := Geo.v2(f.seat.global_position)
	var best: FloraField.Plant
	for l: Array in flora.plants.values():
		for p: FloraField.Plant in l:
			if FloraRules.KINDS[p.kind].has("stem") and (best == null or p.p.distance_to(me) < best.p.distance_to(me)):
				best = p
	var before: int = flora.plants[Vector2i((best.p / 10.0).floor())].size()
	var was: Transform3D = f.seat.global_transform
	f.arena._plant(Geo.v3(best.p))
	f.seat.global_position = Vector3(best.p.x, 0.3, best.p.y) + f.seat.global_basis.z * (float(f.seat.t.hull[3]) + 0.5)
	f.seat.speed = 6.0
	print("FIELD fell ", f.arena.fell(f.seat), " should be ", best.p)
	f.seat.global_transform = was
	f.process_mode = Node.PROCESS_MODE_DISABLED
	f.arena.process_mode = Node.PROCESS_MODE_ALWAYS
	var c := Camera3D.new()
	w.add_child(c)
	c.look_at_from_position(Geo.v3(best.p) + Vector3(12, 7, 14), Geo.v3(best.p) + Vector3(0, 2, 0))
	c.make_current()
	await t.shot("field1")
	await secs(1.6)
	await t.shot("field2")
	print("FIELD trees in that place before %d, after %d" % [before, flora.plants[Vector2i((best.p / 10.0).floor())].size()])
