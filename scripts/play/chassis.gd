class_name Chassis
extends Node
## The open inside of the bare tank: turns engine, gearbox, steering drums and final drives, tilts the swing arms
## and puts a hull around it: the body of the T-72, a see-through box, or none. Model: tools/blender/chassis.py.
##
## Everything from the gearbox to the sprockets turns with the true ratio of its teeth, so the gears stay in mesh.
## The engine side is slowed down by the ratio the physics have on top of that; nobody could follow 2000 turns.

## teeth on the shaft from the clutch and on the main shaft; the gear in the model, and the sleeve that couples it
const PAIRS := {-1: ["r", 8, 35, 0, -1.0], 1: ["1", 8, 48, 0, 1.0], 2: ["2", 13, 43, 1, -1.0], 3: ["3", 16, 40, 1, 1.0], 4: ["4", 18, 38, 2, -1.0], 5: ["5", 23, 33, 2, 1.0],
	6: ["6", 27, 29, 3, -1.0], 7: ["7", 32, 24, 3, 1.0]}
const BACK := 12           ## teeth of the gear that turns the movement round
const FINAL := 45.0 / 27.0
const SLIDE := 0.030
const ARM := 0.30
enum {BODY, GLASS, OPEN}

var tank: Rover
var _parts := {}
var _sleeves := []
var _old := [0.0, 0.0]     ## sprocket angles in the last picture
var _crank := 0.0
var _in := 0.0             ## shaft from the clutch
var _in_speed := 0.0
var _out := 0.0            ## main shaft
var _engine := {}          ## crankshaft speed in the model for one turn a minute, in every gear
var _glass: Node3D
var look := GLASS          ## which hull is on


static func create(r: Rover) -> Chassis:
	var c := Chassis.new()
	c.tank = r
	return c


func _ready() -> void:
	for n: Node3D in tank.model.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not tank.shell.is_ancestor_of(n):
			_parts[String(n.name)] = n
	for i in 4:
		_sleeves.append([_parts["sleeve_%d" % i], _parts["sleeve_%d" % i].position.x])
	for g: int in PAIRS:   # two gears side by side cannot have quite the ratio of the planetary boxes
		var model: float = FINAL * PAIRS[g][2] / PAIRS[g][1]
		_engine[g] = TAU / 60.0 * model / tank._ratio(g)
	for i in 2:
		_old[i] = tank.sprocket_angle(i)
	_make_hull()


func _process(dt: float) -> void:
	var turned := 0.0
	for i in 2:
		var a := tank.sprocket_angle(i)
		turned -= (a - _old[i]) * FINAL * 0.5
		_old[i] = a
		_turn("final_" + "lr"[i], a)
		_turn("half_" + "lr"[i], -a * FINAL)
	_out += turned
	var pair: Array = PAIRS[tank.gear]
	var ratio: float = float(pair[2]) / pair[1] * (-1.0 if tank.gear > 0 else 1.0)
	if tank._shift_t > 0.0:   # nothing is coupled: the shaft runs over to the speed of the next gear
		_in_speed = lerpf(_in_speed, turned / dt * ratio, minf(1.0, dt * 9.0))
		_in += _in_speed * dt
	else:
		_in_speed = turned / dt * ratio
		_in += turned * ratio
	# the crankshaft runs ahead while the clutch slips
	var own := -tank.rpm * float(_engine[tank.gear])
	var slip := clampf((absf(own - _in_speed) / absf(own) - 0.12) * 8.0, 0.0, 1.0)
	_crank += lerpf(_in_speed, own, slip) * dt
	_turn("crank", _crank)
	_turn("link", -_crank)
	_turn("clutch", _crank)
	_turn("shaft_in", _in)
	_turn("shaft_out", _out)
	for g: int in PAIRS:
		var p: Array = PAIRS[g]
		_turn("in_" + p[0], _in)
		_turn("out_" + p[0], _in * p[1] / p[2] * (-1.0 if g > 0 else 1.0))
	_turn("back", -_in * PAIRS[-1][1] / BACK)
	for i in 4:
		var n: Node3D = _sleeves[i][0]
		var to: float = _sleeves[i][1]
		if tank._shift_t <= 0.0 and pair[3] == i:
			to += pair[4] * SLIDE
		n.position.x = move_toward(n.position.x, to, dt * 0.35)
		n.rotation.x = fposmod(_out, TAU)
	for w: Dictionary in tank.wheels:
		if w.cog:
			continue
		var arm: Node3D = _parts[String(w.n.name).replace("wheel", "arm")]
		var d: float = w.n.position.y - arm.position.y
		arm.basis = Basis(Vector3.RIGHT, atan2(-d, ARM)) * Basis.from_scale(Vector3(1, 1, sqrt(ARM * ARM + d * d) / ARM))


func _turn(id: String, a: float) -> void:
	(_parts[id] as Node3D).rotation.x = fposmod(a, TAU)


func wear(what: int) -> void:
	look = what
	tank.dress(what == BODY)
	_glass.visible = what == GLASS
	for id: String in _parts:   # under the armour nobody sees the gears, so they need not be drawn
		if not (id == "body" or id.begins_with("wheel_") or id.begins_with("arm_") or id.begins_with("cog_")):
			_parts[id].visible = what != BODY


## Draws everything at once, so that changing the hull later does not stall.
func show_all() -> void:
	tank.shell.visible = true
	_glass.visible = true


## The hull as a clear box with thin edges.
func _make_hull() -> void:
	_glass = Node3D.new()
	var side := Rover.HULL
	var n := side.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges := SurfaceTool.new()
	edges.begin(Mesh.PRIMITIVE_LINES)
	for s: float in [-1.07, 1.07]:
		for i in n:
			var a := Vector3(s, side[i][1], side[i][0])
			var b := Vector3(s, side[(i + 1) % n][1], side[(i + 1) % n][0])
			edges.add_vertex(a)
			edges.add_vertex(b)
			if i > 0 and i < n - 1:
				for p: Vector3 in [Vector3(s, side[0][1], side[0][0]), a, b]:
					st.add_vertex(p)
			if s > 0.0:
				var c := Vector3(-s, a.y, a.z)
				var d := Vector3(-s, b.y, b.z)
				edges.add_vertex(a)
				edges.add_vertex(c)
				for p: Vector3 in [a, b, d, a, d, c]:
					st.add_vertex(p)
	for x: Array in [[st, Color(0.62, 0.72, 0.82, 0.10)], [edges, Color(0.86, 0.91, 0.96, 0.55)]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = x[1]
		var mi := MeshInstance3D.new()
		mi.mesh = x[0].commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glass.add_child(mi)
	tank.model.add_child.call_deferred(_glass)
