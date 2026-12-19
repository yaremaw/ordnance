class_name Rover
extends RigidBody3D
## A vehicle with a working drivetrain: engine with a torque curve, automatic gearbox, sprung wheels that follow
## the ground one by one, tyre or track grip. Wheeled vehicles steer with the front wheels, tracked ones by
## driving the two sides differently.
##
## Every wheel feels the ground with rays along its edge, so it climbs logs and steps instead of snapping
## onto them. A track also carries between its wheels. All forces act where something touches.
##
## The numbers are those of the real machines; the places of the wheels come from the models in tools/blender
## (tank.py, soviet_spg.py, soviet_ifv.py, soviet_apc.py, soviet_truck.py).

signal fired(from: Vector3, dir: Vector3, gun: Dictionary)
signal shifted(gear: int)
signal bumped(hard: float, at: Vector3)   ## the hull or the gun hit something, hard = lost speed in m/s
signal landed(fall: float)                ## back on the ground after a jump, with this speed

const G := 9.8
## Engine: torque in Nm, rpm, curve = share of the torque over the share of the red line. gears = ratios from first to last,
## back = reverse, final = everything behind the gearbox, low = the second range of the transfer box, shift = seconds without
## drive. Running gear in metres: r = wheel with track, rim = pins of the track around a wheel, cogs = the same around the front
## and the rear one, ahead = the sprocket is the front one, rolls = return rollers as [along, height, radius].
## solids: the hull for collisions, each from x0 to x1 (x0 = 0: one piece from side to side) as [along, height, own x1].
## along is negative ahead. bins = box over the tracks [size, place], dome = turret as [place along, stretch, [radius, height]..].
## Guns as used by FieldMode.
const TYPES := {
	"tank": {"name": "T-72A Main Battle Tank", "mass": 41500.0, "torque": 3140.0, "idle": 800.0, "red": 2000.0, "curve": DIESEL, "gears": [8.17, 4.4, 3.49, 2.79, 2.03, 1.47, 1.0], "back": 14.35,
		"final": 3.85, "tracked": true, "r": 0.425, "droop": 0.15, "bump": 0.28, "grip": 0.95, "slide": 0.6, "shift": 0.28, "tread": 2.79, "spin": 0.7, "brakes": 0.62,
		"hull": [1.72, 0.47, 1.42, 3.3], "com": 0.86, "turn": 0.42, "aim": 0.35, "low": -0.1, "high": 0.25, "inertia": [133000.0, 158000.0, 48000.0],
		"drive_r": 0.305, "rim": 0.39, "cogs": [0.29, 0.308], "teeth": 14, "link": "track_steel", "pitch": 0.137, "across": 0.2,
		"rolls": [[-1.62, 0.86, 0.125], [0.06, 0.86, 0.125], [1.75, 0.86, 0.125]],
		"solids": [[0.0, 1.07, HULL], [1.07, 1.68, [[-2.86, 0.8], [-2.95, 1.08], [-2.15, 0.34], [2.2, 0.34], [2.95, 0.72], [3.1, 1.06]]]],
		"bins": [Vector3(0.6, 0.31, 4.9), Vector3(1.385, 1.22, 0.2)], "dome": [-0.2, 1.06, [[1.2, 1.46], [1.28, 1.62], [1.05, 1.95], [0.6, 2.16], [0.4, 2.2]]],
		"gun": {"name": "125 mm smoothbore gun", "kind": "cannon", "speed": 330.0, "reload": 6.5, "power": 1.25, "kick": 27000.0, "tip": 4.98, "spread": 0.0014}},
	"spg": {"name": "2S3 Akatsiya", "mass": 27500.0, "torque": 2150.0, "idle": 700.0, "red": 2000.0, "curve": DIESEL, "gears": [7.1, 4.1, 2.85, 1.98, 1.39, 1.0], "back": 7.6,
		"final": 3.84, "tracked": true, "r": 0.385, "droop": 0.13, "bump": 0.26, "grip": 0.92, "slide": 0.6, "shift": 0.45, "tread": 2.72, "spin": 0.75, "brakes": 0.62,
		"hull": [1.64, 0.44, 1.7, 3.6], "com": 1.05, "turn": 0.35, "aim": 0.25, "low": -0.07, "high": 1.05, "inertia": [112000.0, 122000.0, 32000.0],
		"drive_r": 0.306, "rim": 0.35, "cogs": [0.308, 0.28], "ahead": true, "teeth": 15, "link": "track_spg", "pitch": 0.128, "across": 0.16,
		"rolls": [[-2.02, 0.9, 0.115], [-0.82, 0.9, 0.115], [0.42, 0.9, 0.115], [1.8, 0.88, 0.115]],
		"solids": [[0.0, 1.1, [[-3.36, 0.74], [-3.4, 1.15], [-2.96, 0.44], [3.3, 0.44], [3.5, 0.7], [3.5, 1.15]]], [0.0, 1.5, [[-3.3, 1.1, 1.12], [-3.3, 1.16, 1.12], [-0.95, 1.7], [3.46, 1.7], [3.5, 1.1]]],
			[1.1, 1.6, [[-3.0, 0.8], [-3.3, 1.08], [-2.35, 0.34], [2.2, 0.34], [2.95, 0.7], [3.2, 1.08]]]],
		"dome": [1.35, 1.24, [[1.42, 1.78], [1.4, 2.2], [1.2, 2.72]]],
		"gun": {"name": "152 mm howitzer D-22", "kind": "howitzer", "speed": 0.0, "reload": 7.5, "power": 2.0, "kick": 30000.0, "tip": 4.1, "spread": 0.004}},
	"ifv": {"name": "BMP-1 Fighting Vehicle", "mass": 13200.0, "torque": 981.0, "idle": 800.0, "red": 2600.0, "curve": DIESEL, "gears": [5.6, 3.1, 2.12, 1.45, 1.0], "back": 5.6,
		"final": 4.02, "tracked": true, "r": 0.365, "droop": 0.12, "bump": 0.24, "grip": 0.92, "slide": 0.62, "shift": 0.35, "tread": 2.54, "spin": 1.0, "brakes": 0.7,
		"hull": [1.47, 0.42, 1.5, 3.4], "com": 0.84, "turn": 0.6, "aim": 0.5, "low": -0.07, "high": 0.55, "inertia": [42000.0, 47000.0, 10000.0],
		"drive_r": 0.267, "rim": 0.33, "cogs": [0.272, 0.255], "ahead": true, "teeth": 12, "link": "track_ifv", "pitch": 0.14, "across": 0.1,
		"rolls": [[-1.25, 0.82, 0.095], [0.1, 0.82, 0.095], [1.45, 0.82, 0.095]],
		"solids": [[0.0, 1.08, [[-3.48, 1.04], [-2.55, 0.42], [2.94, 0.42], [3.14, 0.66], [3.16, 1.06]]], [0.0, 1.45, [[-3.55, 1.06, 1.22], [-2.3, 1.08], [3.18, 1.06], [-1.2, 1.5, 1.14], [3.06, 1.5, 1.14]]],
			[1.08, 1.42, [[-2.62, 0.75], [-3.0, 1.04], [-2.0, 0.3], [1.7, 0.3], [2.42, 0.6], [2.6, 1.04]]]],
		"dome": [0.1, 1.07, [[0.82, 1.52], [0.6, 1.84], [0.45, 1.95]]],
		"gun": {"name": "73 mm gun Grom", "kind": "cannon", "speed": 230.0, "reload": 5.5, "power": 0.6, "kick": 2600.0, "tip": 1.96, "spread": 0.004}},
	"apc": {"name": "BTR-70 Carrier", "mass": 11500.0, "torque": 580.0, "idle": 750.0, "red": 3200.0, "curve": PETROL, "gears": [6.55, 3.09, 1.71, 1.0], "back": 7.77,
		"final": 8.44, "transfer": 1.98, "tracked": false, "awd": true, "r": 0.56, "droop": 0.16, "bump": 0.24, "grip": 0.88, "slide": 0.82, "shift": 0.5, "tread": 2.38, "lock": 0.55,
		"hull": [1.42, 0.5, 1.96, 3.65], "com": 0.98, "turn": 0.9, "aim": 0.8, "low": -0.09, "high": 0.52, "inertia": [41000.0, 47000.0, 9500.0],
		"solids": [[0.0, 0.8, [[-2.9, 0.62], [-3.5, 1.1], [3.2, 0.6], [3.6, 1.1]]], [0.0, 1.4, [[-3.75, 1.12, 0.86], [-2.78, 1.16, 1.38], [-2.78, 1.3, 1.38], [3.4, 1.16], [3.4, 1.32], [3.74, 1.2, 1.0], [-2.0, 1.58, 1.2], [-1.66, 1.96, 0.98], [2.6, 1.96, 0.98], [3.42, 1.8, 0.94]]]],
		"dome": [-0.62, 1.0, [[0.6, 1.98], [0.4, 2.32]]],
		"gun": {"name": "14.5 mm machine gun KPVT", "kind": "auto", "speed": 400.0, "reload": 0.12, "power": 0.14, "kick": 130.0, "tip": 1.46, "spread": 0.005, "belt": 50, "belt_time": 5.0}},
	"truck": {"name": "Ural-4320 Truck", "mass": 10500.0, "torque": 637.0, "idle": 650.0, "red": 2600.0, "curve": DIESEL, "gears": [5.61, 2.89, 1.64, 1.0, 0.72], "back": 5.3,
		"final": 9.5, "transfer": 1.65, "tracked": false, "awd": true, "r": 0.61, "droop": 0.12, "bump": 0.2, "grip": 0.85, "slide": 0.8, "shift": 0.6, "tread": 1.98, "lock": 0.6,
		"hull": [1.22, 0.8, 1.4, 3.65], "com": 1.0, "turn": 0.0, "aim": 0.0, "low": 0.0, "high": 0.0, "inertia": [36000.0, 39000.0, 9000.0],
		"solids": [[0.0, 0.95, [[-3.5, 0.82], [-3.5, 1.08], [-3.2, 1.7, 0.6], [3.7, 0.82], [3.7, 1.2]]], [0.0, 1.02, [[-1.84, 1.1], [-1.84, 1.86], [-1.6, 2.7, 0.9], [-0.42, 1.1], [-0.42, 2.7, 0.9]]], [0.0, 1.23, [[-0.18, 1.26], [3.72, 1.26], [-0.18, 1.96], [3.72, 1.96]]]],
		"gun": {}},
}
## versions of the same vehicles: what they are built on, name, what they weigh more. They differ in their models
const VARIANTS := {"tank_b": ["tank", "T-72B with Reactive Armour", 1200.0], "tank_p": ["tank", "T-72A with Mine Plough", 1100.0], "spg_m": ["spg", "2S3M Akatsiya", 800.0],
	"ifv_p": ["ifv", "BMP-1P Fighting Vehicle", 300.0], "apc_k": ["apc", "BTR-70K Command Car", 500.0], "truck_k": ["truck", "Ural-4320 with Canvas Tilt", 250.0]}
