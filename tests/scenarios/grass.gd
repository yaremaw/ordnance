extends "res://tests/scenarios/look.gd"
## The grass: cost at a fixed resolution (with and without), pictures from several heights, and whether any of it grows
## where it must not. Q=0..3 sets the amount, PICS=1 takes the pictures.
const SPOTS := [["g200", Vector2(-70, -50), 200.0, 0.5, 0.7], ["g120", Vector2(-40, -45), 120.0, 0.2, 0.7], ["g70", Vector2(-40, 10), 70.0, 0.9, 0.65], ["g40", Vector2(-30, -18), 40.0, 0.2, 0.55], ["g18", Vector2(-30, -18), 18.0, 0.2, 0.4], ["rim", Vector2(-40, -215), 60.0, 0.3, 0.5]]


func ms(sec := 1.5) -> float:
	for i in 20: await t.process_frame
	var l: Array[float] = []
	var a := Time.get_ticks_usec()
	var last := a
	while last - a < sec * 1000000:
		await t.process_frame
		var now := Time.get_ticks_usec()
		l.append((now - last) / 1000.0)
		last = now
	l.sort()
	return l[l.size() / 2]


## Reads every clump near the camera back and looks what it stands on.
func check() -> void:
	var g: GrassField = w.land.grass
	var bad := {"road": 0, "highway": 0, "railway": 0, "building": 0, "bay": 0, "beach": 0}
	var n := 0
	var worst := 0.0
	var pads: Array = s.transport.all_bays().map(func(y: Dictionary) -> PackedVector2Array: return s.transport.pad(y))
	for q: GrassField.Square in g._squares.values():
		var o := Vector2(q.key) * GrassField.SIDE
		var here := Rect2(o, Vector2.ONE * GrassField.SIDE).grow(2.0)
		var near_b := s.buildings.values().filter(func(b: Building) -> bool: return Geo.bounds(b.poly()).intersects(here) and b.def.cat != "range")
		var near_r := s.roads.values().filter(func(r: Dictionary) -> bool: return Geo.bounds(r.pts, 5.0).intersects(here))
		var near_p := pads.filter(func(p: PackedVector2Array) -> bool: return Geo.bounds(p).intersects(here))
		if true:
			var buf := q.buf
			for i in range(0, buf.size(), GrassField.ROW):
				var p := Vector2(buf[i + 3], buf[i + 11]) + o
				n += 1
				worst = maxf(worst, absf(buf[i + 7] + 0.03 - w.land.ground_at(p).x))
				if Geo.road_distance(p) < Geo.HIGHWAY_W: bad.highway += 1
				if Geo.rail_distance(p) < Geo.RAIL_W: bad.railway += 1
				if Geo.shore(p) < 4.0: bad.beach += 1
				for b: Building in near_b:
					if Geometry2D.is_point_in_polygon(p, b.poly()): bad.building += 1
				for r: Dictionary in near_r:
					if Geo.distance_to_line(p, r.pts) < Geo.ROAD_W: bad.road += 1
				for x: PackedVector2Array in near_p:
					if Geometry2D.is_point_in_polygon(p, x): bad.bay += 1
	print("GRASS checked %d clumps in %d squares, on forbidden ground %s, height off by at most %.3f m" % [n, g._squares.size(), bad, worst])


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	if OS.has_environment("Q"): Settings.v.grass = int(OS.get_environment("Q"))
	Settings.v.resolution = 1   # 65 %
	Settings.v.antialiasing = 4
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	Pace.set_process(false)
	Pace.calm = false
	Engine.max_fps = 0
	var g: Node3D = w.land.get("grass") if w.land.get("grass") else w.land.get("_grass")
	for v: Array in SPOTS:
		var c: OrbitCamera = w.camera
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]
		c.pitch = v[4]
		await t.wait(3.0)
		print("GRASS ", v[0], " ", g.count(c), " settled ", g.is_settled())
		if OS.has_environment("PICS"):
			print("GRASS cam ", c.global_position, " ", c.dist, " ", c.target); await t.shot(v[0])
		var with_ := 0.0
		var without := 0.0
		w.process_mode = Node.PROCESS_MODE_DISABLED
		w.camera._screen.process_mode = Node.PROCESS_MODE_ALWAYS
		var draws := 0.0
		var prims := 0.0
		var was := w.land.get("grass") == null and not g.visible
		for k in 2:
			with_ += await ms() * 0.5
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			var p := g.get_parent()
			p.remove_child(g)
			without += await ms() * 0.5
			draws -= Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prims -= Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			p.add_child(g)
		w.process_mode = Node.PROCESS_MODE_INHERIT
		print("GRASS %-5s with %.1f ms  without %.1f ms  cost %.1f  draws +%d  triangles +%dk%s" % [v[0], with_, without, with_ - without, draws / 2, prims / 2000, "  (not shown here)" if was else ""])
	print("GRASS video memory %.0f MB, memory %.0f MB" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6, Performance.get_monitor(Performance.MEMORY_STATIC) / 1e6])
	while not g._rest.is_empty() or not g._jobs.is_empty(): await t.process_frame
	check()
