extends "res://tests/scenarios/player.gd"
## A look at the real game in its window: the camera goes from hall to hall of the ready-made factory, takes pictures
## and measures how long they take. It does not touch the mouse. SAVE=<file> looks at another game.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo(OS.get_environment("SAVE") if OS.has_environment("SAVE") else "res://assets/demo_factory.dat")
	await enter(tree)
	await t.wait(3.0)
	Game.speed = 1
	var seen := {}
	for x: Building in s.buildings.values():
		if not HallFloor.useful(x.def_id) or seen.has(x.def_id):
			continue
		seen[x.def_id] = true
		for far: float in [95.0, 42.0]:
			w.camera.focus(x.center() if far > 50 else _bay_of(x), far)
			await t.wait(2.0)
			var list: Array[float] = []
			for turn in 2:
				var t0 := Time.get_ticks_usec()
				while Time.get_ticks_usec() - t0 < 3000000:
					var t1 := Time.get_ticks_usec()
					await t.process_frame
					list.append((Time.get_ticks_usec() - t1) / 1000.0)
				await t.shot("%s_%d_%d" % [x.def_id, int(far), turn])
			list.sort()
			print("  %-17s at %3d m: %.0f fps, slowest twentieth %.0f fps, worst %.0f ms" % [x.def_id, int(far), 1000.0 / list[list.size() / 2], 1000.0 / list[int(list.size() * 0.95)], list[-1]])


func _bay_of(x: Building) -> Vector3:
	for o: Dictionary in w.yard.bays_of(x.id):
		return (Transform3D(o.xf).origin + x.center()) * 0.5 if x.half.length() < 25.0 else Transform3D(o.xf).origin.lerp(x.center(), 0.2)
	return x.center()
