extends Node
## Tries the tank on the proving ground and checks what it does. ONLY=wall,drop limits it. FULL=1 takes the whole tank
## with its gun instead of the bare chassis.

var t: SceneTree
var g: ProvingGround
var r: Rover
var bad := 0


func say(name_: String, ok: bool, what: String) -> void:
	bad += int(not ok)
	print("%s  %-10s %s" % ["ok  " if ok else "FAIL", name_, what])


func steps(n: int, each := Callable()) -> void:
	for i in n:
		if each.is_valid():
			each.call()
		await t.physics_frame


func put(at: Vector3, yaw: float) -> void:
	r.throttle = 0.0
	r.steer = 0.0
	r.brake = 1.0
	r.place(at, yaw)
	g.aim = at + Vector3(-sin(yaw), 0, -cos(yaw)) * 80.0 + Vector3(0, 1.8, 0)
	await steps(90)
	r.brake = 0.0


## How far links and wheels reach into what lies below them, seen from above. Positive = into the ground.
func sunk() -> Array:
	var space := g.get_world_3d().direct_space_state
	var xf := r.model.global_transform
	var deep := [-9.0, -9.0, "", 0.0]
	var q := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ONE, 1, [r.get_rid()])
	for side in 2:
		var b: PackedFloat32Array = r._buf[side]
		for i in r._links[side]:
			var o: int = i * 12
			var at := Vector3(b[o + 3], b[o + 7], b[o + 11])
			if at.y > 0.6 or b[o + 5] < 0.3:   # only the lower run
				continue
			var up := Vector3(0, b[o + 5], b[o + 9])
			var along := Vector3(0, b[o + 6], b[o + 10])
			for e: Vector2 in [Vector2(-0.2, -0.055), Vector2(0.2, -0.055), Vector2(-0.2, 0.055), Vector2(0.2, 0.055)]:
				var p := at + Vector3(e.x, 0, 0) + along * e.y - up * 0.036
				q.from = xf * Vector3(p.x, 1.0, p.z)
				q.to = xf * Vector3(p.x, -0.5, p.z)
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					var d := (1.0 - q.from.distance_to(hit.position)) - p.y
					for way: float in [-0.5, 0.5]:   # beside an upright face the way out is sideways
						q.from = xf * (p + Vector3(0, 0, way))
						q.to = xf * p
						var face := space.intersect_ray(q)
						var free := PhysicsPointQueryParameters3D.new()
						free.position = q.from
						free.collision_mask = 1
						if d > 0.0 and space.intersect_point(free, 1).is_empty():
							d = minf(d, 0.5 - q.from.distance_to(face.position)) if not face.is_empty() else 0.0
					if d > deep[0]:
						deep[0] = d
						deep[2] = "link at %s" % p
		for i in r._links[side]:   # no gap between two links
			var o: int = i * 12
			var n: int = (i + 1) % r._links[side] * 12
			var half := 0.0685
			var a := Vector2(b[o + 11], b[o + 7]) + Vector2(b[o + 10], b[o + 6]) * half
			var c := Vector2(b[n + 11], b[n + 7]) - Vector2(b[n + 10], b[n + 6]) * half
			deep[3] = maxf(deep[3], a.distance_to(c))
	for w: Dictionary in r.wheels:
		if w.cog: continue
		for k in 9:
			var a := (k - 4) * 0.3
			var p: Vector3 = w.n.position + Vector3(0, -cos(a), sin(a)) * 0.405
			q.from = xf * Vector3(p.x, 1.0, p.z)
			q.to = xf * Vector3(p.x, -0.5, p.z)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				deep[1] = maxf(deep[1], (1.0 - q.from.distance_to(hit.position)) - p.y)
	return deep


func tilt() -> float:
	return rad_to_deg(acos(clampf(r.global_basis.y.y, -1, 1)))


func want(id: String) -> bool:
	var only := OS.get_environment("ONLY")
	return only == "" or id in only.split(",")