## side view of the hull of the T-72 between its tracks: along the vehicle (ahead is negative), height
const HULL := [[-3.26, 0.93], [-2.02, 1.42], [2.98, 1.42], [3.18, 1.28], [3.06, 0.62], [2.86, 0.47], [-2.64, 0.47]]
const TEETH := 14          ## of the sprocket of the tank, one for every link
const PLATE := 0.038       ## from the pins of the track down to its sole
const DIESEL := [[0.0, 0.35], [0.25, 0.62], [0.4, 0.86], [0.55, 0.97], [0.65, 1.0], [0.8, 0.96], [1.0, 0.87], [1.06, 0.0], [2.0, 0.0]]
const PETROL := [[0.0, 0.3], [0.2, 0.72], [0.4, 0.94], [0.6, 1.0], [0.8, 0.98], [1.0, 0.9], [1.07, 0.0], [2.0, 0.0]]
## what rolling costs as a share of the weight: wheels and tracks, on a firm way and on soil or grass
const FIRM := {true: 0.022, false: 0.015}
const SOFT := {true: 0.045, false: 0.05}
## optional: is the way firm (road, yard) at this place of the map? Without it only the road to the plant is
static var firm: Callable

var kind := "tank"
var spec := ""
var t := {}                ## the entry of TYPES
## what the driver does
var throttle := 0.0        ## -1 back .. 1 ahead
var steer := 0.0           ## -1 right .. 1 left
var brake := 0.0
var aim_at := Vector3.INF  ## world point the gun follows
var crewed := false
var bare := false          ## the open chassis with its transmission. Hull, turret and gun are a shell over it that comes off. Set it before adding the node
var shell: Node3D          ## that shell
## what the machine does
var speed := 0.0           ## m/s, positive ahead
var rpm := 0.0
var gear := 1              ## -1 reverse, 1.. forward
var load_now := 0.0        ## 0..1 how hard the engine works
var reload := 0.0
var rounds := 0
var slip := 0.0            ## 0..1 wheels turning faster than the ground
var torque_k := 1.0        ## better engines from the design bureau
var reload_k := 1.0
var wheels := []
var belt := [0.0, 0.0]     ## metres each side has run, left and right
var low_range := false     ## the second range of the transfer box is in
var gun := {}
var turret: Node3D
var barrel: Node3D
var model: Node3D
var _gun_off := Vector3.ZERO
var _gun_yaw := 0.0
var _gun_pitch := 0.0
var _recoil := 0.0
var _shift_t := 0.0
var _hold_gear := 0.0
var _steer := 0.0
var _side_v := [0.0, 0.0]  ## surface speed of each side
var _mm := [null, null]
var _buf := [PackedFloat32Array(), PackedFloat32Array()]
var _links := [0, 0]
var _drawn := Transform3D.IDENTITY
var _rest := 0.0
var phase := [0.0, 0.0]    ## links each side has run
var _sag := [0.2, 0.2]
var _wrap := [0.0, 0.0]    ## where the track meets the sprocket
var _exclude: Array[RID] = []
var _was := Transform3D.IDENTITY
var _contacts := []        ## wheels and the track between them
var _spans := []           ## the track between two neighbours
var _ray := PhysicsRayQueryParameters3D.new()
var _look := PhysicsRayQueryParameters3D.new()
var _gun_shape: CollisionShape3D
var _shell_shapes: Array[CollisionShape3D] = []   ## what only the body over the open chassis has
var _anchor := Vector3.INF ## where the brakes hold
var _air := 0.0            ## seconds without ground
var _fall := 0.0
var _quiet := 0.0          ## until the next bump may be reported
var _rolling := 0.02       ## what rolling costs on the ground below
var _look_down := 0.0
var _scrub := 0.0          ## force that the tracks lose in a bend


