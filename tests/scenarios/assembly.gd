extends "res://tests/scenarios/logistics.gd"
## The parts of tanks and guns: every part comes out of something closed and moves without jumps until it is on.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	s.next_event = 999.0
	var b := plant(s)
	await t.wait(0.3)
	for job: Array in [[b.va, "tank"], [b.va, "apc"], [b.va, "spg"], [b.ap, "howitzer"]]:
		await _line(job[0], job[1])


func _line(x: Building, key: String) -> void:
	var v: PlantView = w._views[x.id].plant
	var l: AssemblyView = v._line
	x.line = l.cars.map(func(_c: Variant) -> String: return key)
	if OS.has_environment("BREAK"):
		l._note = l._note.duplicate()
		l._note.slide = 0.8
	l.update(0.0)
	var was := {}
	var faults := []
	var parts := {}
	const N := 1500
	for i in N + 1:
		var p := float(i) / N
		l.update(p)
		var now := {}
		for c in l.cars.size():
			for n: Node3D in l.cars[c].node.find_children("*", "MeshInstance3D", true, false):
				now["%d %s" % [c, n.name]] = [n.is_visible_in_tree() or n.visible, n.global_position]
		if l._engine:
			now.engine = [l._engine.visible, l._engine.global_position]
		for h: String in l._hoists:
			now["hook " + h] = [true, v._model.to_global(l._hoists[h].hook)]
		for k: String in now:
			parts[k.get_slice(" ", 1)] = true
			if not was.has(k):
				continue
			if now[k][0] and was[k][0] and now[k][1].distance_to(was[k][1]) > 0.35:
				faults.append("%s jumps %.1f m at %.2f" % [k, now[k][1].distance_to(was[k][1]), p])
			if now[k][0] != was[k][0]:
				var at: Vector3 = v._model.to_local(now[k][1])
				var car := int(k) if k[0].is_valid_int() else -1
				var away := absf(at.z - l._z)
				var kind := k.get_slice(" ", 1)
				if kind.begins_with("hull_open") or (kind == "body" and car >= 0):
					faults.append("%s switches at %.2f" % [k, p])
				elif away < 2.6 and not (k == "engine" and not now[k][0]):
					faults.append("%s %s at %.2f, %.1f m beside the line %s" % [k, "shows" if now[k][0] else "hides", p, away, at.round()])
		was = now
	expect(faults.is_empty(), "%s: %d kinds of parts, %d faults %s" % [key, parts.size(), faults.size(), faults.slice(0, 8)])
