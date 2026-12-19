class_name RollerWay
extends RefCounted
## Pallets on a line of driven rollers. They only roll forwards and keep their distance, the first one leads.

const SPEED := 1.3

var pts := PackedVector3Array()   ## underside of the pallets, in the world
var long := 0.0
var gap := 1.34
var items := []              ## first one first: {keys, turns, u, goal, hold, out, back}


func _init(p: PackedVector3Array, g := 1.34) -> void:
	pts = p
	long = Geo.length3(p)
	gap = g


func at(u: float) -> Vector3:
	var d := clampf(u, 0.0, long)
	for i in pts.size() - 1:
		var l := pts[i].distance_to(pts[i + 1])
		if d <= l or i == pts.size() - 2:
			return pts[i].lerp(pts[i + 1], clampf(d / maxf(l, 0.001), 0.0, 1.0))
		d -= l
	return pts[0]


func add(it: Dictionary) -> Dictionary:
	it.merge({"keys": [], "turns": [], "u": 0.0, "goal": long, "hold": false, "out": false, "back": false})
	var i := 0
	while i < items.size() and items[i].u >= it.u:
		i += 1
	items.insert(i, it)
	return it


func step(k: float) -> void:
	for i in items.size():
		var it: Dictionary = items[i]
		if it.back or it.hold:
			continue
		if it.out:
			for j in it.turns.size():   # turntables bring it into line
				it.turns[j] = move_toward(it.turns[j], 0.0, k * 1.5)
		var most: float = it.goal
		if i > 0:
			most = minf(most, float(items[i - 1].u) - gap)
		if it.u < most:
			it.u = minf(most, float(it.u) + SPEED * k)
	for i in range(items.size() - 1, -1, -1):
		var it: Dictionary = items[i]
		if it.back:
			var least: float = 0.0 if i == items.size() - 1 else float(items[i + 1].u) + gap
			it.u = maxf(minf(least, it.u), float(it.u) - SPEED * k)


## The pallets that wait at the far end for a forklift.
func ready() -> Dictionary:
	if not items.is_empty() and not items[0].out and not items[0].hold and items[0].u > long - 0.03:
		return items[0]
	return {}


## The pallets that came back to the beginning.
func returned() -> Dictionary:
	if not items.is_empty() and items[-1].back and items[-1].u < 0.03:
		return items[-1]
	return {}


## Is there room for a new pallet at the beginning?
func is_open() -> bool:
	return items.is_empty() or items[-1].u >= gap


## The upper pallet of a stack: [good, how it is turned].
func take(it: Dictionary) -> Array:
	var out := [it.keys.pop_back(), it.turns.pop_back()]
	if it.keys.is_empty():
		items.erase(it)
	return out