## The numbers of a vehicle or of a version of it.
static func entry(id: String) -> Dictionary:
	if not VARIANTS.has(id):
		return TYPES[id]
	var v: Array = VARIANTS[id]
	var e: Dictionary = TYPES[v[0]].duplicate()
	e.name = v[1]
	e.mass += v[2]
	e.inertia = e.inertia.map(func(x: float) -> float: return x * e.mass / TYPES[v[0]].mass)
	return e


static func create(id: String, paint_spec := "") -> Rover:
	var r := Rover.new()
	r.kind = id
	r.spec = paint_spec
	r.t = entry(id)
	r.gun = r.t.gun
	r.rounds = int(r.gun.get("belt", 1))
	return r


func _ready() -> void:
	mass = t.mass
	collision_layer = 2
	collision_mask = 1 | 2 | Arena.LIMITS
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, t.com, 0.0)
	linear_damp = 0.0
	angular_damp = 0.4
	can_sleep = false
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35
	physics_material_override = pm
	contact_monitor = true
	max_contacts_reported = 4
	inertia = Vector3(t.inertia[0], t.inertia[1], t.inertia[2])   # as the weight is really spread, whatever the collision shapes are
	# otherwise the engine adds its default damping, which takes a tenth of the speed every second
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	_make_shapes()
	model = Models.make("chassis" if bare else kind + "_drive", spec)
	model.top_level = true   # drawn between two physics steps
	add_child(model)
	if bare:
		shell = Models.make("tank_body", spec)
		model.add_child(shell)
	_was = global_transform
	turret = (shell if shell else model).find_child("turret")
	barrel = (shell if shell else model).find_child("barrel")
	if barrel and turret:
		_gun_off = barrel.position - turret.position
		_move_gun_shape()
	_exclude = [get_rid()]
	_ray.collision_mask = 1
	_ray.exclude = _exclude
	_look.collision_mask = 1 | 2
	_look.exclude = _exclude
	for n: Node3D in model.find_children("*", "MeshInstance3D", true, false):
		var id := String(n.name)
		if id.begins_with("wheel_") or id.begins_with("cog_"):
			var cog := id.begins_with("cog_")
			wheels.append({"n": n, "cog": cog, "side": 0 if n.position.x < 0 else 1, "p": n.position, "r": _radius(cog, n.position.z), "c": 0.0, "body": null,
				"sprocket": cog and (n.position.z < 0.0) == t.get("ahead", false),
				"load": 0.0, "touch": false, "ang": 0.0, "steer": 0.0, "drive": t.tracked or t.get("awd", false) or n.position.z > 0.0, "at": Vector3.ZERO, "push": Vector3.UP, "y": n.position.y})
			(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif id.begins_with("track_"):
			n.visible = false
	var sprung := wheels.filter(func(w: Dictionary) -> bool: return not w.cog).size()
	# in a bend all wheels turn around one point beside the axles that do not steer
	var back := 0.0
	var first := 0.0
	var fixed := 0
	for w: Dictionary in wheels:
		first = minf(first, w.p.z)
		if w.p.z > 0.0:
			back += w.p.z
			fixed += 1
	back /= maxi(1, fixed)
	for w: Dictionary in wheels:
		w.down = float(t.droop)
		w.up = float(t.bump)
		w.k = mass * G / sprung / w.down
		w.m = mass / sprung
		w.d = 0.8 * sqrt(w.k * w.m)
		w.steer_k = 0.0
		if w.cog:  # sprocket and idler are bolted to the hull: they only carry when the nose hits something
			w.down = 0.02
			w.up = 0.12
			w.k = mass * G / 4.0 / 0.045
			w.m = mass / 4.0
			w.d = 0.5 * sqrt(w.k * w.m)
		elif not t.tracked and w.p.z < 0.0:
			w.steer_k = (back - w.p.z) / (back - first)
		# the edge of the wheel, as [across in metres, along in radii]; double wheels feel both tyres
		w.rays = [[0.0, 0.0], [0.0, -0.72], [0.0, 0.72]]
		if t.tracked and not w.cog:
			w.rays = [[-t.across, 0.0], [t.across, 0.0], [0.0, -0.75], [0.0, 0.75]]
		elif t.tracked:   # the idler has to feel a wall as soon as the track touches it, or it would sink in
			w.rays = [[0.0, 0.0], [0.0, -0.72], [0.0, 0.72], [0.0, -0.96], [0.0, 0.96]]
	_contacts = wheels.duplicate()
	if t.tracked:
		wheels.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.p.z < b.p.z)
		_make_spans()
		_make_tracks()
	rpm = t.idle
	if bare:
		model.add_child(Chassis.create(self))


func _shape(s: Shape3D, at := Vector3.ZERO) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	c.shape = s
	c.position = at
	add_child(c)
	return c


func _hull_of(pts: PackedVector3Array) -> CollisionShape3D:
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	return _shape(s)


## The vehicle as it looks: hull with its sloped nose, the tracks with the boxes above them, the round turret, the gun.
func _make_shapes() -> void:
	for q: Array in t.solids:
		for s: float in ([1.0] if q[0] == 0.0 else [-1.0, 1.0]):
			var pts := PackedVector3Array()
			for p: Array in q[2]:
				var x: float = p[2] if p.size() > 2 else q[1]
				pts.append(Vector3(s * x, p[1], p[0]))
				pts.append(Vector3(-x if q[0] == 0.0 else s * q[0], p[1], p[0]))
			_hull_of(pts)
	if t.has("bins"):
		for s: float in [-1.0, 1.0]:
			var box := BoxShape3D.new()
			box.size = t.bins[0]
			_shell_shapes.append(_shape(box, t.bins[1] * Vector3(s, 1, 1)))
	if t.has("dome"):
		var pts := PackedVector3Array()
		for r: Array in t.dome[2]:
			for k in 12:
				var a := TAU * k / 12.0
				pts.append(Vector3(cos(a) * r[0], r[1], float(t.dome[0]) + sin(a) * r[0] * t.dome[1]))
		_shell_shapes.append(_hull_of(pts))
	if t.tracked:
		var tube := CapsuleShape3D.new()
		tube.radius = 0.12
		tube.height = float(gun.tip) - 0.7
		_gun_shape = _shape(tube)
		_shell_shapes.append(_gun_shape)


## Puts the body on the bare chassis or takes it off, also for collisions.
func dress(on: bool) -> void:
	shell.visible = on
	for c in _shell_shapes:
		c.disabled = not on or c == _gun_shape   # the gun follows as soon as nothing is in its way


func _radius(cog: bool, z: float) -> float:
	return t.cogs[0 if z < 0.0 else 1] + 0.035 if cog else float(t.r)


