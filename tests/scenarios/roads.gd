extends "res://tests/scenarios/player.gd"
## Roads without the mouse: joining, crossing, corners, undo, old saves. Then the road tool by mouse.

var bad := 0


func expect(ok: bool, what: String) -> void:
	bad += 0 if ok else 1
	print(("ok    " if ok else "FAIL  ") + what)


func line(a: Vector2, b: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, b])


func over(sim: Sim, b: Building) -> float:
	var gap := INF
	for r: Dictionary in sim.roads.values():
		for p in Geo.resample(r.pts, 0.5):
			gap = minf(gap, b.distance(p) - Geo.ROAD_W)
	return gap


func rules() -> void:
	var z := Sim.new()
	z.new_game("standard", "x", 5, true)
	var hq := z.first_of("hq")
	expect(over(z, hq) > 2.5, "headquarters beside the road, %.1f m from the asphalt, yaw %.2f" % [over(z, hq), hq.yaw])
	expect(hq.road_link, "headquarters has a driveway")
	expect(z.roads.size() == 1 and z.net.nodes.size() == 2, "start: %d road, %d nodes" % [z.roads.size(), z.net.nodes.size()])
	# straight on from the end, at an angle: rounded, still two roads, one shared point
	var money := z.money
	expect(z.build_road(line(Vector2(-150, 52), Vector2(-80, 52))) > 0, "goes on from the end")
	z._refresh_topology()
	expect(z.roads.size() == 2 and z.net.nodes.size() == 3, "%d roads, %d nodes" % [z.roads.size(), z.net.nodes.size()])
	var sharp := 0.0
	for r: Dictionary in z.roads.values():
		sharp = maxf(sharp, 1.0 / Way.tightest(r.pts))
	expect(sharp < 1.0 / 8.0, "corner rounded, tightest radius %.1f m" % (1.0 / sharp))
	# a crossing makes four arms
	expect(z.build_road(line(Vector2(-110, 10), Vector2(-110, 100))) > 0, "crosses")
	z._refresh_topology()
	var most := 0
	for n in z.net.nodes:
		most = maxi(most, n.arms.size())
	expect(z.roads.size() == 5 and most == 4, "crossing: %d roads, up to %d arms" % [z.roads.size(), most])
	# a side road into the middle
	expect(z.build_road(line(Vector2(-110, 30), Vector2(-70, 25))) > 0, "side road")
	z._refresh_topology()
	expect(z.roads.size() == 7, "side road cuts the other one: %d" % z.roads.size())
	expect(z.check_road(line(Vector2(-105, 15), Vector2(-106, 95))) != "", "not on top of another: " + z.check_road(line(Vector2(-105, 15), Vector2(-106, 95))))
	expect(z.check_road(line(Vector2(-200, -62), Vector2(-120, -62))).begins_with("The Power Plant"), "a building stops it")
	# across the highway
	expect(z.build_road(line(Vector2(-200, 120), Vector2(-280, 120))) > 0, "across the highway")
	z._refresh_topology()
	expect(z.net.nodes.filter(func(n: Dictionary) -> bool: return n.highway).size() == 2, "joined to the highway")
	var td := z.build("truck_depot", Vector2(-85, 110), PI)
	if td:
		print("depot ", td.pos)
	var before := z.roads.duplicate(true)
	z.build_road(line(Vector2(-110, 100), Vector2(-110, 140)))
	z.undo_road(before, 0.0)
	z._refresh_topology()
	expect(z.roads.size() == before.size(), "undo")
	for n in z.net.nodes:
		for c: Dictionary in n.corners:
			for p: Vector2 in c.run:
				if not p.is_finite() or p.distance_to(n.pos) > 45.0:
					expect(false, "corner point %s of %s" % [p, n.pos])
	# buildings go beside a road
	for p: Vector2 in [Vector2(-95, 50), Vector2(-108, 80), Vector2(-165, 40), Vector2(-240, 80), Vector2(-250, 60)]:
		var s_ := z.beside_road("warehouse", p)
		if s_.is_empty():
			print("      no room for a warehouse at ", p)
			continue
		var b := Sim.probe("warehouse", s_[0], s_[1])
		expect(over(z, b) > 1.2 and Geo.road_distance(b.to_world(Vector2(0, b.half.y))) > Geo.HIGHWAY_W, "warehouse beside the road at %s: %.1f m" % [p, over(z, b)])
	# the way of the trucks has no sharp corners
	var depot := z._place("truck_depot", Vector2(-90, 78), PI)
	z._refresh_topology()
	var way := depot.highway_path
	var worst := 0.0
	for i in range(1, way.size() - 1):
		worst = maxf(worst, absf((way[i] - way[i - 1]).angle_to(way[i + 1] - way[i])))
	expect(way.size() > 10 and worst < 0.7, "trucks turn by at most %.2f per step, %d points" % [worst, way.size()])


