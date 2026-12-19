extends "res://tests/scenarios/flora.gd"
## The ground and what lies on it: pictures of yards, road edges, the floor of the woods, and the cost of the clutter.
const GROUND_VIEWS := [["yard1", "foundry", 34.0, 2.6, 0.5], ["yard2", "machine_shop", 45.0, 0.6, 0.6], ["yard3", "chem_plant", 60.0, 1.2, 0.7], ["road", "", 30.0, 0.4, 0.5], ["wood", "", 30.0, 0.6, 0.6], ["near1", "foundry", 16.0, 2.2, 0.45], ["near2", "machine_shop", 16.0, 0.9, 0.5], ["fence", "", 24.0, 0.3, 0.5], ["mud", "", 20.0, 0.3, 0.7], ["high", "foundry", 170.0, 0.5, 0.8]]


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.grass = int(OS.get_environment("Q")) if OS.has_environment("Q") else 2
	Settings.v.resolution = 4 if OS.has_environment("PICS") else 1
	Settings.v.antialiasing = 4
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	var g: ClutterField = w.land.clutter
	for v: Array in GROUND_VIEWS:
		var c: OrbitCamera = w.camera
		var p := Vector2(-62, -20) if v[0] == "road" else Vector2(-30, -275)
		for b: Building in s.buildings.values():
			if b.def_id == v[1]:
				p = b.to_world(Vector2(-b.half.x - 3.0, 0)) if v[2] < 100 else b.pos
				break
		if v[0] == "road":
			for r: Dictionary in s.roads.values():
				p = r.pts[r.pts.size() / 2]
		if v[0] == "wood":
			var best := 0.0
			for x in range(-380, -310, 6):
				for y in range(-200, 200, 6):
					var a := 0.0
					for i in 9:
						a += g._above(Vector2(x + (i % 3) * 8 - 8, y + i / 3 * 8 - 8))
					if a > best:
						best = a
						p = Vector2(x, y)
		if v[0] in ["fence", "mud"]:
			var most := 0
			for q: ClutterField.Square in g._squares.values():
				for th: ClutterField.Thing in q.things:
					if not th.ours: continue
					var n := q.things.filter(func(o: ClutterField.Thing) -> bool: return o.p.distance_to(th.p) < 9.0).size()
					if v[0] == "fence" and n > most:
						most = n
						p = th.p
			if v[0] == "mud":
				for b: Building in s.buildings.values():
					for i in 12:
						var q := b.to_world(Vector2(b.half.x + 2.5, lerpf(-b.half.y, b.half.y, i / 11.0)))
						var im := g.land.grass
						var n2 := im._noise[GrassField.Job._n(q.x * 0.0231 + 0.37, q.y * 0.0231 + 0.37) + 1] * 0.6 + im._noise[GrassField.Job._n(q.x * 0.0037, q.y * 0.0037) + 1] * 0.45
						if n2 > most and s.road_gap(q) > 4.0:
							most = int(n2)
							p = q
		c.focus(Vector3(p.x, 0, p.y), v[2])
		c.yaw = v[3]
		c.pitch = v[4]
		await t.wait(3.0)
		print("GROUND ", v[0], " squares and things ", g.count())
		if OS.has_environment("PICS"):
			await t.shot(v[0])
			continue
		w.process_mode = Node.PROCESS_MODE_DISABLED
		w.camera._screen.process_mode = Node.PROCESS_MODE_ALWAYS
		var a := 0.0
		var b := 0.0
		for k in 2:
			a += await ms(1.2) * 0.5
			g.visible = false
			b += await ms(1.2) * 0.5
			g.visible = true
		w.process_mode = Node.PROCESS_MODE_INHERIT
		print("GROUND %-6s with %.1f ms, without clutter %.1f ms" % [v[0], a, b])
	var kinds := {}
	var bad := 0
	for q: ClutterField.Square in g._squares.values():
		for th: ClutterField.Thing in q.yard:
			kinds[th.kind] = kinds.get(th.kind, 0) + 1
			if s.road_gap(th.p) < th.wide or s.buildings.values().any(func(b: Building) -> bool: return b.distance(th.p) < 0.2):
				bad += 1
	print("GROUND beside buildings %s, on a road or in a wall %d" % [kinds, bad])
	print("GROUND video memory %.0f MB" % (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6))
