class_name HeavyView
extends Node3D
## Vehicles that move on the grounds of a plant: out of the assembly hall to its gate, into the station to their places,
## and through the air when the crane of the station sets them on a wagon. Where they are says the simulation.

var sim: Sim
var world: World
var fleet: FleetView
var _pool := {}              ## key -> [[node, meshes], ...]
var _used := {}
var _lift := {}              ## the gun that hangs on the crane: where it stood


func attach(w: World, f: FleetView) -> void:
	world = w
	sim = w.sim
	fleet = f


func _take(key: String) -> Array:
	var l: Array = _pool.get_or_add(key, [])
	var i := int(_used.get(key, 0))
	_used[key] = i + 1
	if i >= l.size():
		var n := Models.make(Defs.model_of(key), Defs.paint_of(key))
		add_child(n)
		l.append([n, Models.rolling(n)])
	return l[i]


func _show(key: String, xf: Transform3D, roll: float) -> void:
	var n := _take(key)
	n[0].visible = true
	n[0].transform = xf
	for mi: MeshInstance3D in n[1]:
		mi.set_instance_shader_parameter("roll", roll)


## Where a vehicle on the grounds is in the world.
func place(b: Building, row: int, s: float) -> Transform3D:
	var p := Assembly.pose(b, sim.transport.gate(b.id), row, s)
	return Transform3D(Basis(Vector3.UP, b.yaw - p.z - PI / 2), b.at(p.x, p.y, 0.15))


func update(_k: float) -> void:
	_used = {}
	for b: Building in sim.buildings.values():
		if not b.def_id in Assembly.HOMES:
			continue
		if fleet.sees(b.pos, b.half.length() + 4.0):
			for c: Dictionary in b.rollout:
				var row := int(c.get("row", 0))
				var s := minf(float(c.s) + float(c.v) * sim.frac, Assembly.reach(b, sim.transport.gate(b.id), row))
				_show(c.key, place(b, row, s), s)
			if b.def_id == "rail_station":
				_crane(b)
				world.rail.goods()
	var yard := sim.first_of("rail_crane")
	if yard and fleet.sees(yard.pos, yard.half.length() + 4.0):
		_second_crane(yard)
	for key: String in _pool:
		for i in range(int(_used.get(key, 0)), _pool[key].size()):
			_pool[key][i][0].visible = false


## The crane of the station lifts what the train gets next.
func _crane(b: Building) -> void:
	var plant: PlantView = world._views[b.id].plant
	if plant == null or not plant.hoists.has("a"):
		return
	var h: Hoist = plant.hoists.a
	var j: Dictionary = sim.train.get("job", {})
	if j.is_empty() or sim.train.cars[j.w] != "flat":
		_lift = {}
		h.move(h.hook.lerp(Vector3(h.hook.x, 7.0, h.rest.z), 0.04))
		return
	var inv := Transform3D(Basis(Vector3.UP, b.yaw), b.center()).affine_inverse()
	var from: Transform3D
	var gun := Fleet.is_gun(j.key)
	if gun and _lift.get("job") != j.w:
		_lift = world.yard.floors[b.id].lift_gun(j.key) if world.yard.floors.has(b.id) else {}
		_lift.job = j.w
	if gun and _lift.has("at"):
		from = Transform3D(Basis(Vector3.UP, _lift.yaw), _lift.at + Vector3(0, FloorView.CART, 0))
	elif gun:
		var l: Array = HallFloor.halls()[b.def_id].filter(func(e: Dictionary) -> bool: return e.k == "slot" and e.r == "gun")
		var e: Dictionary = l[clampi(b.count(j.key), 0, l.size() - 1)]
		from = Transform3D(Basis(Vector3.UP, float(e.a)), Vector3(e.p[0], 0.15 + FloorView.CART, e.p[2]))
	else:
		from = inv * place(b, int(j.row), float(j.s))
	var to := inv * world.rail.wagon(j.w).translated_local(Vector3(0, RailView.DECK, 0))
	var t := clampf((float(j.t) + sim.frac * b.speed) / float(j.time), 0.0, 1.0)
	var q := (t - 0.22) / 0.62
	var p := h.carry(from.origin, to.origin, 1.9 if gun else 2.4, q, 5.6)
	var turn := lerp_angle(from.basis.get_euler().y, to.basis.get_euler().y, smoothstep(0.2, 0.8, q))
	var at := Transform3D(Basis(Vector3.UP, b.yaw), b.center()) * Transform3D(Basis(Vector3.UP, turn), p)
	if gun:
		fleet.goods(j.key, at)
	else:
		_show(j.key, at, float(j.get("s", 0.0)))


## The crane of the crane yard goes to the flat wagon in front of it and secures what stands on it.
func _second_crane(b: Building) -> void:
	var plant: PlantView = world._views[b.id].plant
	if plant == null or not plant.hoists.has("a"):
		return
	var h: Hoist = plant.hoists.a
	var to := Vector3(h.hook.x, 7.5, h.rest.z)
	if sim.train.has("s") and sim.train.state == "load":
		for i in sim.train.cars.size():
			var p := b.to_local(Vector2(world.rail.wagon(i).origin.x, world.rail.wagon(i).origin.z))
			if sim.train.cars[i] == "flat" and h.reaches(p.x):
				to = Vector3(p.x, 6.2 if sim.train.put[i] != "" else 7.5, p.y)
				break
	h.move(h.hook.lerp(to, 0.015))
