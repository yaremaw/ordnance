class_name Trooper
extends CharacterBody3D
## The soldier the player controls. The figure is a set of stiff parts; legs and arms are placed by two-bone IK:
## feet follow a walking cycle in the direction of movement, hands hold on to the rifle wherever it is.

signal stepped(at: Vector3, hard: bool)
signal shot(from: Vector3, dir: Vector3)
signal shell_out(at: Vector3, v: Vector3)
signal thrown(from: Vector3, v: Vector3)
signal sound(id: String, volume: float)

enum { STAND, CROUCH, PRONE }
const SPEED := [[3.7, 6.0], [2.0, 2.8], [0.8, 1.0]]
const HIP := [0.915, 0.6, 0.2]
const MAG := 30
const RATE := 0.086            ## seconds between rounds
const THIGH := 0.43
const SHIN := 0.40
const UPPER := 0.28
const FORE := 0.30

## input
var move := Vector3.ZERO       ## wanted direction on the ground, length up to 1
var sprint := false
var aiming := false
var trigger := false
var stance := STAND
var aim_at := Vector3(0, 1.2, -10)
var automatic := true
## state
var ammo := MAG
var grenades := 4
var reload := 0.0              ## seconds left
var reload_time := 2.3
var spread := 0.02             ## radians right now
var accuracy := 0.0            ## 0..1 from the design bureau
var jam := 0.0                 ## chance of a stoppage per shot
var jammed := false
var throwing := 0.0
var _cool := 0.0
var _bloom := 0.0
var _last_trigger := false
var _height := 0.915
var _lean := 0.0
var _phase := 0.0
var _walk := 0.0               ## 0..1 how much the legs swing
var _dir := Vector3.FORWARD
var _face := 0.0
var _hips_yaw := 0.0
var _ready_k := 0.0            ## 0 rifle lowered, 1 shouldered
var _run_k := 0.0
var _kick := 0.0
var _climb := 0.0
var _prone_k := 0.0
var _planted := [false, false]
var _v := Vector3.ZERO
var _capsule := CapsuleShape3D.new()
var _shape: CollisionShape3D
var rig := Node3D.new()        ## follows the body smoothly between physics steps
var _last := Vector3.ZERO
var hips := Node3D.new()
var torso := Node3D.new()
var head := Node3D.new()
var arms := {}
var legs := {}
var gun := Node3D.new()
var _mag: Node3D
var _bomb: MeshInstance3D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 8 | Arena.LIMITS
	floor_max_angle = deg_to_rad(52)
	floor_snap_length = 0.45
	_capsule.radius = 0.28
	_capsule.height = 1.75
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = 0.875
	add_child(_shape)
	var parts := {}
	var m := Models.make("trooper")
	for p: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		parts[String(p.name)] = p
	var rest := {}
	for k: String in parts:
		rest[k] = parts[k].position
		parts[k].get_parent().remove_child(parts[k])
		parts[k].owner = null
		parts[k].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	m.free()
	rig.top_level = true
	add_child(rig)
	rig.global_position = global_position
	_last = global_position
	rig.add_child(hips)
	var pelvis := parts.body as Node3D
	pelvis.position = Vector3(0, -0.93, 0)
	hips.add_child(pelvis)
	hips.add_child(torso)
	torso.position = Vector3(0, 0.07, 0)
	torso.add_child(parts.torso)
	parts.torso.position = Vector3.ZERO
	torso.add_child(head)
	head.position = Vector3(0, 0.47, 0)
	head.add_child(parts.head)
	parts.head.position = Vector3.ZERO
	for s: String in ["l", "r"]:
		var u: Node3D = parts["uarm_" + s]
		var f: Node3D = parts["farm_" + s]
		torso.add_child(u)
		torso.add_child(f)
		arms[s] = [u, f, rest["uarm_" + s] - Vector3(0, 1.0, 0)]
		var t: Node3D = parts["thigh_" + s]
		var c: Node3D = parts["shin_" + s]
		hips.add_child(t)
		hips.add_child(c)
		legs[s] = [t, c, Vector3(rest["thigh_" + s].x, -0.02, 0)]
	gun.add_child(Models.make("gun_rifle"))
	_mag = gun.find_child("mag", true, false)
	torso.add_child(gun)
	for g: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_bomb = MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.045
	bm.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("3a4228")
	bm.material = mat
	_bomb.mesh = bm
	_bomb.visible = false
	torso.add_child(_bomb)
	for q: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		q.extra_cull_margin = 1.0


