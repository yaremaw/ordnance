extends "res://tests/scenarios/player.gd"
## A new player's first steps with a real mouse and keyboard, then a walk in the field and a ride in a truck.


func expect(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)


func hold(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.device = 7
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)
	await t.process_frame


func run(tree: SceneTree) -> void:
	Game.start_new("standard", "Ordnance Works")
	await enter(tree)
	await t.shot("y_intro")
	await button("Start work")
	await t.wait(0.6)
	s.next_event = 999.0
	w.camera.focus(Vector3(-70, 0, -20), 210)
	w.camera.pitch = 0.95
	await t.wait(1.2)
	var yard := await place("Raw Materials", "Production", Vector2(-105, -50))
	var shop := await place("Machine Shop", "Production", Vector2(-45, -55))
	var arms := await place("Small Arms", "Production", Vector2(15, -45))
	await key(KEY_ESCAPE)
	expect(yard.def_id == "raw_yard" and shop.def_id == "machine_shop" and arms.def_id == "small_arms", "three buildings placed")
	await key(KEY_2)
	await click(on(yard)); await click(on(shop))
	await click(on(shop)); await click(on(arms))
	expect(s.transport.routes.size() == 2, "%d connections" % s.transport.routes.size())
	await key(KEY_ESCAPE)
	await key(KEY_3)
	var pp := s._place("power_plant", Vector2(-176, -62), -0.2)
	print("power plant at ", pp.pos, " foreign mouse moves ", moved)
	var from := pp
	for b: Building in [yard, shop, arms]:
		await click(on(from))
		var n := ceili(from.pos.distance_to(b.pos) / 30.0)
		for i in range(1, n):
			var q := from.pos.lerp(b.pos, float(i) / n)
			if s.building_at(q, 2.0) == null:
				await click(at(q))
		await click(on(b))
		await key(KEY_ESCAPE)
		await key(KEY_3)
		print("  to ", b.def_id, ": ", s.pylons.size(), " pylons ", s.cables.size(), " cables")
		from = b
	await key(KEY_ESCAPE)
	await t.wait(0.5)
	expect(arms.net >= 0 and arms.net == pp.net and yard.net == pp.net and shop.net == pp.net, "power everywhere, %d pylons" % s.pylons.size())
	await t.shot("y_built")
	print("foreign mouse moves ", moved, " focus ", t.root.has_focus(), " fps ", Engine.get_frames_per_second())
	await click(on(shop))
	await t.wait(0.6)
	await t.shot("y_shop")
	await key(KEY_ESCAPE)
	Game.set_speed(3)
	var t0 := Time.get_ticks_msec()
	while not s.directive_ready and Time.get_ticks_msec() - t0 < 90000: await t.process_frame
	expect(s.directive_ready, "first directive, day %.1f" % s.day)
	await t.wait(0.6)
	await t.shot("y_done")
	await button("Accept")
	await t.wait(0.5)
	Game.set_speed(1)
	for p in [["contracts", KEY_7], ["designs", KEY_8], ["workers", KEY_9]]:
		await key(p[1])
		await t.wait(0.5)
		await t.shot("y_" + p[0])
	await key(KEY_ESCAPE)
	# ------------------------------------------------------------- the field
	await button("Field test")
	await t.wait(0.5)
	await button("Rifleman", hud.panel)
	await t.wait(0.3)
	await button("Ural-4320 Truck", hud.panel)
	await button("Go to the field", hud.panel)
	await t.wait(1.5)
	var f: FieldMode = w.field
	expect(f != null and not f.bot, "in the field")
	if f == null: return
	print("window has focus ", t.root.has_focus())
	var p0 := f.trooper.position
	await hold(KEY_W, true)
	await hold(KEY_SHIFT, true)
	await t.wait(2.0)
	await hold(KEY_SHIFT, false)
	await hold(KEY_W, false)
	expect(f.trooper.position.distance_to(p0) > 4.0, "ran %.1f m" % f.trooper.position.distance_to(p0))
	# aiming: the view reaches towards the sight and the sight stays free
	var yaw0 := f.yaw
	warp(Vector2(800, 150))
	await press(true, Vector2(800, 150), MOUSE_BUTTON_RIGHT)
	await t.wait(1.2)
	warp(Vector2(900, 120))
	await t.wait(0.6)
	var far := f.trooper.position.distance_to(f.aim)
	expect(f.view.looking and f._lead.length() > 6.0 and f.pointer.distance_to(Vector2(900, 120)) < 2.0 and f.yaw == yaw0, "aims %.0f m away, the view leads by %.0f m" % [far, f._lead.length()])
	await press(false, Vector2(900, 120), MOUSE_BUTTON_RIGHT)
	await t.wait(0.8)
	expect(not f.view.looking and f._lead.length() < 5.0, "the view comes back")
	var c0 := Vector2(700, 400)
	warp(c0)
	await t.wait(0.2)
	await press(true, c0, MOUSE_BUTTON_MIDDLE)
	await t.wait(0.1)
	for i in 6:
		warp(c0 + Vector2(25, 0) * (i + 1))
		await t.wait(0.05)
	await press(false, c0, MOUSE_BUTTON_MIDDLE)
	await t.wait(0.2)
	expect(absf(f.yaw - yaw0) > 0.2 and f.pointer.distance_to(c0) < 3.0, "middle button turns by %.2f rad, the sight stays" % (f.yaw - yaw0))
	var p1 := f.pointer
	var e := InputEventMouseMotion.new()
	e.device = 7
	e.relative = Vector2(120, 30)
	warp(p1 + e.relative)
	await t.wait(0.4)
	expect(f.pointer.distance_to(p1 + e.relative) < 2.0, "the sight follows the mouse, focus %s, off %.0f" % [t.root.has_focus(), f.pointer.distance_to(p1 + e.relative)])
	var r0 := f.trooper.ammo
	await press(true, Vector2(1000, 260))
	await t.wait(0.8)
	await t.shot("y_fire")
	await press(false, Vector2(1000, 260))
	expect(f.trooper.ammo < r0, "fired %d rounds" % (r0 - f.trooper.ammo))
	await key(KEY_C)
	expect(f.trooper.stance == Trooper.CROUCH, "crouches")
	await key(KEY_C)
	await key(KEY_R)
	await t.wait(3.5)
	expect(f.trooper.ammo == r0, "reloaded")
	var truck: Rover = f.rovers[0] if f.rovers.size() else null
	expect(truck != null, "a vehicle waits")
	if truck:
		f.trooper.global_position = truck.global_position + truck.global_basis.x * 3.0 + Vector3(0, 0.3, 0)
		await t.wait(0.5)
		await key(KEY_F)
		expect(f.seat == truck, "got in")
		var q0 := truck.position
		await hold(KEY_W, true)
		await t.wait(4.0)
		await t.shot("y_drive")
		expect(truck.position.distance_to(q0) > 5.0, "drove %.1f m at %.0f km/h" % [truck.position.distance_to(q0), truck.speed * 3.6])
		await hold(KEY_W, false)
		await hold(KEY_SPACE, true)
		await t.wait(2.0)
		expect(absf(truck.speed) < 1.0, "braked")
		await hold(KEY_SPACE, false)
		await key(KEY_F)
		expect(f.seat == null, "got out")
	await t.wait(0.5)
	var out := Vector2.ZERO
	for b: Button in t.root.find_children("*", "Button", true, false):
		if b.text == "Leave field":
			out = b.get_global_rect().get_center()
	warp(out)
	await t.wait(0.3)
	await press(true, out)
	await press(false, out)
	await t.wait(0.8)
	expect(w.field == null and hud.is_visible_in_tree(), "back at the factory")
	# ------------------------------------------------------------ save and load
	var n := s.buildings.size()
	var saved: bool = Game.save_game()
	var loaded: bool = Game.load_game()
	expect(saved and loaded and Game.sim.buildings.size() == n, "saved %s and loaded %s, %d of %d buildings" % [saved, loaded, Game.sim.buildings.size(), n])
	await t.shot("y_end")
	print("buildings ", n)
