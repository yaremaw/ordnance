class_name Hoist
extends RefCounted
## A crane in four parts: bridge, trolley, rope and hook. Told where the hook shall hang, in the axes of the building.

const HANG := 1.3            ## from the hook down to the top of the load
const SAG := 0.8             ## the rope begins so far above the place where the hook is at its highest

var rest := Vector3.ZERO     ## where the hook waits
var hook := Vector3.ZERO
var stops := []              ## ways without a load, for a ladle: [place of the hook, ...]
var _parts := []
var _run := Vector2.ZERO
var _span := Vector2.ZERO
var _top := 0.0
var _t := 0.0


func _init(model: Node3D, e: Dictionary) -> void:
	for id: String in ["crane_", "trolley_", "rope_", "hook_"]:
		_parts.append(model.find_child(id + e.part))
	var p := Vector3(e.p[0], e.p[1], e.p[2])
	_top = p.y
	_run = Vector2(e.run[0], e.run[1])
	var mid: float = e.get("mid", p.z)
	_span = Vector2(mid - float(e.span), mid + float(e.span))
	for s: Array in e.get("stops", []):
		stops.append(Vector3(s[0], s[1], s[2]))
	rest = stops[0] if not stops.is_empty() else Vector3(p.x, p.y - 2.0, p.z)
	move(rest)


func reaches(x: float) -> bool:
	return x >= _run.x - 0.5 and x <= _run.y + 0.5


func show(on: bool) -> void:
	for n: Node3D in _parts:
		n.visible = on


func move(to: Vector3) -> void:
	hook = Vector3(clampf(to.x, _run.x, _run.y), clampf(to.y, 0.5, _top - 0.1), clampf(to.z, _span.x, _span.y))
	_parts[0].position.x = hook.x
	_parts[1].position = Vector3(hook.x, _parts[1].position.y, hook.z)
	_parts[2].position = Vector3(hook.x, _top + SAG, hook.z)
	_parts[2].scale.y = _top + SAG - hook.y
	_parts[3].position = hook


## Carries something from a to b. q: 0 to 1 on the way, before that the hook comes down, afterwards it goes back.
## height: of the load. Returns where its underside is.
func carry(a: Vector3, b: Vector3, height: float, q: float, high: float) -> Vector3:
	var up := Vector3(0, height + HANG, 0)
	var over := a + up + Vector3(0, 1.8, 0)
	if q < 0.0:
		move(rest.lerp(over, smoothstep(-0.6, -0.3, q)) if q < -0.3 else over.lerp(a + up, smoothstep(-0.3, 0.0, q)))
		return a
	if q <= 1.0:
		var p := YardView._swing(a, b, q, high)
		move(p + up)
		return p
	move(YardView._swing(b + up, rest, clampf((q - 1.0) / 0.5, 0.0, 1.0), high + up.y))
	return b


## Goes from one stop to the next and waits there.
func wander(k: float) -> void:
	if stops.size() < 2:
		return
	_t += k
	const MOVE := 5.0
	const WAIT := 3.0
	var i := int(_t / (MOVE + WAIT)) % stops.size()
	var u := clampf((fposmod(_t, MOVE + WAIT) - WAIT) / MOVE, 0.0, 1.0)
	move(YardView._swing(stops[i], stops[(i + 1) % stops.size()], u, 6.4))