func eye() -> Vector3:
	return global_position + Vector3(0, [1.42, 1.0, 0.32][stance], 0)


func _physics_process(dt: float) -> void:
	_last = global_position
	var sprinting := sprint and not aiming and stance != PRONE and move.length() > 0.5 and reload <= 0.0
	var most: float = SPEED[stance][1 if sprinting else 0]
	if aiming:
		most *= 0.52
	if reload > 0.0 or throwing > 0.0:
		most *= 0.75
	var want := move.limit_length(1.0) * most
	# a body has weight: it takes a moment to start, and a little longer to stop from a run
	var accel := 15.0 if want.length() > _v.length() else 19.0
	_v = _v.move_toward(want, accel * dt)
	velocity = Vector3(_v.x, velocity.y - 16.0 * dt, _v.z)
	if is_on_floor() and velocity.y < 0.0:
		velocity.y = -0.5
	var before := global_position
	move_and_slide()
	if is_on_wall() and is_on_floor() and want.length() > 0.5:
		_step_up(want.normalized())
	var ground := Geo.surface(Geo.v2(global_position))
	if global_position.y < ground - 0.3:
		global_position.y = ground + 0.05
		velocity.y = 0.0
	if Geo.shore(Geo.v2(global_position)) < 3.0:   # not a swimmer
		global_position = before
	var real := global_position - before
	real.y = 0.0
	_v = _v.lerp(real / dt, 0.25) if real.length() / dt < _v.length() * 0.7 else _v
	var h: float = [1.75, 1.25, 0.6][stance]
	if _capsule.height != h:
		_capsule.height = h
		_shape.position.y = h * 0.5
	_weapon(dt, sprinting)


## Kerbs, floor slabs and steps up to knee height.
func _step_up(dir: Vector3) -> void:
	var up := Vector3(0, 0.42, 0)
	if test_move(global_transform, up):
		return
	var raised := global_transform.translated(up)
	if test_move(raised, dir * 0.12):
		return
	var hit := KinematicCollision3D.new()
	if test_move(raised.translated(dir * 0.12), -up, hit) and hit.get_normal().y > 0.7:
		global_position = raised.origin + dir * 0.12 + hit.get_travel()


# ================================================================== weapon ==
func _weapon(dt: float, sprinting: bool) -> void:
	_cool -= dt
	_bloom = maxf(0.0, _bloom - dt * (0.05 + _bloom * 1.6))
	var base: float = [0.017, 0.011, 0.0065][stance] * lerpf(1.0, 0.45, accuracy)
	spread = (base * (0.42 if aiming else 1.35) + _v.length() * 0.0052 * (0.8 if aiming else 1.3)) + _bloom
	if reload > 0.0:
		var was := reload
		reload -= dt
		for cue: Array in [[0.82, "mag_out"], [0.38, "mag_in"], [0.1, "bolt"]]:
			if was > reload_time * cue[0] and reload <= reload_time * cue[0]:
				sound.emit(cue[1], 0.7)
		if reload <= 0.0:
			ammo = MAG
			jammed = false
	if throwing > 0.0:
		var was := throwing
		throwing -= dt
		if was > 0.42 and throwing <= 0.42:
			_release()
	var pulled := trigger and not _last_trigger
	_last_trigger = trigger
	if not trigger or reload > 0.0 or throwing > 0.0 or sprinting or _cool > 0.0 or _ready_k < 0.75:
		return
	if jammed or ammo <= 0:
		if pulled:
			sound.emit("dry", 0.6)
			if ammo <= 0:
				start_reload()
		return
	if not automatic and not pulled:
		return
	_cool = RATE
	ammo -= 1
	if randf() < jam:
		jammed = true
	var m := muzzle()
	var dir := aim_at - m
	dir = dir.normalized() if dir.length() > 1.2 else -global_basis.z.rotated(Vector3.UP, _face)
	var side := dir.cross(Vector3.UP).normalized()
	var r := sqrt(randf()) * spread
	var a := randf() * TAU
	dir = (dir + side * cos(a) * r + side.cross(dir) * sin(a) * r * 0.6).normalized()
	_bloom = minf(_bloom + 0.0062 * (0.55 if aiming else 1.0) * [1.0, 0.75, 0.45][stance], 0.07)
	_kick = 1.0
	_climb = minf(_climb + 0.35, 1.0)
	shot.emit(m, dir)
	shell_out.emit(gun.global_transform * Vector3(0.03, 0.06, -0.08), gun.global_basis * Vector3(randf_range(1.4, 2.3), randf_range(1.2, 2.0), randf_range(0.2, 0.8)) + velocity)


