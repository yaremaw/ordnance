extends Node
## Films the bare tank on the proving ground: first a plain prototype of its running gear, then the real one.
## godot --path . --fixed-fps 60 -s videos/source/transmission/start.gd -- --windowed-test OUT [stills] [shot,shot]
## Every picture is the mean of a few moments, which gives natural motion blur. cut.py joins them.

const FPS := 30.0
const SIZE := Vector2i(1080, 1920)
const BUMPS := -60.0     ## two lanes with bumps left and right in turn
const LANE := 4.3
const RAMP := -80.0
const AMBER := Color("ffb33c")
const BLUE := Color("58b4ff")

var tree: SceneTree
var root: Window
var out := ""
var stills := false
var only := []
var g: Node3D
var real: Rover
var plain: Rover
var stage: Stage
var sv: SubViewport
var log_ := []
var frame := 0


func run(t: SceneTree) -> void:
	tree = t
	root = t.root
	var a := OS.get_cmdline_user_args()
	out = a[1]
	stills = "stills" in a
	if a.size() > 2 and a[-1] != "stills":
		only = a[-1].split(",")
	await _run()


## The tank of the game that also tells how hard each track pulls.
class Puller extends Rover:
	var pull := [0.0, 0.0]
	func _grip(dt: float, xf: Transform3D, drive: float, side_load: Array) -> void:
		super(dt, xf, drive, side_load)
		var rate := angular_velocity.dot(xf.basis.y)
		var most: float = t.grip * mass * G * 0.46
		var diff := clampf((_steer * _turn_rate() - rate) * mass * 9.0, -most, most) if absf(_steer) > 0.02 else 0.0
		pull = [drive * 0.5 - diff, drive * 0.5 + diff]


static func rover(stiff: bool) -> Rover:
	var r := Puller.new()
	r.kind = "tank"
	r.t = Rover.entry("tank").duplicate()
	r.gun = r.t.gun
	r.rounds = 1
	r.bare = true
	if stiff:   # wheels bolted to the hull
		r.t.droop = 0.03
		r.t.bump = 0.01
	return r