## Hundreds of random pieces: roads may only meet at junctions, whatever is drawn.
func random_net() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4
	var z := Sim.new()
	z.new_game("standard", "x", 5, true)
	var built := 0
	var why := {}
	var slow := 0
	for i in 400:
		var a := Vector2(r.randf_range(-285, 120), r.randf_range(-130, 200))
		var b := a + Vector2.from_angle(r.randf() * TAU) * r.randf_range(15, 140)
		if r.randf() < 0.5:
			var o: Dictionary = z.roads.values()[r.randi() % z.roads.size()]
			a = o.pts[[0, -1, o.pts.size() / 2][r.randi() % 3]]
		var l := Way.bend(a, (a + b) * 0.5 + Vector2(r.randf_range(-30, 30), r.randf_range(-30, 30)), b) if r.randf() < 0.5 else line(a, b)
		var t0 := Time.get_ticks_usec()
		var p := z.plan_road(l)
		slow = maxi(slow, Time.get_ticks_usec() - t0)
		if p.error != "":
			why[p.error] = why.get(p.error, 0) + 1
		elif z.build_road(l):
			built += 1
		if i % 9 == 8 and z.roads.size() > 3:
			z.remove_road(z.roads.keys()[r.randi() % z.roads.size()])
	z._refresh_topology()
	var loose := 0
	var list := z.roads.values()
	for i in list.size():
		for k in i:
			for h: Array in Way.hits(list[i].pts, list[k].pts):
				var e := INF
				for q: Vector2 in [list[i].pts[0], list[i].pts[-1]]:
					e = minf(e, q.distance_to(h[2]))
				if e > 1.5:
					loose += 1
					print("      cross at ", h[2], " ", e)
	var short := list.filter(func(x: Dictionary) -> bool: return Geo.length(x.pts) < 1.0).size()
	var wild := 0
	for n in z.net.nodes:
		for c: Dictionary in n.corners:
			for p: Vector2 in c.run:
				wild += int(not p.is_finite() or p.distance_to(n.pos) > 45.0)
	print("      %d built, %d roads, %d junctions, slowest plan %.1f ms, refused: %s" % [built, list.size(), z.net.nodes.size(), slow / 1000.0, why])
	expect(built > 60 and loose == 0 and short == 0 and wild == 0, "random net: %d loose crossings, %d scraps, %d wild corners" % [loose, short, wild])


func old_saves() -> void:
	for f: String in ["res://assets/demo_factory.dat", "user://autosave.dat", "user://sandbox.dat"]:
		if not FileAccess.file_exists(f):
			continue
		var d: Variant = FileAccess.open(f, FileAccess.READ).get_var()
		if not (d is Dictionary):
			print("cannot read ", f)
			continue
		var z := Sim.new()
		var n: int = d.roads.size()
		var v: int = d.version
		z.from_dict(d)
		var links := 0
		for b: Building in z.buildings.values():
			links += int(b.road_link)
		print("%s v%d: roads %d -> %d, hq gap %.1f, links %d" % [f, v, n, z.roads.size(), over(z, z.first_of("hq")), links])
		expect(over(z, z.first_of("hq")) > 0.0, "headquarters off the road")