func start_reload() -> void:
	if reload <= 0.0 and throwing <= 0.0 and (ammo < MAG or jammed):
		reload = reload_time


func muzzle() -> Vector3:
	return gun.global_transform * Vector3(0, 0.068, -0.7)


func throw_grenade() -> void:
	if throwing > 0.0 or reload > 0.0 or grenades <= 0:
		return
	grenades -= 1
	throwing = 0.95
	sound.emit("pin", 0.6)


func _release() -> void:
	var from := torso.global_transform * Vector3(0.3, 0.75, -0.25)
	var to := aim_at
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	# it lands a little short and rolls the rest; the hand is higher than the ground
	var d := clampf(flat.length() - 1.2, 2.5, 34.0)
	var v := d / cos(0.72) * sqrt(9.8 / (2.0 * (d * tan(0.72) + maxf(0.0, from.y - to.y))))
	thrown.emit(from, flat.normalized() * v * cos(0.72) + Vector3.UP * v * sin(0.72))
	sound.emit("throw", 0.6)


# ================================================================ animation ==
static func _limb(dir: Vector3, pole: Vector3) -> Basis:
	var y := -dir.normalized()
	var z := -(pole - y * pole.dot(y))
	z = z.normalized() if z.length() > 0.01 else Vector3.BACK
	return Basis(y.cross(z), y, z)


## Places two bones so that they reach from a to b, bending towards the pole.
static func _reach(upper: Node3D, lower: Node3D, a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3, front: Vector3) -> void:
	var d := b - a
	var l := clampf(d.length(), 0.08, l1 + l2 - 0.004)
	var u := d.normalized()
	var k := clampf((l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l), -1.0, 1.0)
	var side := (pole - u * pole.dot(u)).normalized()
	var mid := a + u * (k * l1) + side * (sqrt(1.0 - k * k) * l1)
	upper.transform = Transform3D(_limb(mid - a, front), a)
	lower.transform = Transform3D(_limb(a + u * l - mid, front), mid)


