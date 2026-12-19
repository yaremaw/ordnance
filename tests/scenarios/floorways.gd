extends "res://tests/scenarios/logistics.gd"
## Can the forklift of every house reach every place, table and bay without driving through anything?


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	s.next_event = 999.0
	var b := plant(s)
	await t.wait(0.5)
	for x: Building in b.values():
		if not x is Building or not HallFloor.useful(x.def_id):
			continue
		var f := FloorView.new(x, w.fleet, w.yard)
		f._survey()
		f.map.wait()
		f.snap()
		var type: String = f.crew[0].type
		var reach: float = HallFloor.REACH[type]
		var bad := []
		var ends := {}
		for l: Array in [["slot", f.slots.filter(func(q: Dictionary) -> bool: return not q.off and q.r != "gun")], ["feed", f.feeds], ["pack", f.packs], ["bay", f.ends.filter(func(q: Dictionary) -> bool: return q.dir != "gun")]]:
			for i in l[1].size():
				var q: Dictionary = l[1][i]
				if HallFloor.nose(x.def_id, q) == 0.0:
					bad.append("%s%d out of reach %.1f %.1f" % [l[0], i, q.p.x, q.p.z])
				else:
					ends["%s%d" % [l[0], i]] = [HallFloor.before(q, reach, f._nose(q)), q.z, float(q.a)]
		for i in f.crew.size():
			ends["rest%d" % i] = [f.crew[i].at, f.crew[i].z, f.crew[i].yaw]
		for e: String in ends:
			var p: Vector3 = ends[e][0]
			var who := f.crew.filter(func(c: Dictionary) -> bool: return c.z == ends[e][1])
			if who.is_empty():
				bad.append("%s nobody works there" % e)
				continue
			if f.map.cost_at(p.x, p.z, ends[e][2]) > 10.0:
				bad.append("%s stands in something at %.1f %.1f" % [e, p.x, p.z])
			for run: Dictionary in [f.map.drive(who[0].at, who[0].yaw, p, ends[e][2]), f.map.drive(p, ends[e][2], who[-1].at, who[-1].yaw)]:
				if run.is_empty():
					bad.append("%s no way to %.1f %.1f" % [e, p.x, p.z])
					continue
				var hit := 0
				var at := Vector3.ZERO
				for i in run.p.size():
					if f.map.cost_at(run.p[i].x, run.p[i].z, run.y[i]) > 10.0:
						hit += 1
						at = run.p[i]
				if hit > 5:   # cells of half a metre, bodies.gd measures the real thing
					bad.append("%s way cuts %d of %d, at %.1f %.1f" % [e, hit, run.p.size(), at.x, at.z])
		expect(bad.is_empty(), "%s (%s, %d at work, %d ends of ways at %d bays, %d places lost): %d ends, %d faults %s" % [x.def_id, type, f.crew.size() + f._spare.size() * 100, f.ends.size(), w.yard.bays_of(x.id).size(), f.slots.filter(func(q: Dictionary) -> bool: return q.off).size(), ends.size(), bad.size(), bad.slice(0, 14)])
		if OS.get_environment("VIEWS").split(",", false).has(x.def_id):
			for q: Dictionary in f.ends:
				print("  bay side %d x %.1f, %s ends at %.1f %.1f" % [q.o.y.side, q.o.y.x, q.dir, q.p.x, q.p.z])
			for j in f._grid.region.size.y:
				var r := ""
				for i in f._grid.region.size.x:
					r += "#" if f._grid.is_point_solid(Vector2i(i, j)) else "."
				for e: String in ends:
					var c := f.cell(ends[e][0])
					if c.y == j:
						r[c.x] = {"b": "B", "f": "F", "s": "o", "p": "P", "r": "R"}[e[0]]
				print("%6.1f %s" % [j * 0.5 - x.half.y, r])
		f.clear()