## The track hangs between its wheels and carries there too: on an edge, a log or a crest that would
## otherwise stand up between two of them. The sloping runs at both ends make it climb.
func _make_spans() -> void:
	for side in 2:
		var list := wheels.filter(func(w: Dictionary) -> bool: return w.side == side)
		for i in list.size() - 1:
			for u: float in ([0.35, 0.7] if i == 0 or i == list.size() - 2 else [0.5]):
				_spans.append({"a": list[i], "b": list[i + 1], "u": u, "side": side, "x": list[i].p.x, "load": 0.0, "touch": false, "steer_k": 0.0, "steer": 0.0, "drive": true,
					"at": Vector3.ZERO, "push": Vector3.UP, "body": null, "k": mass * G / 10.0 / 0.07, "m": mass / 10.0, "d": 0.6 * sqrt(mass * G / 10.0 / 0.07 * mass / 10.0)})
	_contacts.append_array(_spans)


## Puts the vehicle down on its wheels.
func place(at: Vector3, yaw: float) -> void:
	transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.12, 0))
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_was = transform


static func torque_at(x: float, curve := DIESEL) -> float:
	for i in curve.size() - 1:
		if x <= curve[i + 1][0]:
			return remap(x, curve[i][0], curve[i + 1][0], curve[i][1], curve[i + 1][1])
	return 0.0


# ================================================================== driving ==
func _physics_process(dt: float) -> void:
	_was = global_transform
	if freeze:
		return
	var xf := global_transform
	var fwd := -xf.basis.z
	speed = linear_velocity.dot(fwd)
	var space := get_world_3d().direct_space_state
	var total := 0.0
	var side_load := [0.0, 0.0]
	for w: Dictionary in wheels:
		_feel(w, xf, space)
	for w: Dictionary in _spans:
		_feel_span(w, xf, space)
	for w: Dictionary in _contacts:
		total += w.load
		side_load[w.side] += w.load
	_quiet -= dt
	if total <= 0.0:
		_air += dt
		_fall = maxf(0.0, -linear_velocity.y)
	else:
		if _air > 0.15 and _fall > 1.0:
			landed.emit(_fall)
		_air = 0.0
	_look_down -= dt
	if _look_down <= 0.0:
		_look_down = 0.25
		_feel_ground(space)
	var power := _drivetrain(dt, total)
	_grip(dt, xf, power, side_load)
	apply_central_force(-linear_velocity * linear_velocity.length() * 3.2)
	if global_position.y < Geo.WATER + 1.0 and Geo.outside(Geo.v2(global_position)) < 0.0:   # wading: the water holds it back
		var deep := clampf(Geo.WATER + 0.9 - global_position.y, 0.0, 1.5)
		apply_central_force(-linear_velocity * mass * deep * 0.9)
	_aim(dt)
	reload = maxf(0.0, reload - dt)
	_recoil = move_toward(_recoil, 0.0, dt * 1.1)


## Soil and grass hold wheels and tracks back, a road or a yard does not.
func _feel_ground(space: PhysicsDirectSpaceState3D) -> void:
	_ray.from = global_position + Vector3(0, 1, 0)
	_ray.to = global_position - Vector3(0, 1.5, 0)
	var hit := space.intersect_ray(_ray)
	if hit.is_empty():
		return
	var p := Geo.v2(global_position)
	var hard: bool = not hit.collider.has_meta("ground") or (firm.call(p) if firm.is_valid() else Geo.road_distance(p) < 4.5)
	_rolling = (FIRM if hard else SOFT)[t.tracked]


## Suspension: finds how far the ground pushes the wheel up and carries the hull on its spring.
func _feel(w: Dictionary, xf: Transform3D, space: PhysicsDirectSpaceState3D) -> void:
	var up := xf.basis.y
	var r: float = w.r
	var low: float = w.p.y - w.down
	var need := -10.0
	var at := Vector3.ZERO
	var same := 0
	var lift := 0.75
	var rays: Array = w.rays
	for i in (1 if w.cog and absf(speed) < 0.2 and absf(throttle) < 0.05 else rays.size()):
		var k: float = rays[i][1]
		var from := xf * Vector3(w.p.x + rays[i][0], w.p.y + lift, w.p.z + k * r)
		_ray.from = from
		_ray.to = from - up * (lift + r + w.down + 0.05)
		var hit := space.intersect_ray(_ray)
		if hit.is_empty():
			continue
		var y: float = w.p.y + lift - from.distance_to(hit.position) + r * sqrt(1.0 - k * k)
		if same > 0 and absf(y - need) < 0.012:   # both tyres stand on it
			at = (at * same + hit.position) / (same + 1)
			same += 1
			need = maxf(need, y)
		elif y > need:
			need = y
			at = hit.position
			same = 1
			w.body = hit.collider as RigidBody3D
	var c: float = need - low
	w.touch = c > 0.0
	if not w.touch:
		w.load = 0.0
		w.c = move_toward(w.c, 0.0, 0.04)
		w.y = low + w.c
		return
	var most: float = w.down + w.up
	var hub := xf * Vector3(w.p.x, low + minf(c, most), w.p.z)
	var away := hub - at   # against an edge the wheel is pushed back as well as up
	var n := (away - xf.basis.x * away.dot(xf.basis.x)).normalized()
	if n.dot(up) < 0.35:
		n = (n + up).normalized()
	var v := _velocity_at(at)
	var f: float = w.k * minf(c, most) + maxf(0.0, c - most) * w.k * 5.0 - v.dot(n) * w.d
	w.load = clampf(f, 0.0, w.m * G * 4.5)
	w.c = minf(c, most)
	w.y = low + w.c
	w.at = at
	w.push = n
	_press(w)


## Carries the vehicle at a contact, and presses on what lies there when it can move.
func _press(w: Dictionary) -> void:
	var f: Vector3 = w.push * w.load
	apply_force(f, w.at - global_position)
	if is_instance_valid(w.body):
		w.body.apply_force(-f.limit_length(w.body.mass * 120.0), w.at - w.body.global_position)


## The track between two wheels: what stands higher than the line between them pushes it in.
func _feel_span(w: Dictionary, xf: Transform3D, space: PhysicsDirectSpaceState3D) -> void:
	var a: Dictionary = w.a
	var b: Dictionary = w.b
	var p := Vector3(w.x, a.y - a.r, a.p.z)
	var q := Vector3(w.x, b.y - b.r, b.p.z)
	var o := p.lerp(q, w.u)
	_ray.from = xf * (o + Vector3(0, 0.7, 0))
	_ray.to = xf * o
	var hit := space.intersect_ray(_ray)
	w.touch = not hit.is_empty()
	w.load = 0.0
	if not w.touch:
		return
	var along := q - p
	var n := xf.basis * Vector3(0, along.z, -along.y).normalized()
	var deep: float = _ray.to.distance_to(hit.position) * n.dot(xf.basis.y) - 0.02
	if deep <= 0.0:   # level ground, the wheels carry
		return
	w.at = hit.position
	w.push = n
	w.body = hit.collider as RigidBody3D
	w.load = clampf(w.k * minf(deep, 0.25) - _velocity_at(w.at).dot(n) * w.d, 0.0, w.m * G * 5.0)
	_press(w)