func _process(dt: float) -> void:
	rig.global_position = _last.lerp(global_position, Engine.get_physics_interpolation_fraction())
	var speed := Vector2(_v.x, _v.z).length()
	var to := aim_at - global_position
	var yaw := atan2(-to.x, -to.z) if Vector2(to.x, to.z).length() > 0.5 else _face
	var sprinting := sprint and not aiming and speed > 4.2
	var go := _v / maxf(0.01, speed)
	if sprinting:
		yaw = atan2(-go.x, -go.z)
	_face = lerp_angle(_face, yaw, 1.0 - exp(-dt * 15.0))
	_run_k = move_toward(_run_k, float(sprinting), dt * 5.0)
	_ready_k = move_toward(_ready_k, 1.0 if (aiming or trigger) and not sprinting and reload <= 0.0 else (0.8 if stance == PRONE else 0.0), dt * 7.0)
	_prone_k = move_toward(_prone_k, float(stance == PRONE), dt * 3.0)
	_kick = maxf(0.0, _kick - dt * 13.0)
	_climb = maxf(0.0, _climb - dt * 4.0)
	# the hips turn towards the movement, but never more than the back allows; walking backwards stays backwards
	var rel := 0.0
	var back := false
	if speed > 0.4:
		rel = angle_difference(_face, atan2(-go.x, -go.z))
		back = absf(rel) > 1.9
		if back:
			rel = wrapf(rel + PI, -PI, PI)
		rel = clampf(rel, -1.0, 1.0)
	_hips_yaw = lerp_angle(_hips_yaw, rel * (0.2 if stance == PRONE else 0.85), 1.0 - exp(-dt * 9.0))
	_walk = move_toward(_walk, clampf(speed / 1.6, 0.0, 1.0), dt * 6.0)
	var stride: float = lerpf(0.72, 1.28, clampf((speed - 1.5) / 4.5, 0.0, 1.0)) * [1.0, 0.8, 0.5][stance]
	_phase = fposmod(_phase + speed * dt / (stride * 2.0), 1.0)
	var bob := sin(_phase * TAU * 2.0) * lerpf(0.014, 0.045, _run_k) * _walk * (1.0 - _prone_k)
	var lean: float = lerpf([0.1, 0.42, 0.0][stance], 0.36, _run_k) + (0.1 if _ready_k > 0.5 and stance == STAND else 0.0)
	_lean = lerpf(_lean, lean, 1.0 - exp(-dt * 8.0))
	_height = lerpf(_height, HIP[stance] - 0.05 * _walk * float(stance == STAND) - 0.05 * _run_k, 1.0 - exp(-dt * 9.0))
	hips.transform = Transform3D(Basis(Vector3.UP, _face + _hips_yaw), Vector3(0, _height + bob, 0))
	_move_legs(stride, go, back)
	# upper body: turns back to the aim, leans into the movement, lies flat when prone
	var twist := -_hips_yaw + sin(_phase * TAU) * 0.07 * _walk * (1.0 - _ready_k)
	var pitch := 0.0
	var flat := Vector2(to.x, to.z).length()
	if flat > 1.0:
		pitch = clampf(atan2(aim_at.y - eye().y, flat), -0.6, 0.6) * _ready_k
	var tb := Basis(Vector3.UP, twist) * Basis(Vector3.RIGHT, lerpf(-_lean + pitch * 0.4, -1.42, _prone_k))
	torso.transform = Transform3D(tb, Vector3(0, lerpf(0.07, 0.02, _prone_k), 0))
	head.basis = Basis(Vector3.RIGHT, lerpf(_lean * 0.85 + pitch * 0.5, 1.28, _prone_k)) * Basis(Vector3.UP, sin(_phase * TAU) * 0.03 * _walk)
	_move_arms(pitch)


func _move_legs(stride: float, go: Vector3, back: bool) -> void:
	var inv := hips.basis.inverse()
	var dir := inv * go if _walk > 0.02 else Vector3.FORWARD
	dir.y = 0.0
	var floor_y := -hips.position.y
	var i := 0
	for s: String in ["l", "r"]:
		var leg: Array = legs[s]
		var side := -1.0 if s == "l" else 1.0
		var p := fposmod(_phase + 0.5 * i, 1.0)
		var duty := lerpf(0.6, 0.42, _run_k)
		var x := 0.0      # along the movement, in strides
		var lift := 0.0
		if p < duty:
			x = lerpf(0.5, -0.5, p / duty)
		else:
			var q := (p - duty) / (1.0 - duty)
			x = lerpf(-0.5, 0.5, smoothstep(0.0, 1.0, q))
			lift = sin(q * PI) * lerpf(0.11, 0.3, _run_k)
		var down := p < duty and _walk > 0.5
		if down and not _planted[i]:
			stepped.emit(hips.global_transform * Vector3(side * 0.1, floor_y, 0), _run_k > 0.5)
		_planted[i] = down
		x *= stride * duty * 2.0 * _walk * 0.72
		var stand := Vector3(side * (0.115 + 0.05 * float(stance == CROUCH)), 0.0, -0.12 * side * (1.0 - _walk) * (0.35 + 1.6 * float(stance == CROUCH)))
		var foot := Vector3(stand.x, floor_y + 0.07 + lift * _walk, stand.z) + dir * x
		var knee := Vector3(side * 0.15, 0, -1)
		if _prone_k > 0.0:
			var crawl := sin(_phase * TAU + PI * i) * _walk
			var lie := Vector3(side * (0.2 + 0.1 * maxf(0.0, crawl)), floor_y + 0.09, 0.78 - 0.16 * maxf(0.0, crawl))
			foot = foot.lerp(lie, _prone_k)
			knee = knee.lerp(Vector3(side, -0.2, -0.1), _prone_k)
		_reach(leg[0], leg[1], leg[2], foot, THIGH, SHIN, knee, knee)
		i += 1