## What a first version looks like: cylinders, boxes and a belt of plates that never changes its shape.
class Plain extends Node3D:
	var r: Rover
	var turning := []
	var loops := []
	var lens := []
	var mm := []
	const PITCH := 0.236

	static func mat(c: String) -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c)
		m.roughness = 0.85
		m.metallic_specular = 0.25
		return m

	func part(mesh: Mesh, m: Material, at: Vector3, on: Node3D = self, across := false) -> MeshInstance3D:
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = m
		n.position = at
		if across:
			n.rotation.z = PI / 2
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		on.add_child(n)
		return n

	func box(size: Vector3, m: Material, at: Vector3) -> void:
		var b := BoxMesh.new()
		b.size = size
		part(b, m, at)

	func rod(radius: float, long: float, m: Material, at: Vector3, on: Node3D = self, seg := 20) -> void:
		var c := CylinderMesh.new()
		c.top_radius = radius
		c.bottom_radius = radius
		c.height = long
		c.radial_segments = seg
		part(c, m, at, on, true)

	func _ready() -> void:
		process_priority = 5
		var olive := mat("4f5640")
		var rubber := mat("232527")
		var grey := mat("6f757b")
		var dark := mat("35393d")
		var brown := mat("86683f")
		for w: Dictionary in r.wheels:
			var h := Node3D.new()
			h.position = w.p
			add_child(h)
			var s := signf(w.p.x)
			var big: float = 0.385 if not w.cog else float(r.t.cogs[0 if w.p.z < 0.0 else 1]) - 0.005
			rod(big, 0.42, rubber if not w.cog else grey, Vector3.ZERO, h, 28)
			rod(big * 0.74, 0.44, olive if not w.cog else dark, Vector3.ZERO, h, 28)
			for k in 4:
				var a := k * PI / 2
				rod(big * 0.13, 0.45, rubber, Vector3(0, cos(a), sin(a)) * big * 0.48, h, 12)
			turning.append([h, w, 1.0])
			if not w.cog:
				rod(0.05, 1.2, grey, Vector3(s * 0.6, w.p.y, w.p.z))
		# engine, gearbox and one pair of discs
		box(Vector3(1.3, 0.62, 0.95), olive, Vector3(0.0, 0.83, 1.32))
		box(Vector3(1.05, 0.5, 0.5), dark, Vector3(0.0, 0.78, 2.12))
		box(Vector3(1.9, 0.06, 5.2), mat("43484d"), Vector3(0, 0.47, -0.05))
		for w: Dictionary in r.wheels:
			if w.sprocket:
				var s := signf(w.p.x)
				for q: Array in [[0.30, w.p.y, w.p.z, -1.0, grey], [0.17, w.p.y, w.p.z - 0.47, 1.76, brown]]:
					var h := Node3D.new()
					h.position = Vector3(s * 0.86, q[1], q[2])
					add_child(h)
					rod(q[0], 0.1, q[4], Vector3.ZERO, h, 28)
					for k in 3:
						var a := k * TAU / 3
						rod(q[0] * 0.17, 0.11, dark, Vector3(0, cos(a), sin(a)) * q[0] * 0.55, h, 10)
					turning.append([h, w, -q[3]])
				rod(0.05, 0.5, grey, Vector3(s * 1.0, w.p.y, w.p.z))
				rod(0.05, 0.9, grey, Vector3(s * 0.5, w.p.y, w.p.z - 0.47))
		for side in 2:
			var keep := []
			for w: Dictionary in r.wheels:
				keep.append(w.n.position.y)
				w.n.position.y = w.p.y
			r._sag[side] = 0.03
			var pts := r._loop(side, PackedVector2Array())
			for i in keep.size():
				r.wheels[i].n.position.y = keep[i]
			loops.append(pts)
			var l := Geo.length(pts)
			lens.append(l)
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			var b := BoxMesh.new()
			b.size = Vector3(0.52, 0.045, 0.2)
			m.mesh = b
			m.instance_count = int(l / PITCH)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = m
			mi.material_override = dark
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-2, 0, -4), Vector3(4, 2, 8))
			add_child(mi)
			mm.append(m)

	func on_loop(side: int, d: float) -> Vector2:
		var pts: PackedVector2Array = loops[side]
		d = fposmod(d, lens[side])
		for i in pts.size() - 1:
			var l := pts[i].distance_to(pts[i + 1])
			if d <= l:
				return pts[i].lerp(pts[i + 1], d / maxf(l, 0.0001))
			d -= l
		return pts[0]

	func _process(_dt: float) -> void:
		r.model.visible = false
		global_transform = r.model.global_transform
		for q: Array in turning:
			q[0].rotation.x = fposmod(-r.belt[q[1].side] / 0.39 * q[2], TAU)
		for side in 2:
			var m: MultiMesh = mm[side]
			var step: float = lens[side] / m.instance_count
			for i in m.instance_count:
				var d: float = r.belt[side] + i * step
				var a := on_loop(side, d - 0.1)
				var b := on_loop(side, d + 0.1)
				var dir := (b - a).normalized()
				var bs := Basis(Vector3.RIGHT, Vector3(0, dir.x, -dir.y), Vector3(0, dir.y, dir.x))
				var c := on_loop(side, d)
				m.set_instance_transform(i, Transform3D(bs, Vector3(1.395 * (side * 2 - 1), c.y, c.x)))


