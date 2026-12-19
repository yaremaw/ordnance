extends "res://tests/scenarios/grass.gd"
## The trees: cost at a fixed resolution (with and without), pictures from several heights, whether one stands where it
## must not or floats, and whether the change of models shows. Q=0..3 sets the amount, PICS=1 takes the pictures.
const PLACES := [["f330", Vector2(-20, 0), 330.0, 0.5, 0.75], ["f200", Vector2(-120, -120), 200.0, 0.5, 0.5], ["f110", Vector2(-60, -200), 110.0, 0.3, 0.45],
	["f60", Vector2(-40, -215), 60.0, 0.3, 0.4], ["f30", Vector2(-20, -212), 30.0, 0.2, 0.25], ["low", Vector2(60, 205), 45.0, 3.3, 0.2]]


func check_trees() -> void:
	var f: FloraField = w.land.flora
	var bad := {"road": 0, "highway": 0, "railway": 0, "building": 0, "water": 0}
	var n := 0
	var worst := 0.0
	var kinds := {}
	for q: FloraField.Square in f._squares.values():
		for k: int in q.bufs:
			var buf: PackedFloat32Array = q.bufs[k]
			for i in range(0, buf.size(), FloraField.ROW):
				if buf[i + 5] == 0.0:
					continue   # taken away
				var p := Vector2(buf[i + 3], buf[i + 11]) + Vector2(q.key) * FloraField.SIDE
				n += 1
				kinds[k] = kinds.get(k, 0) + 1
				worst = maxf(worst, buf[i + 7] - w.land.ground_at(p).x)
				if Geo.road_distance(p) < Geo.HIGHWAY_W + 1.0: bad.highway += 1
				if Geo.rail_distance(p) < Geo.RAIL_W + 1.0: bad.railway += 1
				if Geo.shore(p) < 10.0: bad.water += 1
				for b: Building in s.buildings.values():
					if b.def.cat != "range" and b.distance(p) < 1.0: bad.building += 1
				for r: Dictionary in s.roads.values():
					if Geo.distance_to_line(p, r.pts) < Geo.ROAD_W + 0.5: bad.road += 1
	print("FLORA checked %d, on forbidden ground %s, highest above the ground %.2f m" % [n, bad, worst])
	print("FLORA kinds ", kinds.keys().map(func(k: int) -> String: return "%s %d" % [FloraRules.KINDS[k].id, kinds[k]]))


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Settings.v.grass = int(OS.get_environment("Q")) if OS.has_environment("Q") else 2
	Settings.v.resolution = 1   # 65 %
	Settings.v.antialiasing = 4
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	var g: FloraField = w.land.flora
	var only := OS.get_environment("ONLY").split(",", false)
	for v: Array in PLACES:
		if not only.is_empty() and not v[0] in only: continue
		var c: OrbitCamera = w.camera
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]
		c.pitch = v[4]
		await t.wait(2.5)
		print("FLORA ", v[0], " ", g.count(c))
		if OS.has_environment("PICS"):
			await t.shot(v[0])
		if OS.has_environment("FAST"): continue
		var with_ := 0.0
		var without := 0.0
		w.process_mode = Node.PROCESS_MODE_DISABLED
		w.camera._screen.process_mode = Node.PROCESS_MODE_ALWAYS
		var draws := 0.0
		var prims := 0.0
		for k in 2:
			with_ += await ms(1.2) * 0.5
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			g.visible = false
			without += await ms(1.2) * 0.5
			draws -= Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prims -= Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			g.visible = true
		w.process_mode = Node.PROCESS_MODE_INHERIT
		print("FLORA %-5s with %.1f ms  without %.1f ms  cost %.1f  draws +%d  triangles +%dk" % [v[0], with_, without, with_ - without, draws / 2, prims / 2000])
	print("FLORA planted %d, video memory %.0f MB, memory %.0f MB" % [g.total, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6])
	check_trees()