func _move_arms(pitch: float) -> void:
	# where the rifle is: lowered, shouldered, or carried across the chest at a run
	var sway := sin(_phase * TAU * 2.0) * 0.012 * _walk
	var low := Transform3D(Basis.from_euler(Vector3(-0.55, 0.5, 0.1)), Vector3(0.1, 0.16 + sway, -0.26))
	var up := Transform3D(Basis.from_euler(Vector3(_lean * 0.98 + pitch * 0.6, 0.0, 0.0)), Vector3(0.12, 0.395 + sway * 0.4, -0.2))
	var run := Transform3D(Basis.from_euler(Vector3(0.5, 0.95, 0.35)), Vector3(0.12, 0.2 + sway * 2.0, -0.25 + sin(_phase * TAU) * 0.03))
	var prone := Transform3D(Basis.from_euler(Vector3(1.42, 0, 0)), Vector3(0.1, 0.52, -0.14))
	var k := smoothstep(0.0, 1.0, _ready_k)
	var g := low.interpolate_with(run, _run_k).interpolate_with(up, k).interpolate_with(prone, _prone_k)
	var left := Vector3(0, 0.02, -0.33)
	var off := 0.0
	_mag.visible = true
	if reload > 0.0:
		var u := 1.0 - reload / reload_time
		g = g.interpolate_with(Transform3D(Basis.from_euler(Vector3(0.35, 0.35, -0.5)), Vector3(0.1, 0.26, -0.3)), smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.88, 1.0, u)))
		off = smoothstep(0.1, 0.2, u) * (1.0 - smoothstep(0.86, 0.95, u))
		_mag.visible = u < 0.2 or u > 0.58
	# recoil: back into the shoulder and a little up
	g.origin += g.basis.z * _kick * 0.035
	g.basis = g.basis * Basis(Vector3.RIGHT, _kick * 0.025 + _climb * 0.02)
	var throw_u := 1.0 - throwing / 0.95 if throwing > 0.0 else 0.0
	if throwing > 0.0:
		g = g.interpolate_with(Transform3D(Basis.from_euler(Vector3(-0.9, 0.9, 0.2)), Vector3(-0.08, 0.1, -0.24)), smoothstep(0.0, 0.2, throw_u) * (1.0 - smoothstep(0.75, 1.0, throw_u)))
	gun.transform = g
	var hand_r := g * Vector3(0.0, -0.05, 0.02)
	var hand_l := g * left
	if off > 0.0:   # to the pouch and back with a new magazine
		var u := 1.0 - reload / reload_time
		var pouch := Vector3(-0.1, 0.1, -0.2)
		var well := g * Vector3(0, -0.1, -0.15)
		var at := pouch.lerp(well, smoothstep(0.42, 0.6, u)) if u > 0.3 else well.lerp(pouch, smoothstep(0.2, 0.3, u))
		if u > 0.72:
			at = well.lerp(g * Vector3(-0.03, 0.06, 0.02), smoothstep(0.72, 0.82, u))
		hand_l = hand_l.lerp(at, off)
	_bomb.visible = throwing > 0.42
	if throwing > 0.0:
		var wind := Vector3(0.42, 0.62, 0.28)
		var release := Vector3(0.28, 0.75, -0.42)
		var at := hand_r.lerp(wind, smoothstep(0.0, 0.42, throw_u)).lerp(release, smoothstep(0.42, 0.58, throw_u)).lerp(hand_r, smoothstep(0.72, 1.0, throw_u))
		hand_r = at
		_bomb.position = at + Vector3(0, 0.07, 0)
	var r: Array = arms.r
	var l: Array = arms.l
	_reach(r[0], r[1], r[2], hand_r, UPPER, FORE, Vector3(0.75, -0.8, 0.35), Vector3(0.2, -0.6, -1))
	_reach(l[0], l[1], l[2], hand_l, UPPER, FORE, Vector3(-0.6, -0.9, 0.1), Vector3(-0.2, -0.6, -1))