## Hard contacts of the hull, for sound and shaking.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _quiet > 0.0:
		return
	var most := 0.0
	var where := Vector3.ZERO
	for i in state.get_contact_count():
		var hard := state.get_contact_impulse(i).length() / mass
		if hard > most:
			most = hard
			where = state.get_contact_collider_position(i)
	if most > 0.5:
		_quiet = 0.4
		bumped.emit.call_deferred(most, where)


func _velocity_at(p: Vector3) -> Vector3:
	return linear_velocity + angular_velocity.cross(p - (global_transform * center_of_mass))


## Engine and gearbox. Returns the force at the ground in newtons, positive ahead.
func _drivetrain(dt: float, total: float) -> float:
	var r: float = t.get("drive_r", t.r)
	var want := throttle
	var roll: float = (_side_v[0] + _side_v[1]) * 0.5
	var braking := brake
	# pushing against the movement brakes first, then the gearbox changes direction
	if want > 0.05 and gear < 0:
		if speed < -0.6:
			braking = maxf(braking, want)
			want = 0.0
		else:
			_shift_to(1)
	elif want < -0.05 and gear > 0:
		if speed > 0.6:
			braking = maxf(braking, -want)
			want = 0.0
		else:
			_shift_to(-1)
	if absf(want) < 0.05 and absf(speed) < 0.8 and absf(steer) < 0.05:
		braking = 1.0   # the driver holds the vehicle
	elif absf(want) > 0.05 and speed * signf(gear) < -0.4:   # it rolls back on a slope: stop it first, then the lowest gear
		braking = 1.0
		_shift_to(int(signf(gear)))
	set_meta("braking", braking)
	var pedal := absf(want)
	if t.tracked and absf(steer) > 0.05:
		pedal = maxf(pedal, 0.45 * absf(steer))
	var climb := global_basis.z.y * -signf(gear)   # positive uphill
	if t.has("transfer"):   # the low range for steep slopes and soft ground, chosen at a walk
		if not low_range and gear == 1 and pedal > 0.5 and speed < 1.5 and climb > 0.2:
			low_range = true
		elif low_range and (gear < 0 or climb < 0.1 and speed > 2.5):
			low_range = false
	var ratio: float = _ratio(gear)
	var wheel_rpm: float = absf(roll) / r * ratio * 9.549
	var red: float = t.red
	var idle: float = t.idle
	var stall := lerpf(idle, red * 0.6, pedal)
	_hold_gear -= dt
	var torque := 0.0
	if _shift_t > 0.0:   # between two gears: no drive, the engine falls to the speed of the next gear
		_shift_t -= dt
		rpm = lerpf(rpm, maxf(idle, wheel_rpm), minf(1.0, dt * 6.0))
		load_now = move_toward(load_now, 0.1, dt * 6.0)
	else:
		# while the vehicle pulls away the clutch slips, the engine keeps its speed
		rpm = lerpf(rpm, maxf(wheel_rpm, stall), minf(1.0, dt * (5.0 if wheel_rpm < stall else 14.0)))
		if absf(want) > 0.05:
			torque = float(t.torque) * torque_k * torque_at(rpm / red, t.curve) * pedal * signf(want)
		elif wheel_rpm > idle and absf(speed) > 0.5:   # the engine brakes
			torque = -0.16 * float(t.torque) * wheel_rpm / red * signf(speed)
		load_now = move_toward(load_now, pedal, dt * 4.0)
		if gear > 0 and _hold_gear <= 0.0:
			if rpm > lerpf(0.58, 0.95, pedal) * red and gear < t.gears.size() and wheel_rpm > stall * 0.9 and _pulls(gear + 1, pedal, climb, wheel_rpm):
				_shift_to(gear + 1)
			elif gear > 1 and wheel_rpm * t.gears[gear - 2] / t.gears[gear - 1] < lerpf(0.42, 0.82, pedal) * red:
				# on a slope straight to a gear that carries it, or it would stand before it gets there one by one
				var g := gear - 1
				while g > 1 and not _pulls(g, pedal, climb, wheel_rpm) and wheel_rpm * t.gears[g - 2] / t.gears[gear - 1] < 0.95 * red:
					g -= 1
				_shift_to(g)
	slip = clampf(absf(roll - speed) / 4.0, 0.0, 1.0) if total > 0.0 else 1.0
	return torque * ratio * 0.86 / r


## All gears between the engine and the wheels.
func _ratio(g: int) -> float:
	return (t.back if g < 0 else t.gears[g - 1]) * float(t.final) * (t.transfer if low_range else 1.0)


## Would that gear carry the vehicle up this slope?
func _pulls(g: int, pedal: float, climb: float, wheel_rpm: float) -> bool:
	if pedal < 0.1 or climb < 0.03:
		return true
	var x: float = wheel_rpm * t.gears[g - 1] / t.gears[gear - 1] / t.red
	return float(t.torque) * torque_k * torque_at(x, t.curve) * _ratio(g) * 0.86 / float(t.get("drive_r", t.r)) > mass * G * (climb + _rolling)


func _shift_to(g: int) -> void:
	if g == gear:
		return
	gear = g
	_shift_t = t.shift
	_hold_gear = 0.9
	shifted.emit(g)


## How fast the tracks can turn the hull, in radians a second. Each side has a gearbox of its own: in a bend the inner one
## runs a gear lower, the last bit is done with its brake. In the lowest gears the hull turns around the braked track.
func _turn_rate() -> float:
	var v := absf(speed)
	var geared := 0.0
	if gear > 1:
		var i: float = t.gears[gear - 2] / t.gears[gear - 1]
		geared = v * 2.0 / float(t.tread) * (i - 1.0) / (i + 1.0) * 1.5
	var around: float = float(t.spin) * (1.0 - smoothstep(0.0, 5.0, v) * 0.5)
	return minf(maxf(geared, around), 0.5 * G / maxf(1.0, v))   # faster it would slide away or tip


