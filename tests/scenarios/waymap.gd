extends "res://tests/scenarios/logistics.gd"
## Draws the floor of some houses with the ways of their bays as text, and says which way has no end. VIEWS=ms,wh or all


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	var t1 := Time.get_ticks_msec()
	var b := plant(s)
	print("  plant made in %d ms, with roads and bays" % (Time.get_ticks_msec() - t1))
	BayWays._live.clear()
	var t0 := Time.get_ticks_usec()
	w.yard.rebuild()
	print("  planned in %d ms, %d ways without an end" % [(Time.get_ticks_usec() - t0) / 1000, w.yard.lost.size()])
	for x: Building in s.buildings.values():   # would it work if this way was the only one?
		var p: BayWays = w.yard.marks.get(x.id)
		if p == null or p.lost.is_empty():
			continue
		var alone := p.lost
		print("    ", x.def_id, " ", p.ways.size(), " ways: ", alone)
	for k: String in OS.get_environment("VIEWS").split(",", false):
		var x: Building = b[k]
		var p: BayWays = w.yard.marks[x.id]
		print(x.def_id, " ", x.half, " ", p.ways.size(), " ways, ", p.slots.filter(func(q: Dictionary) -> bool: return q.off).size(), " places off")
		var m := BayWays.floor_of(x.def_id)
		var r := []
		for j in m[2]:
			var l := ""
			for i in m[1]:
				l += "#" if m[3][j * m[1] + i] else ("." if not p.grid.is_point_solid(Vector2i(i, j)) else ",")
			r.append(l)
		var put := func(q: Vector2, c: String) -> void:
			if q.is_finite():
				var g := p._cell(q)
				r[g.y][g.x] = c
		for q: Dictionary in p.slots:
			put.call(q.p, {"in": "i", "out": "o", "any": "a", "gun": "G"}.get(q.r, "?") if not q.off else "x")
		for id: String in p.ways:
			var l: PackedVector2Array = p.ways[id].pts
			for i in l.size() - 1:
				for n in int(l[i].distance_to(l[i + 1]) / 0.4) + 1:
					put.call(l[i].move_toward(l[i + 1], n * 0.4), "L" if id in p.lost else ("I" if id.ends_with("in") else "O"))
			put.call(p.ways[id].stand, "S")
		for j in r.size():
			print("%6.1f %s" % [j * 0.5 - x.half.y, r[j]])
