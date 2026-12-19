extends "res://tests/scenarios/player.gd"
## Close pictures of the real game in its window, without the interface: follows forklifts in the halls and vehicles on
## the roads, several pictures in a row. WHAT=halls, rigs or bays, ONLY=<hall>, DIST=<metres>, STEPS, GAP in seconds.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo(OS.get_environment("SAVE") if OS.has_environment("SAVE") else "res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	await t.wait(2.0)
	s.fill_stocks()
	await t.wait(6.0)
	var dist := float(OS.get_environment("DIST")) if OS.has_environment("DIST") else 16.0
	var steps := int(OS.get_environment("STEPS")) if OS.has_environment("STEPS") else 6
	var gap := float(OS.get_environment("GAP")) if OS.has_environment("GAP") else 1.5
	var what := OS.get_environment("WHAT") if OS.has_environment("WHAT") else "halls"
	var seen := {}
	if what == "rigs":
		for v: Rig in s.transport.traffic.rigs.values():
			if seen.has(v.type) or v.state != "drive":
				continue
			seen[v.type] = true
			for i in steps:
				var q := v.pose()
				await _look(Vector3(q.x, 0, q.y), dist, "rig_%s_%d" % [v.type, i], gap)
		return
	for x: Building in s.buildings.values():
		if not HallFloor.useful(x.def_id) or seen.has(x.def_id) or (OS.has_environment("ONLY") and not x.def_id in OS.get_environment("ONLY").split(",")):
			continue
		seen[x.def_id] = true
		w.camera.focus(x.center(), 40.0)
		await t.wait(2.5)
		if what == "bays":
			var n := 0
			for o: Dictionary in w.yard.bays_of(x.id):
				if n < steps:
					await _look(Transform3D(o.xf).origin, dist, "bay_%s_%d" % [x.def_id, n], 0.4)
				n += 1
			continue
		var f: FloorView = w.yard.floors.get(x.id)
		if f == null:
			continue
		var busy := -1
		for tries in 40:
			for i in f.crew.size():
				if f.crew[i].steps.size() > 4:
					busy = i
			if busy >= 0:
				break
			await t.wait(0.5)
		busy = maxi(busy, 0)
		for i in steps:
			if f.crew.size() > busy:
				var c: Dictionary = f.crew[busy]
				await _look(f._xf * c.at, dist, "hall_%s_%d" % [x.def_id, i], gap)
				print("  %s %d forklift %d at %s carries %s, %s" % [x.def_id, i, busy, c.at.snapped(Vector3.ONE * 0.1), c.key, c.steps.slice(0, 1).map(func(q: Array) -> String: return q[0])])


func _look(at: Vector3, dist: float, name: String, gap: float) -> void:
	w.camera.focus(at, dist)
	await t.wait(0.8)
	await t.shot(name)
	await t.wait(maxf(0.05, gap - 0.8))
