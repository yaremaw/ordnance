extends "res://tests/scenarios/flora.gd"
## Roads at the limits: sharp corners, narrow angles, crossings beside junctions. Pictures from near and far.


func add(pts: Array, kind := "asphalt") -> void:
	var l := PackedVector2Array(pts)
	var e := s.check_road(l)
	print("%-60s %s" % [pts, e if e != "" else "ok"])
	if e == "":
		s.build_road(l, kind)
		s._refresh_topology()


func run(tree: SceneTree) -> void:
	Settings.v.quality = 1
	Settings.changed.emit()
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	var tight := []
	for r: Dictionary in s.roads.values():
		if Way.tightest(r.pts) < 11.0:
			tight.append([snappedf(Way.tightest(r.pts), 0.1), r.pts[0].round()])
	print("tight roads of the demo: ", tight)
	var c: OrbitCamera = w.camera
	var o := Vector2.INF
	for x in range(-280, 100, 10):   # an empty field
		for y in range(-190, 150, 10):
			var box := Rect2(x - 40, y - 10, 170, 66)
			if not o.is_finite() and not s.buildings.values().any(func(b: Building) -> bool: return box.grow(b.half.length()).has_point(b.pos)) \
					and not s.roads.values().any(func(r: Dictionary) -> bool: return Geo.bounds(r.pts).intersects(box)) and s.zones.values().all(func(q: PackedVector2Array) -> bool: return not Geo.bounds(q).intersects(box)) \
					and Geo.road_distance(Vector2(x, y)) > 60.0 and Geo.road_distance(Vector2(x + 130, y)) > 20.0 and Geo.rail_distance(Vector2(x, y)) > 70.0:
				o = Vector2(x, y)
	if not o.is_finite():
		for b: Building in s.buildings.values().filter(func(q: Building) -> bool: return q.def_id == "chem_plant"):
			s.demolish(b.id)
		o = Vector2(-30, 165)
	print("field at ", o)
	add([o, o + Vector2(60, 0)])
	add([o + Vector2(60, 0), o + Vector2(60, 40)])        # a right angle
	add([o + Vector2(60, 40), o + Vector2(20, 20)], "slabs")       # a sharp corner
	add([o + Vector2(30, 0), o + Vector2(30, 40)], "gravel")
	add([o + Vector2(30, 0), o + Vector2(0, 12)], "gravel")   # a narrow angle
	add([o + Vector2(36, 0), o + Vector2(36, 40)], "gravel")  # beside another
	add([o + Vector2(0, 0), o + Vector2(-30, 25)], "slabs")
	add([o + Vector2(-30, 25), o + Vector2(-20, 45)], "gravel")
	add([o + Vector2(60, 40), o + Vector2(120, 40)], "slabs")
	var n := 0
	for k in 3:
		var t0 := Time.get_ticks_usec()
		w.roads.build(w)
		n = (Time.get_ticks_usec() - t0) / 1000
	print("roads are drawn in ", n, " ms, triangles ", w.roads._flat.mesh.surface_get_array_index_len(0) / 3)
	hud.visible = false
	for v: Array in [["bend_all", o + Vector2(30, 18), 85.0, 0.3, 0.8], ["bend_near", o + Vector2(52, 4), 26.0, 0.9, 0.5], ["bend_cross", o + Vector2(30, 2), 22.0, 0.2, 0.45],
			["bend_slabs", o + Vector2(75, 40), 22.0, 0.4, 0.4], ["bend_gravel", o + Vector2(30, 18), 11.0, 0.0, 0.4], ["bend_concrete", o + Vector2(90, 40), 11.0, 1.57, 0.42], ["bend_yard", Vector2(-40, 10), 45.0, 0.5, 0.5], ["bend_depot", Vector2(Geo.road_x(38) + 18, 38), 45.0, 0.5, 0.55], ["bend_drive", Vector2(-62, 12), 17.0, 0.2, 0.5], ["bend_lorry", Vector2(Geo.road_x(38) + 30, 40), 20.0, -0.4, 0.45], ["bend_plant", Vector2(-60, -10), 150.0, 0.5, 0.7]]:
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = v[3]
		c.pitch = v[4]
		await t.wait(2.5)
		await t.shot(v[0])
