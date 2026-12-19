extends "res://tests/scenarios/player.gd"
## Every building tool by mouse: turn a building by dragging, bends, pylons, curved road, proving ground. Then the camera.


func expect(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)


func drag(a: Vector2, b: Vector2, button: int, steps := 12) -> void:
	await move(a)
	await press(true, a, button)
	var last := a
	for i in steps:
		var p := a.lerp(b, (i + 1.0) / steps)
		var e := InputEventMouseMotion.new()
		e.position = p
		e.global_position = p
		e.relative = p - last
		e.screen_relative = p - last
		last = p
		Input.parse_input_event(e)
		await t.process_frame
	await press(false, b, button)


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	var cam := w.camera
	cam.target = Vector3(-100, 0, 20)
	cam.dist = 190
	cam.yaw = 0.3
	cam.pitch = 0.9
	cam.snap_now()
	await t.wait(0.3)
	# place and turn by dragging
	w.camera.left_pans = false
	hud.tools.set_mode("build", "raw_yard")
	await drag(at(Vector2(-120, 70)), at(Vector2(-100, 100)), MOUSE_BUTTON_LEFT)
	var yard := s.first_of("raw_yard")
	expect(yard != null and absf(yard.yaw - atan2(20, 30)) < 0.15, "yard placed and turned to %s" % (yard.yaw if yard else "?"))
	hud.tools.set_mode("build", "machine_shop")
	await key(KEY_R)
	await click(at(Vector2(-30, 50)))
	var shop := s.first_of("machine_shop")
	expect(shop != null, "shop placed, yaw %.2f" % (shop.yaw if shop else 0.0))
	# a connection by two clicks: road, bays and forklift come with it
	hud.tools.set_mode("link")
	await click(on(yard))
	await move(on(shop))
	await t.wait(0.4)
	expect(hud.tools._plan.get("error", "?") == "", "plan for the connection: %s" % hud.tools._plan.get("error", "none"))
	await t.shot("b_link")
	await click(on(shop))
	await t.wait(0.2)
	var link := s.transport.between(yard.id, shop.id)
	expect(not link.is_empty() and s.transport.rigs_of(link.id).size() == 1, "connected, with one vehicle")
	await click(on(yard))
	await click(on(shop))
	expect(s.transport.rigs_of(link.id).size() == 2, "the same two clicks bring one more vehicle")
	# power line over two pylons
	hud.tools.set_mode("cable")
	var pp := s._place("power_plant", Vector2(-176, -62), -0.2)
	await click(on(pp))
	for p: Vector2 in [Vector2(-128, -40), Vector2(-95, -8), Vector2(-62, 24)]:
		await click(at(p))
	await move(on(shop))
	await t.wait(0.2)
	await t.shot("b_cable")
	await click(on(shop))
	s._refresh_topology()
	expect(shop.net >= 0 and shop.net == pp.net, "power arrives, %d pylons" % s.pylons.size())
	# curved road
	hud.tools.set_mode("road")
	cam.focus(Vector3(-160, 0, 110), 170)
	await t.wait(1.0)
	await click(at(Vector2(-232, 110)))
	await click(at(Vector2(-190, 120)))
	await move(at(Vector2(-130, 150)))
	await t.wait(0.2)
	await t.shot("b_road")
	await click(at(Vector2(-130, 150)))
	await click(at(Vector2(-60, 120)))
	expect(s.roads.size() >= 3, "%d roads" % s.roads.size())
	# proving ground with five corners
	cam.focus(Vector3(80, 0, -90), 230)
	await t.wait(1.0)
	hud.tools.set_mode("zone")
	for p: Vector2 in [Vector2(40, -140), Vector2(120, -130), Vector2(150, -80), Vector2(110, -40), Vector2(45, -60)]:
		await click(at(p))
	await move(at(Vector2(41, -139)))
	await t.wait(0.2)
	await t.shot("b_zone")
	await click(at(Vector2(41, -139)))
	expect(s.zones.size() == 1, "ground of %d m2" % (Geo.area(s.zones.values()[0]) if s.zones.size() else 0))
	hud.tools.set_mode("demolish")
	var q: Vector2 = s.pylons.values()[1].pos
	cam.focus(Geo.v3(q), 150)
	await t.wait(1.0)
	await click(at(q))
	expect(s.pylons.size() == 2, "pylon removed")
	hud.tools.set_mode("")
	# camera: the ground point under the pointer must stay there
	await t.wait(0.5)
	var c := Vector2(700, 520)
	var g := cam.ground_at(c)
	var mid := cam.target
	var y0 := cam.yaw
	warp(c)
	await t.wait(0.1)
	await press(true, c, MOUSE_BUTTON_RIGHT)
	for i in 6:   # the view follows the system cursor
		warp(c + Vector2(30, 10) * (i + 1))
		await t.process_frame
		await t.process_frame
	await press(false, c, MOUSE_BUTTON_RIGHT)
	var back := t.root.get_mouse_position()
	expect(back.distance_to(c) < 3.0, "the cursor is where it was, at %s, focus %s, moved by someone else: %d" % [back, t.root.has_focus(), moved])
	await t.wait(0.5)
	expect(cam.target.distance_to(mid) < 0.01 and absf(cam.yaw - y0) > 0.2, "turning holds the middle, by %.2f rad" % (cam.yaw - y0))
	g = cam.ground_at(c)
	await drag(c, c + Vector2(200, -90), MOUSE_BUTTON_LEFT)
	await t.wait(0.5)
	expect(cam.ground_at(c + Vector2(200, -90)).distance_to(g) < 1.0, "dragging carries the ground, off by %.2f m" % cam.ground_at(c + Vector2(200, -90)).distance_to(g))
	g = cam.ground_at(c)
	for i in 5:
		await press(true, c, MOUSE_BUTTON_WHEEL_UP)
	await t.wait(1.0)
	expect(cam.ground_at(c).distance_to(g) < 1.0, "zoom goes to the pointer, off by %.2f m" % cam.ground_at(c).distance_to(g))
	await t.shot("b_end")
