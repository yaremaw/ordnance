extends "res://tests/scenarios/player.gd"
## Transport inside the plant: a whole factory with every kind of vehicle. Goods arrive, nobody is stuck, nobody
## drives through anything, the pictures of the loads have no jumps, saves work in the middle of a drive, and the
## panels do what they say.


func expect(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)


## Draws as FleetView does and notes where every pallet is.
class Watcher extends FleetView:
	var seen := []
	func goods(key: String, xf: Transform3D) -> void:
		seen.append([key, xf.origin])
		super(key, xf)


const LINKS := [["y1", "ms"], ["ms", "sa"], ["sa", "td"], ["y2", "cp"], ["cp", "wh"], ["y1", "wh"], ["ms", "wh"], ["wh", "mu"], ["mu", "td"],
	["y3", "fo"], ["fo", "wh"], ["wh", "ap"], ["ap", "rs"], ["y4", "wh"], ["wh", "ew"], ["wh", "va"], ["y6", "fo2"], ["fo2", "wh"]]


func plant(g: Sim) -> Dictionary:
	var tb := TestBuilder.new(g)
	for k: String in TestLayout.STREETS:
		tb.road(TestLayout.STREETS[k])
	g._refresh_topology()
	var b := {}
	for k: String in TestLayout.SITES:
		var x: Array = TestLayout.SITES[k]
		b[k] = tb.put_by(x[0], x[1], x[2])
	b.y2.import_kind = "chemicals"
	b.y4.import_kind = "electronics"
	b.rs = tb.put("rail_station", -70, -190)
	for k: Array in LINKS:
		tb.link(b[k[0]], b[k[1]], 1 if k[1] == "rs" else 2)   # a second truck bay at the slanting station would be in the way of the first
	for x: Array in [["y1", "ms", "electric"], ["fo2", "wh", "telehandler"], ["y3", "fo", "heavy"], ["ms", "wh", "tugger"]]:
		var r := g.transport.between(b[x[0]].id, b[x[1]].id)
		if not r.is_empty() and r.type != x[2]:
			g.transport.set_type(r.id, x[2])
	expect(tb.errors.is_empty(), "plant with %d buildings, %d connections, %d vehicles" % [g.buildings.size(), g.transport.routes.size(), g.transport.traffic.rigs.size()])
	return b


func _who(g: Sim, v: Rig) -> String:
	var out := []
	for k in 6:
		if v == null:
			break
		out.append("%s %s at %s s %.0f/%.0f %s" % [v.type, v.state, v.pose().snapped(Vector3.ONE), v.s, v.leg.length if v.leg else 0.0,
			"" if v.route == 0 else "%s > %s" % [g.buildings[g.transport.routes[v.route].a].def_id, g.buildings[g.transport.routes[v.route].b].def_id]])
		var next: Rig = null
		var ahead := v.gates.keys()
		ahead.sort()
		for i: int in ahead:
			if not g.transport.traffic._open(v.gates[i]):
				for id: int in v.gates[i]:
					var o: Rig = g.transport.traffic.rigs.get(id)
					if o and o.trip == v.gates[i][id][0] and o.held <= v.gates[i][id][1]:
						next = o
						out[-1] += "(gate %.0f m ahead, until the other one is at %.0f)" % [i * Traffic.STEP - v.s, v.gates[i][id][1] * Traffic.STEP]
				break
		if next == null and not v.blocked.is_empty():
			next = g.transport.traffic.rigs.get(v.blocked[0])
		v = next
	return " <- ".join(out)


## Every sender always has something, every receiver always has room.
func feed(g: Sim) -> void:
	for r: Dictionary in g.transport.routes.values():
		var a: Building = g.buildings[r.a]
		var b: Building = g.buildings[r.b]
		if a.total() < 100:
			for k: String in g.transport.cargo(a, b):
				a.stock[k] = 60
		if b.total() > 100 and b.def_id != "warehouse":
			b.stock = {}


