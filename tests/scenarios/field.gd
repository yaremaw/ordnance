extends "res://tests/scenarios/late.gd"
## Plays on the ground by itself: walks, shoots, throws, drives. PART=foot,tank,spg,apc limits it.

var f: FieldMode


func aim_at(p: Vector3) -> void:
	f.pointer = w.camera.unproject_position(p)


func secs(x: float, each := Callable()) -> void:
	var end := Time.get_ticks_msec() + x * 1000.0
	while Time.get_ticks_msec() < end:
		if each.is_valid():
			each.call()
		await t.process_frame


func go(who: String, place := "range", along := []) -> void:
	hud.start_field(who, place, along)
	f = w.field
	f.bot = true


func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	w.land.clock = float(OS.get_environment("CLOCK")) if OS.has_environment("CLOCK") else 0.4
	var part := OS.get_environment("PART")
	if part == "" or "panel" in part:
		hud.open_panel("field")
		await t.wait(0.6)
		await t.shot("f_panel")
		hud.close_panel()
	if part == "" or "foot" in part:
		go("soldier", "range", ["tank"])
		await secs(1.5)
		print("targets ", f._targets.size(), " at ", f.trooper.position, " floor ", f.trooper.is_on_floor())
		await t.shot("f_foot_idle")
		f.zoom = 0.6
		await secs(1.0)
		for i in 4:
			await secs(0.21, func() -> void: f.walk(1, 0.3, true))
			await t.shot("f_foot_run%d" % i)
		for i in 2:
			await secs(0.5, func() -> void: f.walk(0, -1, false))
			await t.shot("f_foot_walk%d" % i)
		f.walk(0, 0)
		if "pose" in part:
			await poses()
			return
		f.view.looking = true
		for i in 4:
			var tg: Node3D = f._targets[i * 2 % f._targets.size()].body
			f.trooper.aiming = true
			await secs(0.9, func() -> void: aim_at(tg.position + Vector3(0, 1.2, 0)))
			f.trooper.trigger = true
			await secs(0.35, func() -> void: aim_at(tg.position + Vector3(0, 1.2, 0)))
			await t.shot("f_foot_fire%d" % i)
			f.trooper.trigger = false
			print("hits ", f.hits, " shots ", f.shots, " spread ", f.trooper.spread)
		f.press(KEY_C)
		await secs(0.8)
		await t.shot("f_foot_crouch")
		f.press(KEY_R)
		await secs(0.9)
		await t.shot("f_foot_reload")
		f.press(KEY_Z)
		await secs(2.2)
		await t.shot("f_foot_prone")
		f.press(KEY_X)
		f.press(KEY_G)
		await secs(0.4)
		await t.shot("f_foot_throw")
		await secs(2.75)
		await t.shot("f_foot_boom")
		f.view.looking = false
		await secs(1.0)
		f.press(KEY_ESCAPE)
		await secs(1.5)
		await t.shot("f_back")
	if "climb" in part:
		go("tank")
		await secs(1.0)
		f.seat.throttle = 1.0
		for i in 8:
			await secs(0.8)
			print("climb %.1f %.1f %.1f  v %.1f gear %d slip %.1f pitch %.0f" % [f.seat.position.x, f.seat.position.y, f.seat.position.z, f.seat.speed, f.seat.gear, f.seat.slip, rad_to_deg(asin(-f.seat.global_basis.z.y))])
		await t.shot("f_climb")
		f.press(KEY_ESCAPE)
		await secs(0.5)
	if "fx" in part:
		go("soldier", "range", ["tank"])
		f.zoom = 0.5
		f.view.visible = false
		await secs(1.0)
		var tg: Vector3 = f.trooper.position + Vector3(-4, 0, -5)
		f.press(KEY_G)
		await secs(0.5, func() -> void: aim_at(tg))
		await t.shot("x_bomb0")
		while f.fx._bombs.is_empty(): await t.process_frame
		while not f.fx._bombs.is_empty():
			tg.y = f.fx._bombs[0].get("p", f.fx._bombs[0].get("pos", Vector3.ZERO)).distance_to(Vector3(tg.x, 0, tg.z))
			await t.process_frame
		print("grenade stopped from aim ", tg.y)
		for i in 6:
			await secs([0.03, 0.08, 0.15, 0.4, 0.8, 1.5][i])
			await t.shot("x_bomb%d" % (i + 1))
		f.enter(f.rovers[0])
		await secs(2.5, func() -> void: aim_at(f.seat.position + Vector3(-14, 0, -20)))
		f.shoot_gun()
		for i in 5:
			await secs([0.02, 0.05, 0.1, 0.3, 0.7][i])
			await t.shot("x_gun%d" % i)
		f.press(KEY_ESCAPE)
		await secs(0.5)
	if "tree" in part:
		go("tank", "gate")
		await secs(1.0)
		var best := Vector2.INF
		for c: CollisionShape3D in f.arena._trunks.get_children():
			var q: Vector2 = c.get_meta("tree")[2]
			if s.building_at(q, 14.0) == null and q.distance_to(Geo.v2(f.seat.position)) < best.distance_to(Geo.v2(f.seat.position)):
				best = q
		var dir := (best - Geo.v2(f.seat.position)).normalized()
		f.seat.place(Geo.v3(best - dir * 16.0) + Vector3(0, 0.6, 0), atan2(-dir.x, -dir.y))
		f.yaw = atan2(-dir.x, -dir.y)
		await secs(1.5)
		print("tree at ", best, " tank at ", f.seat.position)
		f.seat.throttle = 1.0
		for i in 5:
			await secs([1.9, 0.5, 0.4, 0.4, 1.5][i])
			print("  v ", f.seat.speed, " left ", Geo.v2(f.seat.position).distance_to(best))
			await t.shot("t_%d" % i)
		f.seat.throttle = 0.0
		f.press(KEY_ESCAPE)
		await secs(0.5)
	if "boom" in part:
		go("soldier", "range", ["tank"])
		f.zoom = 0.6
		f.view.visible = false
		await secs(1.0)
		for k: Array in [["small", 0.35], ["big", 1.6]]:
			var at: Vector3 = f.trooper.position + Vector3(-3, 0, -5)
			at.y = 0.05
			f.fx.explode(at, k[1], null, {"from": at, "info": {}, "by": []})
			for i in 5:
				await secs([0.02, 0.06, 0.15, 0.4, 0.9][i])
				await t.shot("b_%s%d" % [k[0], i])
			await secs(2.0)
		f.trooper.trigger = false
		f.zoom = 0.45
		f.trooper.aim_at = f.trooper.position + Vector3(-9, 1.2, -14)
		f.trooper.aiming = true
		await secs(1.0)
		for i in 4:
			f.trooper.trigger = true
			for q in 90:
				await t.process_frame
				if f.fx._flashes.any(func(m: Node3D) -> bool: return m.visible): break
			await t.shot("b_rifle%d" % i)
			f.trooper.trigger = false
			await secs(0.2)
		f.press(KEY_ESCAPE)
		await secs(0.5)
	if "hq" in part:
		go("soldier", "gate", ["truck"])
		await secs(1.0)
		await t.shot("g_hq0")
		for b: Building in s.buildings.values():
			if b.def_id in ["warehouse", "small_arms", "design_bureau"]:
				f.trooper.global_position = b.at(0, -b.half.y - 2.0, 0.2) if b.def_id != "warehouse" else b.at(2, 3, 0.4)
				await secs(2.5)
				print(b.def_id, " ", f.trooper.position, " floor ", f.trooper.is_on_floor(), " peeked ", f._peeked, " open ", w._views[b.id].plant.open if w._views[b.id].plant else -1.0)
				await t.shot("g_" + b.def_id)
		f.press(KEY_ESCAPE)
		await secs(0.5)
	for v: String in ["tank", "apc", "spg", "truck"]:
		if part != "" and not v in part:
			continue
		go(v)
		await secs(1.5)
		await t.shot("f_%s_idle" % v)
		f.seat.throttle = 1.0
		await secs(2.5)
		await t.shot("f_%s_drive" % v)
		f.seat.steer = 0.8
		await secs(1.5)
		await t.shot("f_%s_turn" % v)
		print(v, " v ", f.seat.speed, " gear ", f.seat.gear, " rpm ", f.seat.rpm, " pos ", f.seat.position)
		f.seat.steer = 0.0
		f.seat.throttle = 0.0
		f.seat.brake = 1.0
		if v != "truck":
			f.view.looking = true
			var tg: Node3D = f._targets[-1].body
			await secs(6.0, func() -> void: aim_at(tg.position + Vector3(0, 0.4, 0)))
			f.shoot_gun()
			await secs(0.06)
			await t.shot("f_%s_fire" % v)
			await secs(0.3)
			await t.shot("f_%s_fire2" % v)
			await secs(1.0 if v != "spg" else 4.0)
			await t.shot("f_%s_fire3" % v)
			print("hits ", f.hits, " shots ", f.shots, " err ", f.seat.aim_error())
		f.press(KEY_ESCAPE)
		await secs(0.5)