## Camera, arrows and what the tanks do. Runs after everything else has moved.
class Stage extends Node3D:
	var cam := Camera3D.new()
	var shot := {}
	var who: Rover
	var also: Rover
	var t := 0.0
	var on := false
	var arrows := {}
	var path := []
	var at := Vector3.ZERO
	var yaw := 0.0
	var smooth := {}
	var mats := {}

	func _ready() -> void:
		process_priority = 100
		process_physics_priority = -20
		cam.near = 0.05
		cam.far = 2500.0

	func _physics_process(_dt: float) -> void:
		if shot.is_empty():
			return
		for i in path.size():
			var r: Rover = path[i][0]
			if shot.has("drive"):
				var d: Vector2 = shot.drive.call(t if on else -1.0)
				r.throttle = d.x
				r.steer = d.y
				r.brake = 0.0
			else:
				r.follow(path[i][1], path[i][2], shot.get("v", 6.0))

	static func ease_(u: float) -> float:
		return u * u * (3.0 - 2.0 * u)

	func mix(k: String, u: float) -> Variant:
		var v: Variant = shot[k]
		return lerp(v[0], v[1], u) if v is Array else v

	func _process(dt: float) -> void:
		if shot.is_empty():
			return
		if on:
			t += dt
		var m := who.model.global_transform
		# the camera follows softly, so one sees the tank work and not the picture shake
		var k := 1.0 - exp(-dt * 7.0) if at != Vector3.ZERO else 1.0
		var to := m.origin
		at = Vector3(to.x, lerpf(at.y, to.y, k), to.z)
		var fwd := -m.basis.z
		var h := atan2(-fwd.x, -fwd.z)
		yaw = h if k == 1.0 else yaw + angle_difference(yaw, h) * k * float(shot.get("turns", 1.0))
		var u := clampf(t / shot.len, 0.0, 1.0)
		u = lerpf(u, ease_(u), 0.5)
		var b := Basis(Vector3.UP, yaw)
		var o: Vector3 = mix("eye", u)
		var l: Vector3 = mix("look", u)
		var eye := at + b * Vector3(o.x, o.y, -o.z)
		var look := at + b * Vector3(l.x, l.y, -l.z)
		var w := t * 2.1 + float(shot.get("seed", 0.0))
		look += Vector3(sin(w * 1.7), sin(w * 2.3 + 1.0), sin(w * 1.3 + 2.0)) * 0.006 * eye.distance_to(look)
		cam.fov = mix("fov", u)
		cam.look_at_from_position(eye, look, Vector3.UP)
		# whip pans into and out of a shot
		var left: float = shot.len - t
		var turn := 0.0
		if shot.has("in") and t < 0.2:
			turn -= shot["in"] * pow(1.0 - t / 0.2, 2.6)
		if shot.has("out") and left < 0.17:
			turn += shot["out"] * pow(1.0 - maxf(left, 0.0) / 0.17, 2.6)
		cam.global_basis = Basis(Vector3.UP, deg_to_rad(-turn)) * cam.global_basis
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(shot.get("roll", 0.0)))
		_arrows(dt)

	func _arrows(dt: float) -> void:
		for a: Node3D in arrows.values():
			a.visible = false
		var kind: String = shot.get("arrows", "")
		if kind == "":
			return
		var m := who.model.global_transform
		if "load" in kind:
			for w: Dictionary in who.wheels:
				if w.cog:
					continue
				var s := signf(w.p.x)
				var force: float = w.load / (who.mass * 9.8 / 12.0)
				var y: float = w.n.position.y - 0.43
				arrow("w%s" % w.n.name, m * Vector3(s * 1.86, y + 0.02, w.p.z), (m.basis * (Vector3.UP if not w.touch else Vector3.UP)), clampf(force * 0.7, 0.0, 2.4), AMBER, dt)
		if "pull" in kind:
			for i in 2:
				var f: float = who.pull[i] / (who.mass * 9.8) * 4.6
				arrow("p%d" % i, m * Vector3((i * 2 - 1) * 1.39, 1.12, signf(f) * 0.3), -m.basis.z * signf(f), minf(absf(f), 2.6), BLUE, dt, 1.5)

	func arrow(id: String, from: Vector3, dir: Vector3, long: float, col: Color, dt: float, fat := 1.0) -> void:
		if not arrows.has(id):
			if not mats.has(col):
				var mt := StandardMaterial3D.new()
				mt.albedo_color = col
				mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				mats[col] = mt
			var n := Node3D.new()
			for q: Array in [[0.045, 0.045], [0.0, 0.125]]:
				var c := CylinderMesh.new()
				c.top_radius = q[0] * fat
				c.bottom_radius = q[1] * fat
				c.height = 1.0
				c.radial_segments = 18
				var mi := MeshInstance3D.new()
				mi.mesh = c
				mi.material_override = mats[col]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				n.add_child(mi)
			add_child(n)
			arrows[id] = n
		var l: float = lerpf(smooth.get(id, long), long, 1.0 - exp(-dt * 13.0))
		smooth[id] = l
		var n: Node3D = arrows[id]
		n.visible = l > 0.06
		if not n.visible:
			return
		var head := minf(0.26 * fat, l * 0.6)
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
		n.global_transform = Transform3D(Basis(side, dir, side.cross(dir)), from)
		n.get_child(0).position.y = (l - head) * 0.5
		n.get_child(0).scale.y = maxf(0.001, l - head)
		n.get_child(1).position.y = l - head * 0.5
		n.get_child(1).scale.y = head

	func start(s: Dictionary, a: Rover, b: Rover) -> void:
		shot = s
		who = a
		also = b
		t = 0.0
		on = false
		at = Vector3.ZERO
		smooth.clear()
		path = []
		for r: Rover in [a, b]:
			if r:
				path.append([r, PackedVector3Array([r.position + Vector3(200, 0, 0)]), [0]])


