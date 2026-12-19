class_name MapDump
extends RefCounted
## Writes the layout of a plant with its roads, bays and vehicles to a JSON file, to look at it as a plan.

static func write(s: Sim, path: String) -> void:
	var l := func(p: PackedVector2Array) -> Array: return Array(p).map(func(q: Vector2) -> Array: return [snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
	var d := {"buildings": [], "roads": [], "bays": [], "legs": [], "rigs": [], "highway": l.call(RoadNet.highway()), "pylons": [], "coast": [], "rail": [], "zones": []}
	for b: Building in s.buildings.values():
		d.buildings.append({"poly": l.call(b.poly()), "name": b.def_id, "front": l.call(PackedVector2Array([b.pos, b.to_world(Vector2(0, b.half.y))]))})
	for r: Dictionary in s.roads.values():
		d.roads.append(l.call(r.pts))
	for y: Dictionary in s.transport.all_bays():
		d.bays.append([l.call(s.transport.pad(y)), y.type])
	for v: Rig in s.transport.traffic.rigs.values():
		if v.leg:
			d.legs.append([l.call(v.leg.pos), Array(v.leg.keep), Array(v.leg.gear), v.type])
			d.rigs.append([Traffic.shapes(v).map(func(p: PackedVector2Array) -> Array: return l.call(p)), v.type, v.state])
	for p: Dictionary in s.pylons.values():
		d.pylons.append([p.pos.x, p.pos.y])
	for z: PackedVector2Array in s.zones.values():
		d.zones.append(l.call(z))
	for i in 181:
		var p := Geo.LAKE + Vector2.from_angle(i * TAU / 180.0) * Geo.lake_r(i * TAU / 180.0)
		d.coast.append([p.x, p.y])
	for i in 220:
		d.rail.append([-300 + i * 6, Geo.rail_z(-300 + i * 6)])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