## Close pictures of the soldier from the side.
func poses() -> void:
	hud.set_process(false)
	f.view.visible = false
	f.zoom = 0.3
	var s0 := f.trooper
	var mark := func() -> void: aim_at(s0.position + Vector3(6, 1.2, 1.0))
	for c: Array in [["stand", []], ["walk", []], ["walk2", []], ["run", []], ["run2", []], ["run3", []], ["aim", []], ["fire", []], ["crouch", [KEY_C]], ["creep", []], ["reload", [KEY_R]], ["reload2", []], ["throw", [KEY_X, KEY_G]], ["throw2", []], ["prone", [KEY_Z]], ["crawl", []]]:
		for k: int in c[1]: f.press(k)
		var n: String = c[0]
		var mv := {"walk": 1.0, "walk2": 1.0, "run": 1.0, "run2": 1.0, "run3": 1.0, "creep": 1.0, "crawl": 1.0}.get(n, 0.0) as float
		s0.aiming = n in ["aim", "fire", "crouch", "prone"]
		s0.trigger = n == "fire"
		await secs({"reload2": 0.75, "throw": 0.35, "throw2": 0.25, "prone": 1.5, "walk2": 0.4, "run2": 0.2, "run3": 0.2, "fire": 0.2}.get(n, 0.9), func() -> void:
			mark.call()
			f.walk(0, mv, n.begins_with("run"))
			s0.aiming = n in ["aim", "fire", "crouch", "prone"])
		await RenderingServer.frame_post_draw
		var im := t.root.get_texture().get_image()
		var c2 := w.camera.unproject_position(s0.rig.global_position + Vector3(0, 0.9, 0)) * float(im.get_width()) / hud.get_viewport_rect().size.x
		im.get_region(Rect2i(Vector2i(c2) - Vector2i(170, 170), Vector2i(340, 340))).save_png("%s/p_%s.png" % [t.out, n])
