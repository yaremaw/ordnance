extends "res://tests/scenarios/logistics.gd"
## Maps of the halls: how long they take, which ways between all the places there are and how clean they are.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	var seen := {}
	for x: Building in s.buildings.values():
		if not HallFloor.useful(x.def_id) or seen.has(x.def_id):
			continue
		seen[x.def_id] = true
		var f := FloorView.new(x, w.fleet, w.yard)
		f._survey()
		var ms := []
		var m: FloorMap
		for i in 2:
			var t0 := Time.get_ticks_usec()
			m = FloorMap.new()
			m.make(x.def_id, f.plan)
			m.wait()
			ms.append((Time.get_ticks_usec() - t0) / 1000)
		var reach: float = HallFloor.REACH[HallFloor.fork_of(x.def_id)]
		var places := []
		for l: Array in [["slot", f.slots.filter(func(q: Dictionary) -> bool: return not q.off and q.r != "gun")], ["feed", f.feeds], ["pack", f.packs], ["bay", f.ends.filter(func(q: Dictionary) -> bool: return q.dir != "gun")]]:
			for i in l[1].size():
				var p := HallFloor.before(l[1][i], reach, f._nose(l[1][i]))
				places.append([p, float(l[1][i].a), l[1][i].z, "%s%d" % [l[0], i], m.cost_at(p.x, p.z, float(l[1][i].a))])
		var dirty := places.filter(func(q: Array) -> bool: return q[4] > 3.0)
		var none := 0
		var ways := 0
		var bad := 0
		var long := 0.0
		var us := 0
		var t1 := 0.0
		for i in 60:
			var a: Array = places[randi() % places.size()]
			var b: Array = places[randi() % places.size()]
			if a[2] != b[2] or a == b:
				continue
			var t0 := Time.get_ticks_usec()
			var r := m.drive(a[0], a[1], b[0], b[1])
			us = maxi(us, Time.get_ticks_usec() - t0)
			ways += 1
			if r.is_empty():
				none += 1
				continue
			t1 += r.t[-1]
			for k in r.p.size():
				if k:
					long += r.p[k].distance_to(r.p[k - 1])
				if m.cost_at(r.p[k].x, r.p[k].z, r.y[k]) > 10.0:
					bad += 1
		print("%s %d x %d cells, %s ms; %d places, %d not clean %s; %d ways, %d none, %.0f m in %.0f s, %d bad steps, longest search %d us" % [x.def_id, m.w, m.h, ms, places.size(), dirty.size(), dirty.slice(0, 6).map(func(q: Array) -> String: return "%s at %.1f %.1f: %.0f" % [q[3], q[0].x, q[0].z, q[4]]), ways, none, long, t1, bad, us])
