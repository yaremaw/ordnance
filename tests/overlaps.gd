class_name Overlaps
extends RefCounted
## Looks for vehicles that stand in each other or in a building.

static var seen := {}


static func count(s: Sim, tell := true) -> int:
	var n := 0
	var list := []
	for v: Rig in s.transport.traffic.rigs.values():
		if v.leg:
			list.append([v, Traffic.shapes(v), v.leg.pose(v.s)])
	for i in list.size():
		var p: Vector3 = list[i][2]
		for k in i:
			var q: Vector3 = list[k][2]
			if absf(p.x - q.x) + absf(p.y - q.y) > 30.0:
				continue
			for a: PackedVector2Array in list[i][1]:
				for b: PackedVector2Array in list[k][1]:
					if Building.overlap(a, b):
						n += 1
						_note(tell, "%s and %s touch" % [list[i][0].type, list[k][0].type], list[i][0], list[k][0], s)
		var v: Rig = list[i][0]
		if v.type == "armour":   # it begins and ends inside a hall
			continue
		for b: Building in s.buildings.values():
			if b.distance(Vector2(p.x, p.y)) < 12.0:
				for a: PackedVector2Array in list[i][1]:
					if Building.overlap(a, b.poly(-0.05)):
						n += 1
						_note(tell, "%s in %s" % [v.type, b.def_id], v, null, s)
	return n


static func _note(tell: bool, what: String, v: Rig, w: Rig, s: Sim) -> void:
	if tell and int(seen.get(what, 0)) < 3:
		seen[what] = int(seen.get(what, 0)) + 1
		print("  overlap: ", what, " at ", v.leg.pose(v.s).snapped(Vector3.ONE * 0.1), " ", v.state, " s %.1f/%.1f" % [v.s, v.leg.length],
			" / ", w.leg.pose(w.s).snapped(Vector3.ONE * 0.1) if w else "", " ", w.state if w else "", " s %.1f/%.1f" % [w.s, w.leg.length] if w else "", " tick ", s.day)