## Turns drive, brakes and side grip into forces at every wheel.
func _grip(dt: float, xf: Transform3D, drive: float, side_load: Array) -> void:
	var up := xf.basis.y
	var braking: float = get_meta("braking", 0.0)
	var sides := [drive * 0.5, drive * 0.5]
	var grip: float = t.grip
	if t.tracked:
		# steering: one side pulls harder than the other until the hull turns as fast as the driver asks
		_steer = move_toward(_steer, steer, dt * 3.5)
		var rate := angular_velocity.dot(up)
		var ask := _steer * _turn_rate()
		var most: float = grip * mass * G * 0.46
		var diff := clampf((ask - rate) * mass * 9.0, -most, most) if absf(_steer) > 0.02 or absf(rate) > 0.02 else 0.0
		sides[0] -= diff
		sides[1] += diff
		# the tracks scrub sideways over the ground, and that costs speed
		_scrub = absf(diff) * 0.14 * clampf(speed / 2.0, -1.0, 1.0) * absf(_steer)
		sides[0] -= _scrub
		sides[1] -= _scrub
	else:
		var lock: float = float(t.lock) * lerpf(1.0, 0.24, clampf(absf(speed) / 19.0, 0.0, 1.0))
		_steer = move_toward(_steer, steer * lock, dt * 1.5)
	var roll_sum := [0.0, 0.0]
	var roll_n := [0, 0]
	for w: Dictionary in _contacts:
		if not w.touch or w.load <= 0.0:
			continue
		var turn: float = _steer * w.steer_k
		w.steer = turn
		var n: Vector3 = w.push
		var f := (-xf.basis.z).rotated(up, turn)
		f = (f - n * f.dot(n)).normalized()
		var s := f.cross(n)
		var v := _velocity_at(w.at)
		var vf := v.dot(f)
		var vs := v.dot(s)
		var share: float = w.load / maxf(1.0, side_load[w.side])
		var lm: float = minf(w.load / G, w.m * 2.0)
		var most: float = grip * w.load
		var long: float = sides[w.side] * share if w.drive or t.tracked else 0.0
		if not t.tracked and w.drive:
			var driven := 0.0
			for o: Dictionary in wheels:
				if o.drive and o.side == w.side:
					driven += o.load
			long = sides[w.side] * w.load / maxf(1.0, driven)
		if braking > 0.0:
			var stop: float = most * braking * float(t.get("brakes", 1.0))
			long += clampf(-vf * lm / dt * 0.4, -stop, stop)
		long -= clampf(vf * 60.0, -1.0, 1.0) * w.load * _rolling
		var lat := clampf(-vs * lm / dt * (0.22 if t.tracked else 0.3), -w.load * t.slide, w.load * t.slide)
		var want := Vector2(long, lat)
		var spin := maxf(0.0, want.length() - most)
		if spin > 0.0:
			want *= most / want.length()
		var along := vf + signf(long) * minf(4.0, spin / mass * 2.0) * float(absf(long) > most * 0.9)
		roll_sum[w.side] += along
		roll_n[w.side] += 1
		apply_force(f * want.x + s * want.y, w.at - global_position)
	_hold(braking, up, roll_n[0] + roll_n[1] > 3)
	for i in 2:
		var to: float = roll_sum[i] / roll_n[i] if roll_n[i] > 0 else _side_v[i] + drive / mass * dt * 3.0
		_side_v[i] = lerpf(_side_v[i], clampf(to, -24.0, 32.0), minf(1.0, dt * 16.0))
		belt[i] += _side_v[i] * dt


## Brakes only take speed away, so a parked vehicle would creep down a slope. Standing still it is tied to its place.
func _hold(braking: float, up: Vector3, grounded: bool) -> void:
	if braking < 0.99 or not grounded or absf(_steer) > 0.02 or linear_velocity.length() > 0.3:
		_anchor = Vector3.INF
		return
	if not _anchor.is_finite():
		_anchor = global_position
	var pull := _anchor - global_position
	pull -= up * pull.dot(up)
	if pull.length() > 0.3:   # too steep, it slides
		_anchor = Vector3.INF
		return
	apply_central_force((pull * mass * 120.0).limit_length(mass * G * float(t.grip) * 0.8))


# ================================================================== the gun ==
## Holds the gun straight ahead. It still lifts before it digs into the ground.
func rest_gun() -> void:
	aim_at = global_transform * (turret.position + _gun_off + Vector3(0, 0, -60))


## True when the barrel would touch something in this direction.
func _blocked(yaw: float, pitch: float) -> bool:
	var b := global_basis * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var at := global_transform * (turret.position + Basis(Vector3.UP, yaw) * _gun_off)
	_look.from = at - b.z * 1.2
	_look.to = at - b.z * (float(gun.tip) + 0.25)
	return not get_world_3d().direct_space_state.intersect_ray(_look).is_empty()


func _aim(dt: float) -> void:
	if turret == null or barrel == null or not aim_at.is_finite() or (shell and not shell.visible):
		return
	if _gun_shape and _gun_shape.disabled and not _blocked(_gun_yaw, _gun_pitch):
		_gun_shape.disabled = false
	var local := global_transform.affine_inverse() * aim_at - turret.position
	var yaw := atan2(-local.x, -local.z)
	var turned := wrapf(_gun_yaw + clampf(angle_difference(_gun_yaw, yaw), -t.turn * dt, t.turn * dt), -PI, PI)
	var flat := Vector2(local.x, local.z).length()
	var pitch := atan2(local.y - _gun_off.y, maxf(2.0, flat))
	if gun.kind == "howitzer":
		pitch = lob(flat).x
	var quick: float = t.aim
	if _gun_shape:
		# the long barrel stops at a wall, and the gunner lifts it before it digs into the ground
		if _blocked(turned, _gun_pitch):
			turned = _gun_yaw
		if _blocked(_gun_yaw, _gun_pitch - 0.05):
			pitch = t.high
			quick *= 2.5
		elif pitch < _gun_pitch and _blocked(_gun_yaw, _gun_pitch - 0.1):
			pitch = _gun_pitch
	_gun_yaw = turned
	_gun_pitch += clampf(clampf(pitch, t.low, t.high) - _gun_pitch, -quick * dt, quick * dt)
	_move_gun_shape()


func _move_gun_shape() -> void:
	if _gun_shape == null:
		return
	var b := Basis(Vector3.UP, _gun_yaw)
	var to := b * Basis(Vector3.RIGHT, _gun_pitch)
	var mid := turret.position + b * _gun_off - to.z * (float(gun.tip) + 0.7) * 0.5
	if _gun_shape.position.distance_to(mid) > 0.004:
		_gun_shape.transform = Transform3D(to * Basis(Vector3.RIGHT, PI * 0.5), mid)


## Elevation and muzzle speed that drop a howitzer shell at a distance. Near targets get a flatter shot.
static func lob(d: float) -> Vector2:
	var a := clampf(remap(d, 25.0, 320.0, 0.14, 0.78), 0.14, 0.82)
	return Vector2(a, sqrt(G * maxf(20.0, d) / sin(2.0 * a)))


## Degrees between the gun and the point it should hit.
func aim_error() -> float:
	if turret == null or not aim_at.is_finite():
		return 0.0
	var local := global_transform.affine_inverse() * aim_at - turret.position
	return absf(rad_to_deg(angle_difference(_gun_yaw, atan2(-local.x, -local.z))))


func muzzle() -> Transform3D:
	var b := global_basis * Basis(Vector3.UP, _gun_yaw) * Basis(Vector3.RIGHT, _gun_pitch)
	var at := global_transform * (turret.position + Basis(Vector3.UP, _gun_yaw) * _gun_off)
	return Transform3D(b, at - b.z * float(gun.tip))


func can_fire() -> bool:
	return not bare and not gun.is_empty() and reload <= 0.0


func fire() -> bool:
	if not can_fire():
		return false
	var m := muzzle()
	var dir := -m.basis.z
	reload = float(gun.reload) * (reload_k if gun.kind != "auto" else 1.0)
	if gun.has("belt"):
		rounds -= 1
		if rounds <= 0:
			rounds = gun.belt
			reload = float(gun.belt_time) * reload_k
	_recoil = minf(_recoil + (0.04 if gun.kind == "auto" else 0.6 * minf(1.0, float(gun.tip) / 4.0)), 0.75)
	apply_impulse(-dir * float(gun.kick), m.origin - global_position)
	fired.emit(m.origin, dir, gun)
	return true