func run(tree: SceneTree) -> void:
	t = tree
	ProvingGround.full = OS.get_environment("FULL") != ""
	t.change_scene_to_file("res://scenes/menu.tscn")
	while t.current_scene == null:
		await t.process_frame
	await t.process_frame
	for b: Button in t.current_scene.find_children("*", "Button", true, false):
		if b.text == "Proving ground":
			b.pressed.emit()
	while not t.current_scene is ProvingGround:
		await t.process_frame
	await t.process_frame
	g = t.current_scene
	g.bot = true
	var full := ProvingGround.full
	r = g.tank
	var east := -PI / 2
	await steps(120)
	if not full:
		var dark := r.find_children("*", "GeometryInstance3D", true, false).filter(func(n: GeometryInstance3D) -> bool: return n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		say("shadows", dark.is_empty(), "%d parts of the tank cast one" % dark.size())
	if not full and want("body"):
		var c := g.inside
		var solid := func() -> int: return r._shell_shapes.filter(func(x: CollisionShape3D) -> bool: return not x.disabled).size()
		var seen := []
		for i in 4:
			seen.append([c.look, r.shell.visible, c._glass.visible, c._parts["out_1"].visible, c._parts["wheel_l0"].visible, solid.call()])
			g.press(KEY_H)
			await steps(10)
		g.press(KEY_H)
		g.press(KEY_H)
		await steps(10)
		say("body", seen == [[0, true, false, false, true, 4], [1, false, true, true, true, 0], [2, false, false, true, true, 0], [0, true, false, false, true, 4]] and c.look == 0, str(seen))
		say("no gunner", not r.fire() and absf(r._gun_yaw) < 0.001 and absf(r._gun_pitch) < 0.02, "gun at %.3f, %.3f" % [r._gun_yaw, r._gun_pitch])
		# beside the wall the gun may not be put into it
		await put(Vector3(-17.2, 0.05, 24), east)
		for i in 3:
			g.press(KEY_H)
			await steps(30)
		var at := r.global_position
		await steps(120)
		say("gun in wall", r.global_position.distance_to(at) < 0.05 and r.linear_velocity.length() < 0.1, "moved %.3f m, gun collides %s" % [r.global_position.distance_to(at), not r._gun_shape.disabled])
		await put(ProvingGround.START, east)
	if want("rest"):
		var at := r.global_position
		var move := 0.0
		r.brake = 1.0
		for i in 240:
			await t.physics_frame
			move = maxf(move, r.linear_velocity.length())
		say("rest", r.global_position.distance_to(at) < 0.02 and move < 0.05, "moved %.3f m, fastest %.3f m/s, height %.3f, tilt %.2f" % [r.global_position.distance_to(at), move, r.global_position.y, tilt()])
	if want("speed"):
		await put(Vector3(-48, 0.05, 60), east)
		r.throttle = 1.0
		var n := 0
		var to32 := 0.0
		while n < 60 * 30:
			await t.physics_frame
			n += 1
			if to32 == 0.0 and r.speed > 32.0 / 3.6:
				to32 = n / 60.0
		var top := r.speed * 3.6
		var drift := absf(r.global_position.z - 60.0)
		r.throttle = 0.0
		r.brake = 1.0
		var from := r.global_position
		while r.speed > 0.1 and n < 60 * 50:
			await t.physics_frame
			n += 1
		say("speed", top > 44 and top < 58 and to32 > 5 and to32 < 16, "top %.0f km/h, 0-32 in %.1f s, drift %.2f m" % [top, to32, drift])
		var long := r.global_position.distance_to(from)
		say("brakes", long > 8 and long < 30, "stops in %.1f m, tilt %.1f" % [long, tilt()])
		await put(Vector3(-48, 0.05, 60), east)
		r.throttle = -1.0
		await steps(420)
		say("reverse", r.speed < -1.5, "%.1f km/h" % (r.speed * 3.6))
	if want("turn"):
		await put(Vector3(-48, 0.05, 60), east)
		var at := r.global_position
		r.steer = 1.0
		await steps(120)
		var w := rad_to_deg(r.angular_velocity.y)
		await steps(240)
		say("turn", absf(w) > 18 and absf(w) < 60, "%.0f degrees a second on the spot, wandered %.2f m" % [w, Geo.v2(r.global_position).distance_to(Geo.v2(at))])
		r.steer = 0.0
		r.brake = 1.0
		await steps(90)
		say("stops turn", absf(r.angular_velocity.y) < 0.02, "%.3f rad/s left" % r.angular_velocity.y)
	if want("course"):
		await put(ProvingGround.START, east)
		var path := PackedVector3Array([Vector3(-30, 0, 0), Vector3(0, 0, 0), Vector3(40, 0, 0)])
		var ix := [0]
		var n := 0
		var worst := 0.0
		var deep := 9.0
		while n < 60 * 45 and not r.follow(path, ix, 6.0):
			await t.physics_frame
			n += 1
			worst = maxf(worst, tilt())
			deep = minf(deep, r.global_position.y)
		say("course", r.global_position.x > 35 and worst < 35, "%.1f s, worst tilt %.1f, lowest %.2f" % [n / 60.0, worst, deep])
	if want("tracks"):
		for x: Array in [["flat", Vector3(-48, 0.05, 60), 0.5, 0.0, 240], ["spin", Vector3(-48, 0.05, 60), 0.0, 1.0, 240], ["course", ProvingGround.START, 0.4, 0.0, 1500], ["aslant", Vector3(-27, 0.05, -2.0), 0.35, 0.06, 500],
				["step 0.4", Vector3(-29, 0.05, -22), 0.5, 0.0, 420], ["step 0.8", Vector3(15, 0.05, -22), 1.0, 0.0, 420], ["hill", Vector3(8, 0.05, 24), 0.8, 0.0, 600], ["slope", Vector3(-6, 2.2, 42.5), 0.4, 0.0, 300]]:
			await put(x[1], east)
			r.throttle = x[2]
			r.steer = x[3]
			var sum := [0, 0, 0]
			var most := [-9.0, -9.0, "", 0.0]
			for i: int in x[4]:
				await t.process_frame
				var d := sunk()
				if d[0] > most[0]:
					most[0] = d[0]
					most[2] = "%s, tank at %s" % [d[2], r.global_position]
				most[1] = maxf(most[1], d[1])
				most[3] = maxf(most[3], d[3])
				sum[0] += 1
				sum[1] += int(d[0] > 0.02)
				sum[2] += int(d[1] > 0.02)
			say("tracks", most[0] < 0.06 and most[3] < 0.004 and sum[1] < sum[0] * 0.04, "%-8s links %.3f m in the ground at most, wheels %.3f, more than 2 cm in %d and %d of %d pictures, gap %.4f (%s)" % [x[0], most[0], most[1], sum[1], sum[2], sum[0], most[3], most[2]])
	if not full and want("gears"):
		var inside: Chassis = g.inside
		await put(Vector3(-48, 0.05, 60), east)
		var off := 0.0
		var seen := {}
		var rub := 0.0
		for i in 1500:
			r.throttle = 1.0 if i < 1100 else -1.0
			r.steer = 0.4 if i % 400 > 300 else 0.0
			await t.process_frame
			seen[r.gear] = true
			var a := func(id: String) -> float: return inside._parts[id].rotation.x
			for k: int in Chassis.PAIRS:
				var p: Array = Chassis.PAIRS[k]
				var m: float = a.call("in_" + p[0]) * p[1] + a.call("out_" + p[0]) * p[2] * (1.0 if k > 0 else -1.0)
				off = maxf(off, absf(wrapf(m, -PI, PI)))
			for n: String in ["l", "r"]:
				off = maxf(off, absf(wrapf(a.call("half_" + n) * 27 + a.call("final_" + n) * 45, -PI, PI)))
				off = maxf(off, absf(wrapf(a.call("final_" + n) - a.call("cog_%s0" % n), -PI, PI)))
			for side in 2:   # a tooth stands in the middle of the link at the rearmost point
				var b: PackedFloat32Array = r._buf[side]
				var near := 9.0
				for q in r._links[side]:
					var p := Vector2(b[q * 12 + 11] - 2.76, b[q * 12 + 7] - 0.70)
					if p.x > 0.2:
						near = minf(near, absf(wrapf((p.angle() + r.sprocket_angle(side)) * Rover.TEETH - PI * Rover.TEETH, -PI, PI)) / TAU)
				rub = maxf(rub, near)
		say("gears", off < 0.02 and seen.size() >= 6 and rub < 0.1, "teeth out of step by %.4f rad at most, gears used %s, sprocket off by %.3f links" % [off, seen.keys(), rub])
	if want("steps"):
		for i in 3:
			var x := -20 + i * 22.0
			await put(Vector3(x - 9, 0.05, -22), east)
			r.throttle = [0.6, 0.6, 1.0][i]
			var n := 0
			var high := 0.0
			while r.global_position.x < x + 9 and n < 60 * 14:
				await t.physics_frame
				n += 1
				high = maxf(high, r.global_position.y)
			say("step", r.global_position.x >= x + 9, "%.1f m in %.1f s, highest %.2f" % [[0.4, 0.6, 0.8][i], n / 60.0, high])
	if want("hill"):
		await put(Vector3(8, 0.05, 24), east)
		r.throttle = 1.0
		var n := 0
		while r.global_position.x < 20 and n < 60 * 20:
			await t.physics_frame
			n += 1
		say("climb", r.global_position.x >= 20, "30 degrees, at x %.1f after %.1f s, %.1f km/h" % [r.global_position.x, n / 60.0, r.speed * 3.6])
		r.throttle = 0.0
		r.brake = 1.0
		await steps(120)
		var at := r.global_position
		await steps(300)
		say("park", r.global_position.distance_to(at) < 0.06, "on %.0f degrees it slides %.3f m in 5 s" % [tilt(), r.global_position.distance_to(at)])
		await put(Vector3(-6, 2.2, 42.5), east)
		await steps(120)
		at = r.global_position
		r.brake = 1.0
		await steps(240)
		say("side", r.global_position.distance_to(at) < 0.08 and tilt() > 15, "across %.0f degrees it slides %.3f m" % [tilt(), r.global_position.distance_to(at)])
	if want("wall"):
		await put(Vector3(-48, 0.05, 24), east)
		g.aim = Vector3(-48, 3, 24 - 60)   # gun to the side
		await steps(160)
		r.throttle = 1.0
		var hard := [0.0]
		r.bumped.connect(func(h: float, _at: Vector3) -> void: hard[0] = maxf(hard[0], h))
		var far := -99.0
		var worst := 0.0
		for i in 60 * 8:
			await t.physics_frame
			far = maxf(far, r.global_position.x)
			worst = maxf(worst, tilt())
		say("wall", far + 3.0 < -12.5 + 0.35 and worst < 20 and hard[0] > 0.5, "nose %.2f m before the wall, knock %.1f m/s, tilt %.1f" % [-12.5 - far - 3.0, hard[0], worst])
	if full and want("gun"):
		await put(Vector3(-19, 0.05, 24), PI)   # beside the wall, the gun along it
		await steps(60)
		g.aim = Vector3(0, 1.8, 24)
		await steps(420)
		var tip := r.muzzle().origin
		var q := PhysicsRayQueryParameters3D.create(r.global_position + Vector3(0, 1.8, 0), tip, 1, [r.get_rid()])
		var through := not g.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		say("gun", not through or tip.y > 2.6, "tip at x %.2f y %.2f, wall at -12.5, hull moved %.2f, tilt %.1f" % [tip.x, tip.y, Geo.v2(r.global_position).distance_to(Vector2(-19, 24)), tilt()])
	if want("crates"):
		g.restart()
		await steps(30)
		var old := []
		for c in g._crates: old.append(c.global_position)
		await put(Vector3(-8, 0.05, 24), east)
		var still := 0.0
		for i in old.size(): still = maxf(still, old[i].distance_to(g._crates[i].global_position))
		r.throttle = 0.8
		var worst := 0.0
		var fast := 0.0
		for i in 60 * 5:
			await t.physics_frame
			worst = maxf(worst, tilt())
			for c in g._crates: fast = maxf(fast, c.linear_velocity.length())
		var moved := 0
		for i in old.size(): moved += int(old[i].distance_to(g._crates[i].global_position) > 0.5)
		say("crates", moved >= 3 and worst < 30 and fast < 14 and r.global_position.x > 2, "%d of 6 pushed, stood still %.3f, fastest %.1f m/s, tank tilt %.1f, at x %.1f" % [moved, still, fast, worst, r.global_position.x])
	if want("drop"):
		r.throttle = 0.0
		r.steer = 0.0
		r.place(Vector3(-48, 1.8, 60), east)
		var low := 9.0
		var high := 0.0
		for i in 240:
			await t.physics_frame
			low = minf(low, r.global_position.y)
			if i > 60: high = maxf(high, r.global_position.y)
		say("drop", low > -0.35 and high < 0.5 and absf(r.linear_velocity.y) < 0.05, "from 1.8 m: lowest %.2f, rebound %.2f, left %.3f m/s" % [low, high, r.linear_velocity.y])
	if full and want("fire"):
		await put(ProvingGround.START, east)
		r.place(Vector3(50, 0.05, 0), east)
		await steps(60)
		r.brake = 1.0
		g.shots = 0
		g.hits = 0
		for i in g._targets.size():
			g.aim = g._targets[i].body.position + Vector3(0, 1.25, 0)
			await steps(330)
			g.shoot()
			await steps(80)
		say("fire", g.hits >= g._targets.size() - 1, "%d hits with %d shots" % [g.hits, g.shots])
	if want("view"):
		await put(Vector3(-48, 0.05, 60), east)
		var c := g.camera
		r.throttle = 1.0
		var most := 0.0
		for i in 240:
			await t.process_frame
			most = maxf(most, Geo.v2(c._t).distance_to(Geo.v2(r.model.global_position)))
		say("view", most < 0.05 and c.global_position.y > 1.0, "camera off by %.3f m at most, %.1f m away" % [most, c.global_position.distance_to(r.global_position)])
		for k: int in [KEY_V, KEY_C, KEY_T, KEY_H, KEY_H, KEY_H, KEY_R, KEY_V]:
			g.press(k)
			await steps(20)
		say("keys", g._wires.is_empty() and r.global_position.distance_to(ProvingGround.START) < 0.5, "start again at %s" % r.global_position)
	var us := 0
	await put(ProvingGround.START, east)
	r.throttle = 0.5
	for i in 200:
		var a := Time.get_ticks_usec()
		r._physics_process(1.0 / 60.0)
		us += Time.get_ticks_usec() - a
		r.constant_force = Vector3.ZERO
		await t.physics_frame
	print("one physics step of the tank: %.2f ms" % (us / 200000.0))
	us = 0
	for i in 200:
		var a := Time.get_ticks_usec()
		r._process(1.0 / 60.0)
		us += Time.get_ticks_usec() - a
		await t.process_frame
	print("wheels and tracks for one picture: %.2f ms" % (us / 200000.0))
	var smoke := g.find_children("*", "CPUParticles3D", true, false).size()
	say("no smoke", full or smoke == 0, "%d particle sources on the whole map after all that" % smoke)
	g.camera._turning = MOUSE_BUTTON_RIGHT   # leaves while the hand still turns the view
	g.camera._grip.held = true
	g.press(KEY_ESCAPE)
	for i in 5:
		await t.process_frame
	say("menu", t.current_scene != null and t.current_scene.name == "Menu", "back in the menu")
	print("PROVING ", "PASS" if bad == 0 else "FAIL %d" % bad)