func longest() -> PackedVector2Array:
	var out := PackedVector2Array()
	for r: Dictionary in s.roads.values():
		if r.id == s.roads.keys().max():
			out = r.pts
	return out


func turn_of(l: PackedVector2Array) -> float:
	return rad_to_deg(absf(Way.dir(l, 0.5).angle_to(Way.dir(l, INF))))


## The way a player draws: shapes, guides, joining, undo, right click.
func by_mouse() -> void:
	var tool := hud.tools.road
	w.camera.left_pans = false
	hud.tools.set_mode("road")
	expect(hud._road_bar.visible and hud._help_label.text.begins_with("Click the start"), "buttons for the shapes are shown")
	RoadTool.shape = RoadTool.STRAIGHT
	RoadTool.guides = true
	await t.process_frame
	var bar := hud._road_bar.get_global_rect()
	var help := hud._help.get_global_rect()
	var dock := hud._dock_panel.get_global_rect()
	expect(Rect2(0, 0, 1600, 900).encloses(bar) and bar.end.y <= dock.position.y and bar.size.x < 700, "buttons fit: %s above %s" % [bar, dock])
	print("      help ", help)
	var lamp := Models.aabb(Models.make("lamp_post"))
	print("      lamp ", lamp, ", %d posts" % w.roads._lamps.find_children("*", "MultiMeshInstance3D", true, false)[0].multimesh.instance_count)
	var cost := 0.0
	# straight on from the end: two pieces, both straight
	await click(at(Vector2(-149, 53)))
	expect(tool.start.get("pos", Vector2.ZERO).distance_to(Vector2(-150, 52)) < 0.1, "caught the end of the road")
	var d: Vector2 = tool.start.dir
	await move(at(Vector2(-150, 52) + d.rotated(0.04) * 60.0))
	expect(tool.aim.angle == 0.0, "goes straight on: %s" % hud._cursor_label.text)
	await click(at(Vector2(-150, 52) + d.rotated(0.04) * 60.0))
	expect(s.roads.size() == 2 and turn_of(longest()) < 0.5, "a straight piece stays straight, %.1f degrees" % turn_of(longest()))
	var end: Vector2 = longest()[-1]
	var side := Vector2(d.y, -d.x)
	await move(at(end + side.rotated(0.05) * 50.0))
	expect(tool.aim.angle == 90.0, "right angle: %s" % hud._cursor_label.text)
	await click(at(end + side.rotated(0.05) * 50.0))
	var here: Vector2 = longest()[-1]
	expect(s.roads.size() == 3 and absf((here - end).normalized().dot(d)) < 0.02, "built at a right angle")
	# undo by key
	var e := InputEventKey.new()
	e.physical_keycode = KEY_Z
	e.keycode = KEY_Z
	e.ctrl_pressed = true
	e.pressed = true
	e.device = 7
	Input.parse_input_event(e)
	await t.process_frame
	await t.process_frame
	expect(s.roads.size() == 2 and not tool.busy(), "Ctrl+Z takes the last piece back")
	# a side road: starts on the middle of a road, at a right angle
	var mid := Way.at(s.roads[s.roads.keys().max()].pts, 30.0)
	await click(at(mid + side * 1.5))
	await move(at(mid + side.rotated(-0.04) * 40.0))
	expect(tool.aim.angle == 90.0, "square out of the side: %s" % hud._cursor_label.text)
	await click(at(mid + side.rotated(-0.04) * 40.0))
	expect(s.roads.size() == 4, "the road was cut at the junction, %d roads" % s.roads.size())
	await move(at(mid))
	await press(true, at(mid), MOUSE_BUTTON_RIGHT)
	await press(false, at(mid), MOUSE_BUTTON_RIGHT)
	await t.wait(0.4)
	expect(hud.tools.mode == "road" and not tool.busy(), "right click ends this road, the tool stays")
	# a curve with three clicks
	w.camera.focus(Vector3(-140, 0, 130), 190)
	await t.wait(1.0)
	await key(KEY_C)
	expect(RoadTool.shape == RoadTool.CURVE and hud._help_label.text.contains("bends"), "C changes the shape")
	await click(at(Vector2(-150, 110)))
	await click(at(Vector2(-110, 110)))
	expect(tool.bend.is_finite(), "the bend is set")
	await move(at(Vector2(-110, 149)))
	expect(tool.plan.error == "" and tool.aim.angle == 90.0, "curve: %s %s" % [tool.plan.error, hud._cursor_label.text])
	await click(at(Vector2(-110, 149)))
	var c := longest()
	expect(absf(turn_of(c) - 90.0) < 4.0 and Way.tightest(c) > 20.0, "a smooth quarter turn, radius %.0f m" % Way.tightest(c))
	hud.tools.road.back()
	# flowing: the second piece leaves in the direction of the first
	await key(KEY_C)
	w.camera.focus(Vector3(-110, 0, 170), 190)
	await t.wait(1.0)
	await click(at(c[-1]))
	await move(at(Vector2(-85, 185)))
	var bow: PackedVector2Array = tool.plan.line
	expect(tool.plan.error == "" and absf(Way.dir(bow, 0.5).angle_to(Way.dir(c, INF))) < 0.06, "flows on from the curve")
	hud.tools.road.back()
	w.camera.focus(Vector3(-140, 0, 130), 190)
	await t.wait(1.0)
	# connecting two roads: the last click lands on the other road
	await key(KEY_C)
	expect(RoadTool.shape == RoadTool.STRAIGHT, "back to straight")
	await click(at(Vector2(-150, 110)))
	await click(at(Vector2(-232, 112)))
	expect(not tool.busy() and Geo.road_distance(longest()[-1]) < 0.5, "joined to the highway, finished there")
	s._refresh_topology()
	var links := 0
	for n in s.net.nodes:
		links += int(n.highway)
	expect(links == 2, "two junctions on the highway")
	# dragging works as well
	var k := s.roads.size()
	await move(at(Vector2(-60, 120)))
	await press(true, at(Vector2(-60, 120)))
	await move(at(Vector2(-20, 120)))
	await press(false, at(Vector2(-20, 120)))
	expect(s.roads.size() == k + 1, "drawn by dragging")
	# what it costs to follow the mouse
	var worst := 0
	var sum := 0
	for i in 60:
		hud.tools.mouse = at(Vector2(-60 + i, 60 + i))
		var t0 := Time.get_ticks_usec()
		hud.tools._refresh(true)
		var used := Time.get_ticks_usec() - t0
		worst = maxi(worst, used)
		sum += used
	print("preview %.1f ms, at most %.1f ms" % [sum / 60000.0, worst / 1000.0])
	hud.tools.set_mode("")
	expect(not hud._road_bar.visible, "buttons gone")


func run(tree: SceneTree) -> void:
	rules()
	random_net()
	old_saves()
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	w.camera.target = Vector3(-120, 0, 70)
	w.camera.dist = 170
	w.camera.yaw = 0.2
	w.camera.pitch = 1.0
	w.camera.snap_now()
	await t.wait(0.3)
	await by_mouse()
	w.camera.focus(Vector3(-150, 0, 40), 170)
	await t.wait(1.0)
	# the first building of the player: in the middle of a road it stands beside it
	hud.tools.set_mode("build", "machine_shop")
	var on_road: Vector2 = s.roads[s.roads.keys()[0]].pts[14]
	await click(at(on_road))
	var shop := s.first_of("machine_shop")
	expect(shop != null and over(s, shop) > 1.0, "building clicked onto a road stands beside it: %.1f m" % (over(s, shop) if shop else -1.0))
	print("%d problems" % bad)