# ==================================================================== looks ==
func _process(dt: float) -> void:
	model.global_transform = _was.interpolate_with(global_transform, Engine.get_physics_interpolation_fraction())
	for w: Dictionary in wheels:
		var n: Node3D = w.n
		if not t.tracked or (w.cog and not w.sprocket):   # the idler gives way, the sprocket is bolted on
			n.position.y = lerpf(n.position.y, w.y, minf(1.0, dt * 30.0))
		w.ang = fposmod(w.ang - _side_v[w.side] / (w.r - (0.03 if t.tracked else 0.0)) * dt, TAU)
		n.basis = Basis(Vector3.UP, w.steer) * Basis(Vector3.RIGHT, w.ang)
	if turret:
		turret.rotation.y = _gun_yaw
		var b := Basis(Vector3.UP, _gun_yaw)
		var tilt := b * Basis(Vector3.RIGHT, _gun_pitch)
		barrel.transform = Transform3D(tilt, turret.position + b * _gun_off + tilt.z * _recoil)
	if t.tracked:
		var still: bool = _drawn.is_equal_approx(model.global_transform) and absf(_side_v[0]) + absf(_side_v[1]) < 0.002
		_rest = _rest + dt if still else 0.0
		_drawn = model.global_transform
		if _rest < 0.5:   # parked, the tracks need no work
			for side in 2:
				_run_track(side, dt)


func _make_tracks() -> void:
	for i in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Models.mesh("track_cast" if bare else t.link)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if bare:   # the open chassis casts no shadows at all
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-2, 0, -4), Vector3(4, 2, 8))
		model.add_child(mi)
		_mm[i] = mm
		var pts := _loop(i, PackedVector2Array())
		_links[i] = int(Geo.length(pts) / float(t.pitch))
		mm.instance_count = _links[i]
		_buf[i].resize(_links[i] * 12)


## Outline of the track from the side, as it lies around the wheels right now: x = z of the vehicle, y = height.
## The lower run is a tight string that goes below the wheels and above everything that stands between them, the upper run
## hangs between the return rollers and lies on what it would sink into.
func _loop(side: int, ground: PackedVector2Array) -> PackedVector2Array:
	var list := wheels.filter(func(w: Dictionary) -> bool: return w.side == side)
	var rim: float = t.rim
	var fr: float = t.cogs[0]
	var rr: float = t.cogs[1]
	var last := list.size() - 1
	var hubs := PackedVector2Array()
	for w: Dictionary in list:
		hubs.append(Vector2(w.p.z, w.n.position.y))
	var front := hubs[0]
	var rear := hubs[last]
	var pts := PackedVector2Array()
	for i in last:
		var a := hubs[i]
		var b := hubs[i + 1]
		var ra := fr if i == 0 else rim
		var rb := rr if i == last - 1 else rim
		var leave := 0.0    # angle at which the string leaves one wheel and reaches the next, 0 = straight below the hub
		var reach := 0.0
		var run := PackedVector2Array()
		for turn in 2:
			var from := _below(a, ra, leave)
			var to := _below(b, rb, reach)
			if i == 0:
				from = _lifted(from, a.y, ground)
			elif i == last - 1:
				to = _lifted(to, b.y, ground)
			run = _string(from, to, ground)
			var u := run[1] - run[0]
			var v := run[-1] - run[-2]
			leave = atan2(u.y, maxf(u.x, 0.001))
			reach = atan2(v.y, maxf(v.x, 0.001))
			leave = clampf(leave, 0.0 if i > 0 else -1.3, 1.3 if i > 0 else 0.2)
			reach = clampf(reach, -1.3 if i < last - 1 else -0.2, 0.0 if i < last - 1 else 1.3)
		if i == 0:   # round the idler, from the top down
			for k in 9:
				pts.append(_lifted(_below(a, ra, lerpf(-PI, leave, k / 8.0)), a.y, ground))
		else:
			for k in ceili(leave / 0.2):
				pts.append(_below(a, ra, 0.2 * k))
		pts.append_array(run)
		if i < last - 1:
			var n := ceili(-reach / 0.2)
			for k in range(1, n):
				pts.append(_below(b, rb, reach * (1.0 - float(k) / n)))
		else:
			if not t.get("ahead", false):
				_wrap[side] = Geo.length(pts) - (reach - PI * 0.5) * rr   # up to the rearmost point of the sprocket
			for k in range(1, 9):
				pts.append(_lifted(_below(b, rb, lerpf(reach, PI, k / 8.0)), b.y, ground))
	if t.get("ahead", false):   # from the top of the sprocket to its foremost point
		_wrap[side] = fr * PI * 0.5
	# what is left of the track sags on top
	var wide := rear.x - front.x
	if _links[side] > 0:
		var spare := maxf(0.0, _links[side] * float(t.pitch) - Geo.length(pts) - wide)
		_sag[side] = lerpf(_sag[side], clampf(sqrt(spare * 0.375 * wide), 0.02, 0.32), 0.2)
	var wave := sin(belt[side] * 5.0) * 0.06 * minf(1.0, absf(_side_v[side]) * 0.2)
	var tops := PackedVector2Array()
	for q: Array in t.rolls:
		tops.append(Vector2(q[0], q[1] + q[2]))
	for i in range(1, last):
		tops.append(hubs[i] + Vector2(0, rim))
	_hang(pts, rear + Vector2(0, rr), front + Vector2(0, fr), tops, _sag[side] * (1.0 + wave) / (wide * wide) * (1.0 + 0.6 * t.rolls.size()))
	pts.append(pts[0])
	return pts


## The upper run from b at the back to a at the front. It lies on every roller and wheel it would sink into.
static func _hang(pts: PackedVector2Array, b: Vector2, a: Vector2, tops: PackedVector2Array, sag: float) -> void:
	var span := b.x - a.x
	var deep := sag * span * span
	var on := Vector2.ZERO
	var most := 0.002
	for top in tops:
		if top.x > a.x + 0.05 and top.x < b.x - 0.05:
			var u := (top.x - a.x) / span
			var over := top.y - lerpf(a.y, b.y, u) + 4.0 * deep * u * (1.0 - u)
			if over > most:
				most = over
				on = top
	if on != Vector2.ZERO:
		_hang(pts, b, on, tops, sag)
		pts.append(on)
		_hang(pts, on, a, tops, sag)
		return
	var n := ceili(span / 0.3)
	for k in range(1, n):
		var u := float(k) / n
		pts.append(Vector2(lerpf(b.x, a.x, u), lerpf(b.y, a.y, u) - 4.0 * deep * u * (1.0 - u)))


static func _below(hub: Vector2, r: float, a: float) -> Vector2:
	return hub + Vector2(sin(a), -cos(a)) * r


## The lower half of the way round a wheel gives way where the ground presses it in.
static func _lifted(p: Vector2, hub: float, ground: PackedVector2Array) -> Vector2:
	if p.y < hub:
		for i in range(1, ground.size()):
			if ground[i].x >= p.x:
				var k := clampf((p.x - ground[i - 1].x) / maxf(0.001, ground[i].x - ground[i - 1].x), 0.0, 1.0)
				p.y = clampf(lerpf(ground[i - 1].y, ground[i].y, k), p.y, hub)
				break
	return p