## A wheeled vehicle moves where its fixed axle points, and turns no tighter than it can.
func slides(g: Sim, was: Dictionary) -> int:
	var n := 0
	for v: Rig in g.transport.traffic.rigs.values():
		if v.leg == null:
			was.erase(v.id)
			continue
		var p := v.leg.pose(v.s)
		if was.has(v.id) and was[v.id][1] == v.trip:
			var q: Vector3 = was[v.id][0]
			var d := Vector2(p.x - q.x, p.y - q.y)
			var turn := absf(angle_difference(p.z, q.z))
			if d.length() > 0.15:
				var off := absf(d.normalized().dot(Vector2.from_angle((p.z + angle_difference(p.z, q.z) * 0.5) + PI / 2)))
				if off > 0.12 or turn / d.length() > 1.36 / float(Fleet.spec(v.type).turn):   # the inner lane of the tightest street bend has 4.5 m
					n += 1
					if n < 4:
						print("   %s at %s: sideways %.2f, %.2f rad in %.2f m" % [v.type, p, off, turn, d.length()])
			elif turn > 0.2:
				n += 1
		was[v.id] = [p, v.trip]
	return n


func run(tree: SceneTree) -> void:
	# --------------------------------------------------------------- simulation
	var g := Sim.new()
	g.new_game("relaxed", "Test", 5)
	g.make_sandbox()
	plant(g)
	expect(g.sections.list.size() >= 6, "sections: %s" % ", ".join(g.sections.list.values().map(func(x: Dictionary) -> String: return x.name)))
	var types := {}
	for v: Rig in g.transport.traffic.rigs.values():
		types[v.type] = int(types.get(v.type, 0)) + 1
	expect(Fleet.ORDER.all(func(k: String) -> bool: return types.has(k)) and types.has("lorry"), "every kind of vehicle: %s" % types)
	for x: Building in g.buildings.values():
		x.net = 0
	var crossed := 0   # nobody drives through a bay of the same connection, or two vehicles wait for each other for ever
	for r: Dictionary in g.transport.routes.values():
		for e in 2:
			for y: Dictionary in r.bays[e]:
				for q: Dictionary in r.bays[e]:
					if q != y and g.transport._sweeps([r.type, y, r.bays[1 - e]], [r.type, q, r.bays[1 - e]]):
						crossed += 1
	expect(crossed == 0, "no way into a bay crosses the next one (%d)" % crossed)
	var bad := 0
	var off := 0
	var longest := 0.0
	var was := {}
	for i in 4800:   # 20 days
		g._tick(0.1)
		if i % 20 == 0:
			feed(g)
		if i % 4 == 0:
			bad += Overlaps.count(g)
		off += slides(g, was)
		for v: Rig in g.transport.traffic.rigs.values():
			longest = maxf(longest, v.stuck)
			if v.stuck > 45.0 and v.stuck < 45.11:
				print("   waits: %s" % _who(g, v))
	var idle := g.transport.routes.values().filter(func(r: Dictionary) -> bool: return r.sent == 0)
	for r: Dictionary in idle:
		print("   nothing from %s to %s" % [g.buildings[r.a].def_id, g.buildings[r.b].def_id])
		for v: Rig in g.transport.rigs_of(r.id):
			print("      ", _who(g, v), " load ", v.load, " idle %.0f asked %d blocked %s after %s" % [v.idle, v.asked, v.blocked, v.after])
	var sent := 0
	for r: Dictionary in g.transport.routes.values():
		sent += r.sent
	expect(idle.is_empty(), "goods arrive on every connection, %d pallets in 20 days%s" % [sent, ", nothing on %d" % idle.size() if idle else ""])
	expect(bad == 0, "no vehicle touches another one or a building (%d)" % bad)
	expect(off == 0, "nobody slides sideways or turns too tight (%d)" % off)
	expect(g.transport.traffic.jams == 0 and longest < 60.0, "nobody is stuck for long, longest wait on the road %.0f s" % longest)

	# --------------------------------------------------------------- save and load
	var moving := g.transport.traffic.rigs.values().filter(func(v: Rig) -> bool: return v.state == "drive")
	var d: Dictionary = bytes_to_var(var_to_bytes(g.to_dict()))
	var h := Sim.new()
	h.from_dict(d)
	var apart := 0.0
	var same := h.transport.traffic.rigs.size() == g.transport.traffic.rigs.size()
	for v: Rig in g.transport.traffic.rigs.values():
		var u: Rig = h.transport.traffic.rigs.get(v.id)
		same = same and u != null and u.state == v.state and u.load == v.load
		if u and u.leg and v.leg:
			apart = maxf(apart, (u.leg.pose(u.s) - v.leg.pose(v.s)).length())
			if (u.leg.pose(u.s) - v.leg.pose(v.s)).length() > 0.05:
				print("   moved: ", _who(g, v), " -> ", u.pose(), " s ", u.s, "/", u.leg.length, " way ", v.way, " nodes ", g.transport.lanes.segs.size(), " ", h.transport.lanes.segs.size())
	expect(same and apart < 0.05, "saved with %d vehicles on the road, all there again within %.3f m" % [moving.size(), apart])
	for x: Building in h.buildings.values():
		x.net = 0
	bad = 0
	for i in 1200:
		h._tick(0.1)
		if i % 20 == 0:
			feed(h)
		if i % 4 == 0:
			bad += Overlaps.count(h)
	var more := 0
	for r: Dictionary in h.transport.routes.values():
		more += r.sent
	expect(more > sent and bad == 0 and h.transport.traffic.jams == 0, "they drive on after loading, %d more pallets" % (more - sent))

	# --------------------------------------------------------------- an old save
	var old := Sim.new()
	old.from_dict(FileAccess.open("res://tests/old_save.dat", FileAccess.READ).get_var())
	expect(old.transport.routes.size() >= 8 and old.note != "", "a save with conveyors loads, %d connections. %s" % [old.transport.routes.size(), old.note])
	for i in 1200:
		old._tick(0.1)
	expect(old.transport.traffic.jams == 0, "and runs")

	# --------------------------------------------------------------- the picture
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	s.next_event = 999.0
	w.set_process(false)
	var b := plant(s)
	for x: Building in s.buildings.values():
		x.net = 0
	var eye := Watcher.new()
	eye.cull = false
	w.add_child(eye)
	eye.attach(w)
	w.yard.fleet = eye
	w.camera.target = Geo.v3(b.wh.pos)
	w.camera.dist = 400.0
	Game.set_speed(0)
	var last := []
	var jumps := 0
	var most := 0
	var kinds := {}
	for i in 2400:   # 240 s in steps of 0.1 s
		s._tick(0.1)
		s.frac = 0.0
		if i % 20 == 0:
			feed(s)
		eye.seen = []
		eye.begin()
		eye.update()
		w._update_floors(0.1)   # from so far away nobody is at work in the houses
		w.yard.update(0.1)
		eye.finish()
		most = maxi(most, eye.seen.size())
		if i > 0:   # every load has one like it close by in the next picture, unless it is behind a curtain
			for p: Array in last:
				var near := INF
				for q: Array in eye.seen:
					if q[0] == p[0]:
						near = minf(near, q[1].distance_squared_to(p[1]))
				if near > 4.0 and not _inside(p[1]):
					jumps += 1
					kinds[p[0]] = int(kinds.get(p[0], 0)) + 1
					if jumps < 6:
						print("   %s vanished at %s, the next one is %.1f m away" % [p[0], p[1].snapped(Vector3.ONE * 0.01), sqrt(near)])
						for v: Rig in s.transport.traffic.rigs.values():
							if v.leg and Geo.v3(v.leg.at_pos(v.s) if v.leg.has_method("at_pos") else Vector2(v.pose().x, v.pose().y)).distance_to(p[1]) < 9.0:
								print("      %s %s t %.2f s %.1f load %s bay %d side %d pose %s" % [v.type, v.state, v.t, v.s, v.load, v.bay, v.side, v.pose()])
						for x: Building in s.buildings.values():
							if x.distance(Geo.v2(p[1])) < 8.0:
								print("      %s %.2f m away, parts %s" % [x.def_id, x.distance(Geo.v2(p[1])), x.stock.get(p[0])])
		last = eye.seen
	expect(most > 30, "up to %d pallets in the picture" % most)
	expect(jumps == 0, "no load jumps or vanishes in the open (%d %s)" % [jumps, kinds])
	w.yard.fleet = w.fleet
	eye.queue_free()
	for dist: float in [400.0, 90.0]:
		w.camera.dist = dist
		var us := INF   # the best of ten, other programs may be busy
		for k in 10:
			var t0 := Time.get_ticks_usec()
			for i in 10:
				w.fleet.begin()
				w.fleet.update()
				w.yard.update(0.016)
				w.fleet.finish()
			us = minf(us, (Time.get_ticks_usec() - t0) / 10.0)
		var parts := 0
		for id: String in w.fleet._kit:
			for x: Dictionary in w.fleet._kit[id].values():
				parts += int(x.n > 0)
		expect(us < 6000.0, "one picture of the fleet from %d m takes %.1f ms, %d draw calls without shadows" % [dist, us / 1000.0, parts])
	# the renderer multiplies the paint by the colour of the instance, which starts black
	var black := {}
	var seen := 0
	for id: String in w.fleet._kit:
		for part: String in w.fleet._kit[id]:
			var mm: MultiMesh = w.fleet._kit[id][part].mm
			seen += 1
			if not mm.use_colors or mm.get_meta("white", 0) != mm.instance_count:
				black[id + "/" + part] = true
	expect(seen > 0 and black.is_empty(), "%d parts of vehicles and loads keep their paint, black: %s" % [seen, black.keys()])
	w.set_process(true)
	Game.set_speed(1)
	await t.wait(0.5)

	# --------------------------------------------------------------- panels
	w.camera.focus(b.ms.center(), 150)
	await t.wait(1.0)
	hud._on_picked(b.ms)
	await t.wait(0.4)
	var link := s.transport.between(b.ms.id, b.sa.id)
	await button("To Small Arms")
	await t.wait(0.4)
	expect(hud.panel is LinkPanel and hud.panel.id == link.id, "a connection opens from the building")
	var n := s.transport.rigs_of(link.id).size()
	for bt: Button in hud.panel.find_children("*", "Button", true, false):
		if bt.icon == Defs.icon("plus"):
			await click(bt.get_global_rect().get_center())
			break
	await t.wait(0.3)
	expect(s.transport.rigs_of(link.id).size() == n + 1, "plus buys a vehicle")
	for bt: Button in hud.panel.find_children("*", "Button", true, false):
		if bt.icon == Defs.icon("minus"):
			await click(bt.get_global_rect().get_center())
			break
	await t.wait(0.3)
	expect(s.transport.rigs_of(link.id).size() == n, "minus sells one")
	s.transport.set_type(s.transport.between(b.wh.id, b.mu.id).id, "electric")
	hud.show_link(s.transport.between(b.wh.id, b.mu.id).id)
	await t.wait(0.4)
	await button("Change to")
	await t.wait(0.4)
	expect(s.transport.between(b.wh.id, b.mu.id).type == "diesel", "too weak a vehicle: one click changes it")
	await key(KEY_ESCAPE)
	await key(KEY_L)
	await t.wait(0.4)
	expect(hud.panel is LogisticsPanel, "L opens Logistics")
	for k in 3:
		await button(["Sections", "Connections", "Vehicles"][k], hud.panel)
		await t.wait(0.3)
		await t.shot("log_%d" % k)
		expect(LogisticsPanel.tab == k and hud.panel.body.get_child_count() > 2, "page %d has content" % k)
	var sec: int = b.ms.section
	s.sections.rename(sec, "Steel Town")
	expect(s.sections.of(b.ms).name == "Steel Town", "a section has a new name")
	s.sections.move(b.ms, 0)
	expect(b.ms.section != sec, "a building moves to a new section")
	await t.wait(0.5)
	var signs := w.yard._signs.find_children("*", "Label3D", true, false).size()
	expect(signs >= 5, "%d section signs" % signs)
	await key(KEY_ESCAPE)
	var routes := s.transport.routes.size()
	s.demolish(b.sa.id)
	await t.wait(0.5)
	expect(s.transport.routes.size() == routes - 2, "a demolished building takes its connections along")


## Behind the curtain of a hatch, or inside a building?
func _inside(p: Vector3) -> bool:
	for b: Building in s.buildings.values():
		if b.distance(Geo.v2(p)) < 0.75:
			return true
	return false