# ===================================================================== shots ==
## eye, look: beside (right), above and ahead of the tank in metres, at the start and at the end. at: x where it begins.
func shots() -> Array:
	var V := func(x: float, y: float, z: float) -> Vector3: return Vector3(x, y, z)
	return [
		{"id": "b_roll", "tank": "b", "from": Vector2(-60, 0.0), "lane": 60.0, "at": -40.0, "v": 9.0, "len": 1.1, "fov": [40.0, 42.0],
			"eye": [V.call(5.6, 1.9, 8.6), V.call(4.2, 2.8, 7.0)], "look": [V.call(0.1, 0.75, 0.5), V.call(0.0, 0.65, 0.2)], "out": 55.0},
		{"id": "b_bumps", "tank": "b", "from": Vector2(-16, BUMPS), "at": 2.0, "v": 8.0, "len": 1.25, "fov": 35.0, "in": 55.0,
			"eye": [V.call(6.8, 1.0, 3.6), V.call(7.0, 1.0, 1.0)], "look": [V.call(1.0, 0.6, 0.9), V.call(1.0, 0.6, -0.1)], "seed": 2.0},
		{"id": "b_box", "tank": "b", "from": Vector2(-60, 0.0), "lane": 60.0, "at": -38.0, "v": 9.0, "len": 0.95, "fov": [40.0, 36.0],
			"eye": [V.call(-2.2, 4.4, -6.4), V.call(1.8, 3.8, -5.9)], "look": [V.call(0, 0.7, -1.2), V.call(0, 0.7, -1.3)], "seed": 4.0},
		{"id": "b_jump", "tank": "b", "from": Vector2(-24, RAMP), "at": 6.2, "v": 11.0, "len": 1.15, "slow": 0.85, "fov": 46.0,
			"eye": [V.call(8.2, 1.2, 6.0), V.call(8.6, 1.6, 3.4)], "look": [V.call(0, 0.75, 0.6), V.call(0, 0.5, 0.2)], "seed": 5.0, "out": 60.0, "roll": -3.0},
		# the same place, the same speed, the same camera as the second shot
		{"id": "a_bumps", "tank": "a", "from": Vector2(-16, BUMPS), "at": 2.0, "v": 8.0, "len": 1.35, "fov": 35.0, "in": 60.0,
			"eye": [V.call(6.8, 1.0, 3.6), V.call(7.0, 1.0, 1.0)], "look": [V.call(1.0, 0.6, 0.9), V.call(1.0, 0.6, -0.1)], "seed": 2.0},
		{"id": "a_wheels", "tank": "a", "from": Vector2(-16, BUMPS), "at": 4.0, "v": 6.5, "len": 1.0, "fov": [34.0, 32.0],
			"eye": [V.call(4.3, 0.75, 2.6), V.call(4.2, 0.6, 0.5)], "look": [V.call(1.3, 0.48, 0.9), V.call(1.3, 0.48, -0.5)], "seed": 7.0},
		{"id": "a_gears", "tank": "a", "from": Vector2(-60, 0.0), "lane": 60.0, "at": -56.0, "v": 9.0, "len": 1.15, "fov": [36.0, 31.0], "slow": 0.9,
			"eye": [V.call(-0.8, 2.3, -4.1), V.call(0.85, 2.05, -3.9)], "look": [V.call(0.0, 0.72, -2.3), V.call(0.05, 0.72, -2.35)], "seed": 9.0},
		{"id": "a_sprocket", "tank": "a", "from": Vector2(-60, 0.0), "lane": 60.0, "at": -50.0, "v": 6.5, "len": 0.9, "fov": [38.0, 34.0], "out": 50.0,
			"eye": [V.call(3.0, 1.15, -4.5), V.call(3.1, 0.75, -3.5)], "look": [V.call(1.3, 0.68, -2.55), V.call(1.3, 0.66, -2.45)], "seed": 11.0},
		{"id": "a_load", "tank": "a", "from": Vector2(-16, BUMPS), "at": 1.0, "v": 7.5, "len": 1.5, "fov": [44.0, 42.0], "arrows": "load", "in": 50.0,
			"eye": [V.call(7.4, 2.5, 5.6), V.call(7.8, 2.1, 1.8)], "look": [V.call(0.6, 0.8, 0.5), V.call(0.6, 0.8, -0.1)], "seed": 13.0},
		{"id": "a_turn", "tank": "a", "from": Vector2(-50, 0.0), "lane": 60.0, "len": 1.25, "fov": [50.0, 47.0], "arrows": "pull", "turns": 0.0, "still": 1.0,
			"drive": func(t: float) -> Vector2: return Vector2(0, 0.0 if t < 0.0 else 1.0),
			"eye": [V.call(2.6, 9.6, -5.6), V.call(0.8, 10.4, -4.0)], "look": [V.call(0, 0.5, 0.0), V.call(0, 0.5, 0.0)], "seed": 15.0},
		{"id": "a_jump", "tank": "a", "from": Vector2(-24, RAMP), "at": 6.2, "v": 11.0, "len": 1.8, "slow": 0.62, "fov": [46.0, 42.0], "arrows": "load", "roll": -3.0,
			"eye": [V.call(8.2, 1.2, 6.0), V.call(8.6, 1.6, 2.8)], "look": [V.call(0, 0.85, 0.6), V.call(0.2, 0.7, 0.0)], "seed": 5.0, "out": -55.0},
		{"id": "both", "tank": "ab", "from": Vector2(-16, BUMPS), "at": 1.5, "v": 8.0, "len": 1.6, "fov": [43.0, 40.0], "in": -55.0,
			"eye": [V.call(8.8, 6.0, 9.0), V.call(6.8, 5.2, 10.6)], "look": [V.call(-1.7, 0.5, -0.3), V.call(-1.8, 0.5, 0.0)], "seed": 17.0},
	]