## Shortest way from a to b that stays above the ground.
static func _string(a: Vector2, b: Vector2, ground: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	for g in ground:
		if g.x > a.x + 0.01 and g.x < b.x - 0.01:
			_tighten(out, g)
	_tighten(out, b)
	return out


static func _tighten(out: PackedVector2Array, p: Vector2) -> void:
	while out.size() > 1 and (out[-1] - out[-2]).cross(p - out[-2]) >= 0.0:
		out.remove_at(out.size() - 1)
	out.append(p)


## Height of the ground below one track, in the picture being drawn: x = z of the vehicle, y = where the pins may lie.
func _ground_line(side: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var x: float = float(t.tread) * (-0.5 if side == 0 else 0.5)
	var xf := model.global_transform
	var space := get_world_3d().direct_space_state
	var ends: Array = wheels.filter(func(w: Dictionary) -> bool: return w.cog and w.side == side).map(func(w: Dictionary) -> float: return w.p.z)
	var from: float = ends.min() - 0.3
	var old := Vector2(from, _ground_at(x, from, xf, space))
	var rise := 0.0
	out.append(old)
	for i in ceili((ends.max() + 0.3 - from) / 0.2):
		var z := from + 0.2 + i * 0.2
		var p := Vector2(z, _ground_at(x, z, xf, space))
		var d := p.y - old.y
		if absf(d) > 0.035 and absf(d - rise) > 0.035:   # an edge: find out where its upper side ends
			var high := old if d < 0.0 else p
			var low := p if d < 0.0 else old
			for k in 4:
				var m := (high.x + low.x) * 0.5
				var q := Vector2(m, _ground_at(x, m, xf, space))
				if q.y > high.y - minf(absf(d) * 0.5, 0.02 + absf(m - high.x) * 0.6):   # the upper side may slope
					high = q
				else:
					low = q
			# room for the thickness of the track beside the edge as well, and for links that bend over it
			high.y += 0.035
			var beside := Vector2(clampf(high.x + signf(low.x - high.x) * (PLATE + 0.03), old.x, p.x), high.y)
			out.append_array([high, beside] if d < 0.0 else [beside, high])
		out.append(p)
		rise = d
		old = p
	return out


func _ground_at(x: float, z: float, xf: Transform3D, space: PhysicsDirectSpaceState3D) -> float:
	var y := -1.0
	for e: float in [-t.across, t.across]:
		_ray.from = xf * Vector3(x + e, 1.05, z)
		_ray.to = xf * Vector3(x + e, -0.4, z)
		var hit := space.intersect_ray(_ray)
		if not hit.is_empty():
			y = maxf(y, 1.05 - _ray.from.distance_to(hit.position))
	return y + PLATE


## Puts the wheels of one side on the ground as it is in this picture, and not as it was one physics step ago.
func _set_wheels(side: int, ground: PackedVector2Array, dt: float) -> void:
	for w: Dictionary in wheels:
		if w.side != side or w.cog:
			continue
		var r: float = t.rim
		var low: float = w.p.y - w.down
		var y: float = low
		for g in ground:
			var d := absf(g.x - w.p.z)
			if d < r:
				y = maxf(y, g.y + sqrt(r * r - d * d))
		y = minf(y, low + float(w.down) + float(w.up))
		w.n.position.y = maxf(y, lerpf(w.n.position.y, y, minf(1.0, dt * 18.0)))


func _run_track(side: int, dt: float) -> void:
	var ground := _ground_line(side)
	_set_wheels(side, ground, dt)
	var pts := _loop(side, ground)
	var n: int = _links[side]
	var lens := PackedFloat32Array()
	var total := 0.0
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		lens.append(l)
		total += l
	var step := total / n
	# counted in links, so the track does not jump when its length changes. The lower run stays on the ground
	phase[side] += _side_v[side] * dt / step
	var s := fposmod(_wrap[side] + (phase[side] - 0.5) * step, step)
	var pins := PackedVector2Array()
	var seg := 0
	var acc := 0.0
	for i in n:
		var d := s + i * step
		while seg < lens.size() - 1 and d > acc + lens[seg]:
			acc += lens[seg]
			seg += 1
		pins.append(pts[seg].lerp(pts[seg + 1], (d - acc) / maxf(0.0001, lens[seg])))
	var x: float = float(t.tread) * (-0.5 if side == 0 else 0.5)
	var pitch: float = t.pitch
	var buf: PackedFloat32Array = _buf[side]
	for i in n:   # every link reaches from one pin to the next
		var a := pins[i]
		var b := pins[(i + 1) % n]
		var dir := (b - a) / pitch
		var up := dir.normalized()
		# link axes: x across, z along the run, y towards the wheels
		var o := i * 12
		buf[o] = 1.0
		buf[o + 1] = 0.0
		buf[o + 2] = 0.0
		buf[o + 3] = x
		buf[o + 4] = 0.0
		buf[o + 5] = up.x
		buf[o + 6] = dir.y
		buf[o + 7] = (a.y + b.y) * 0.5
		buf[o + 8] = 0.0
		buf[o + 9] = -up.y
		buf[o + 10] = dir.x
		buf[o + 11] = (a.x + b.x) * 0.5
	_buf[side] = buf
	_mm[side].buffer = buf
	for w: Dictionary in wheels:   # a tooth of the sprocket for every link
		if w.side == side and w.sprocket:
			w.ang = sprocket_angle(side)
			w.n.basis = Basis(Vector3.RIGHT, fposmod(w.ang, TAU))


## Not wrapped, so the gears that hang on it can follow with their own ratio.
func sprocket_angle(side: int) -> float:
	return (0.0 if t.get("ahead", false) else PI) - (phase[side] + (0.0 if bare else 0.5)) * TAU / float(t.teeth)


## Engine, tracks and turret as the driver hears them.
func sing() -> void:
	var x: float = (rpm - float(t.idle)) / (float(t.red) - float(t.idle))
	Sfx.machine("engine_heavy" if t.tracked else "engine_light", 0.34 + 0.3 * load_now + 0.16 * x, 0.55 + 0.95 * x)
	var v := absf(speed)
	Sfx.machine("tracks" if t.tracked else "tyres", clampf(v / 11.0, 0.0, 1.0) * 0.4, 0.45 + v * 0.075)
	Sfx.machine("turret", 0.14 if turret != null and aim_error() > 1.5 else 0.0, 1.0)


static func hush() -> void:
	for id: String in ["engine_heavy", "engine_light", "tracks", "tyres", "turret"]:
		Sfx.machine(id, 0.0)


# ================================================================ autopilot ==
## Steers along a list of points. Returns true when the last one is reached.
func follow(path: PackedVector3Array, index: Array, cruise: float) -> bool:
	if index[0] >= path.size():
		throttle = 0.0
		steer = 0.0
		brake = 1.0
		return true
	var to := path[index[0]] - global_position
	to.y = 0.0
	var last: bool = index[0] == path.size() - 1
	if to.length() < (1.5 if last else 4.0):
		index[0] += 1
		return false
	var off := angle_difference(atan2(global_basis.z.x, global_basis.z.z), atan2(-to.x, -to.z))
	steer = clampf(off * 2.4, -1.0, 1.0)
	var v := cruise * clampf(1.2 - absf(off), 0.25, 1.0)
	if last:
		v = minf(v, sqrt(to.length() * 2.0))
	throttle = clampf((v - speed) * 0.55 + 0.12, 0.0, 1.0)
	brake = clampf((speed - v - 1.0) * 0.4, 0.0, 1.0)
	return false
