extends "res://tests/scenarios/logistics.gd"
## Follows every pallet and every gun from picture to picture, in the vehicles, on the rollers and inside the houses.
## None may come from nowhere or vanish, except in a machine, in a closed lorry or wagon.
## VIEWS=ms,wh: only these buildings. SECONDS: how long each is watched.

const HALLS := ["ms", "sa", "mu", "fo", "fo2", "ap", "ew", "cp", "va", "wh", "td", "rs", "y1", "y3"]


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	s.next_event = 999.0
	var b := plant(s)
	for x: Building in s.buildings.values():
		x.net = 0
	s.make_sandbox()
	var t0 := Time.get_ticks_usec()
	w.yard.rebuild()
	print("  %d bays, planned in %d ms, %d ways without an end: %s" % [w.yard._bays.size(), (Time.get_ticks_usec() - t0) / 1000, w.yard.lost.size(), w.yard.lost])
	expect(w.yard.lost.is_empty(), "every way ends where a forklift can get at the goods")
	for i in 3000:
		if i % 50 == 0:
			s.fill_stocks()
		s._tick(Sim.TICK)
	var only := OS.get_environment("VIEWS").split(",", false)
	var fleet := Seer.new()
	fleet.attach(w)
	w.add_child(fleet)
	fleet.cull = false
	w.fleet.queue_free()
	w.fleet = fleet
	w.yard.fleet = fleet
	w.heavy.fleet = fleet
	w.yard.floors = {}
	Game.speed = 1
	var long := int(OS.get_environment("SECONDS")) if OS.has_environment("SECONDS") else 120
	for k: String in HALLS:
		if only.is_empty() or only.has(k):
			await _follow(b[k], k, long)


class Seer extends FleetView:
	var seen := []
	func goods(key: String, xf: Transform3D) -> void:
		seen.append([key, xf.origin, xf.basis.get_euler().y])
		super(key, xf)


func _all(x: Building) -> Array:
	var out: Array = w.fleet.seen.filter(func(g: Array) -> bool: return g[1].distance_to(x.center()) < x.half.length() + 12.0)
	var f: FloorView = w.yard.floors.get(x.id)
	if f:
		for q: Dictionary in f.slots:
			var y := 0.0
			for i in q.keys.size():
				out.append([q.keys[i], f._xf * (q.p + Vector3(0, y, 0)), x.yaw + q.turns[i]])
				y += w.fleet.height(q.keys[i])
	return out


func _follow(x: Building, k: String, long: int) -> void:
	w.cutaway = 1
	w.camera.focus(x.center(), 60)
	s.fill_stocks()
	for i in 90:
		w.fleet.seen.clear()
		await t.process_frame
	var f: FloorView = w.yard.floors.get(x.id)
	if f == null:
		expect(false, "%s: nobody works here" % k)
		return
	w.yard.late = 0
	w.yard.jams = 0
	# where goods may come and go: machines, the beds of lorries, wagons
	var doors := []
	for q: Dictionary in f.packs + f.feeds:
		doors.append(f._xf * (q.p + HallFloor.ahead(q.a) * 1.9))
	if x.def_id == "rail_station":   # the wagons have their own models
		for q in range(-6, 7):
			doors.append(f._xf * Vector3(q * 5.0, 0, -18.0))
	if f._booth != Vector3.INF:
		doors.append(f._xf * f._booth)
	var was := _all(x)
	var bad := {}
	var moved := 0
	var most := 0
	for i in long * 30:
		if i % 50 == 0:
			s.fill_stocks()
		w.fleet.seen.clear()
		await t.process_frame
		var now := _all(x)
		var open := doors.duplicate()
		for st: String in ["load", "unload"]:
			for key: String in Fleet.LOADS:
				var d := f._dock(key, st)
				if not d.is_empty():
					open.append(f._xf * d.p)
		for pair: Array in [[now, was, "appears"], [was, now, "vanishes"], [now, was, "turns"]]:
			var left: Array = pair[1].duplicate()
			for g: Array in pair[0]:
				var best := -1
				var near := 0.75
				var cost := INF
				for j in left.size():
					if left[j][0] == g[0] and left[j][1].distance_to(g[1]) < 0.75:
						var c: float = left[j][1].distance_to(g[1]) + absf(angle_difference(left[j][2], g[2]))
						if c < cost:
							cost = c
							near = left[j][1].distance_to(g[1])
							best = j
				if best >= 0:
					if pair[2] == "turns":
						if absf(angle_difference(left[best][2], g[2])) > 0.25:
							_note(bad, "turns", f, g, i)
					elif near > 0.005:
						moved += 1
					left.remove_at(best)
				elif pair[2] != "turns" and not open.any(func(p: Vector3) -> bool: return Vector2(p.x - g[1].x, p.z - g[1].z).length() < 2.3):
					if g[1].distance_to(x.center()) < x.half.length() + 9.0:
						_note(bad, pair[2], f, g, i)
		was = now
		for o: Dictionary in w.yard.bays_of(x.id):
			if o.get("into"):
				most = maxi(most, o.into.items.size())
	var want := f.wanted()
	var have := f.shown()
	var more := 0
	for q: String in have:
		more += maxi(0, int(have[q]) - int(want.get(q, 0)))
	var less := 0
	for q: String in want:
		less += maxi(0, int(want[q]) - int(have.get(q, 0)))
	print("  %s %s: %d at work, %d bays, %d moves, queue %d, late %d, jams %d, too many %d, too few %d, off %d/%d" % [k, x.def_id, f.crew.size(), w.yard.bays_of(x.id).size(), moved, most, w.yard.late, w.yard.jams, more, less,
		f.slots.filter(func(q: Dictionary) -> bool: return q.off).size(), f.slots.size()])
	for q: String in bad:
		print("    ", q, " ", bad[q].size(), " times ", bad[q].slice(0, 5))
	# late counts the neighbours too; one that has just come into view may miss its first pallet
	expect(bad.is_empty() and w.yard.late <= 2 and w.yard.jams == 0, "%s: no pallet comes from nowhere or vanishes" % k)


func _note(bad: Dictionary, what: String, f: FloorView, g: Array, i: int) -> void:
	if OS.has_environment("TELL"):
		print("      %d %s %s" % [i, what, g[0]], " ", (f._xf.affine_inverse() * Vector3(g[1])).snappedf(0.01))
		for o: Dictionary in w.yard.bays_of(f.b.id):
			if Vector3(o.xf.origin).distance_to(g[1]) < 7.0:
				var v: Rig = w.yard._guests(o)[0]
				print("         %s job %s taken %d given %d list %s " % [BayWays.name_of(o.y), o.job, o.taken, o.given, o.list], v.state if v else "-", " %.2f" % w.fleet.progress(v) if v else "",
					o.out.items.map(func(it: Dictionary) -> Array: return [it.keys.size(), snappedf(it.u, 0.01), it.out, it.back]) if o.out else [])
	if OS.has_environment("TELL") and Fleet.is_gun(g[0]):
		print("         ", f.carts.map(func(c: Dictionary) -> Array: return [c.key, c.at.snappedf(0.1), c.to]), " ", w.heavy._lift if "_lift" in w.heavy else "")
	bad[what] = bad.get(what, []) + [[i, g[0], (f._xf.affine_inverse() * Vector3(g[1])).snappedf(0.1)]]