# ====================================================================== run ==
func _run() -> void:
	root.disable_3d = true
	root.get_node("/root/Settings").v.show_fps = false
	ProvingGround.full = false
	g = ProvingGround.new()
	root.add_child(g)
	g.bot = true
	await tree.process_frame
	for c in g.get_children():
		if c is CanvasLayer:
			c.visible = false
	_more_map()
	for q: Array in [[Vector3(-0.4, 0.5, 0), 1.1], [Vector3(-0.3, -1.0, 0), 1.1], [Vector3(-0.6, 2.6, 0), 0.8]]:   # light from the side of the camera
		var l := DirectionalLight3D.new()
		l.rotation = q[0]
		l.light_energy = q[1]
		l.light_color = Color("e8eefc")
		l.light_cull_mask = 2
		g.add_child(l)
	var old: Rover = g.tank
	real = rover(false)
	plain = rover(true)
	for r: Rover in [real, plain]:
		r.contact_monitor = false
		g.add_child(r)
		r.crewed = true
		r.shell.visible = false
		r.model.find_children("*", "Chassis", false, false)[0].wear(Chassis.OPEN)
		for c in r._shell_shapes:
			c.disabled = true
	for n: VisualInstance3D in real.model.find_children("*", "GeometryInstance3D", true, false):
		n.layers = 3
	var p := Plain.new()
	p.r = plain
	p.top_level = true
	plain.add_child(p)
	g.camera.subject = null
	g.camera.set_process(false)
	g.tank = real
	old.queue_free()
	await tree.process_frame
	sv = SubViewport.new()
	sv.size = SIZE
	sv.world_3d = root.world_3d
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	stage = Stage.new()
	root.add_child(stage)
	sv.add_child(stage.cam)
	stage.cam.make_current()
	for i in 20:
		await tree.process_frame
	for s: Dictionary in shots():
		if only.is_empty() or s.id in only:
			await _film(s)
	if not stills:
		var f := FileAccess.open(out + "/log.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(log_))
		f.close()
	print("done ", frame)


## Bumps and a ramp in the style of the map.
func _more_map() -> void:
	for lane in 2:
		for i in 14:
			for s in 2:
				var x: float = i * 2.3 + s * 1.15
				var h: float = [0.2, 0.26, 0.17, 0.24][(i + s) % 4]
				_bump(Vector3(x, h, BUMPS - lane * LANE + (s * 2 - 1) * 1.4))
	var pts := PackedVector3Array()
	for z: float in [-3.5, 3.5]:
		for q: Vector2 in [Vector2(0, 0), Vector2(6, 1.25), Vector2(7, 1.25), Vector2(7, 0)]:
			pts.append(Vector3(q.x, q.y, z))
	g._prism(pts, Vector3(0, 0, RAMP))


func _bump(at: Vector3) -> void:
	var h := at.y
	var pts := PackedVector3Array()
	for z: float in [-0.62, 0.62]:
		for k in 7:
			var a := PI * k / 6.0
			pts.append(Vector3(-cos(a) * 0.55, sin(a) * h, z))
	g._prism(pts, Vector3(at.x, 0, at.z))


func _film(s: Dictionary) -> void:
	stage.shot = {}
	Engine.time_scale = 1.0
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var two: bool = s.tank == "ab"
	var a: Rover = plain if s.tank == "b" else real
	var b: Rover = plain if two else null
	for r: Rover in [real, plain]:
		r.throttle = 0.0
		r.steer = 0.0
		r._steer = 0.0
		r.gear = 1
		r._shift_t = 0.0
		r.rpm = r.t.idle
		r._side_v = [0.0, 0.0]
		var here := r == a or r == b
		var to := Vector3(s.from.x, 0.05, s.get("lane", s.from.y) - (LANE if r == b else 0.0)) if here else Vector3(-300 - 20 * int(r == real), 0.05, 300)
		for i in 10:     # the engine takes a new place only between two steps
			await tree.physics_frame
			r.place(to, -PI / 2)
			await tree.physics_frame
			await tree.physics_frame
			if r.global_position.distance_to(to) < 0.5:
				break
	stage.start(s, a, b)
	for i in 5:
		await tree.process_frame
	if s.has("still"):
		for i in 60:
			await tree.process_frame
	else:
		for i in 1500:
			if a.global_position.x >= s.at:
				break
			await tree.process_frame
	print("begins at ", a.global_position, " v ", a.speed)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var slow: float = s.get("slow", 1.0)
	var n := roundi(s.len * FPS)
	stage.on = true
	if stills:
		for q in 3:
			Engine.time_scale = 1.0
			var until: float = s.len * [0.25, 0.55, 0.82][q]
			while stage.t < until:
				await tree.process_frame
			await RenderingServer.frame_post_draw
			sv.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [out, s.id, q], 0.9)
		print(s.id, "  v %.1f  at %s  gear %d" % [a.speed, a.global_position, a.gear])
		return
	s.len *= slow     # the camera runs in the time of the tank
	for i in n:
		var whip: bool = s.has("in") and i < 6 or s.has("out") and i >= n - 6
		var m := 9 if whip else 4
		var one := 60.0 / FPS * slow
		for k in m:
			Engine.time_scale = one / m if whip else one * (0.07 if k > 0 else 0.79)
			await tree.process_frame
			await RenderingServer.frame_post_draw
			sv.get_texture().get_image().save_jpg("%s/f%04d_%d.jpg" % [out, frame, k], 0.96)
		log_.append({"shot": s.id, "rpm": a.rpm, "v": a.speed, "load": a.load_now, "gear": a.gear, "air": a._air, "slow": slow})
		frame += 1
	print(s.id, " ", n, "  y %.2f" % a.global_position.y)
