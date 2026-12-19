extends RefCounted
## Streets with small buildings along them, for the pictures and the ready-made plant.
const EARLY := [["diesel_generator", 1, -16.0], ["dispatch_garage", 2, 34.0], ["gun_hangar", 2, 34.0, -1], ["store_shed", 1, -12.0], ["crew_huts", 1, -34.0, -1], ["field_kitchen", 1, -50.0, -1]]
const LATER := [["diesel_generator", 2, 58.0], ["diesel_generator", 3, 34.0], ["lathe_shop", 4, 22.0], ["forge", 4, 46.0], ["powder_hut", 4, 84.0], ["cartridge_shop", 4, 24.0, -1], ["grenade_shop", 4, 50.0, -1], ["supply_shed", 4, 106.0], ["supply_shed", 4, 78.0, -1],
	["tool_room", 5, 22.0], ["boiler_hut", 5, 40.0], ["drawing_office", 5, 22.0, -1], ["dormitory", 5, 46.0, -1], ["transformer_kiosk", 5, 56.0], ["garage_row", 5, 76.0], ["diesel_station", 5, 80.0, -1]]

static func fill(s: Sim, list: Array, lines: Array) -> void:
	for x: Array in list:
		var l: PackedVector2Array = lines[x[1]]
		var why := ""
		for off: float in [0.0, 4.0, -4.0, 8.0, -8.0, 13.0, -13.0, 19.0, -19.0, 26.0, 34.0]:   # the next free place along the street
			var u := clampf(absf(x[2]) + off, 4.0, Geo.length(l) - 4.0)
			var spot := s.beside_road(x[0], Way.at(l, u) + Way.dir(l, u).orthogonal() * (-8.0 if x.size() > 3 else 8.0))   # near enough for the smallest house to snap
			why = "nowhere" if spot.is_empty() else s.check_place(x[0], spot[0], spot[1])
			if why == "":
				s.build(x[0], spot[0], spot[1])
				break
		if why != "":
			print(x[0], " ", why)

static func streets(s: Sim) -> Array:
	var r := s.roads.values()
	var c: Vector2 = r[1].pts[-1]
	var d := Way.dir(r[1].pts, INF)
	var e: Vector2 = r[3].pts[-1]
	var out := [r[0].pts, r[1].pts, r[2].pts, r[3].pts]
	for l: Array in [[e, e + d * 128.0], [e + d * 128.0, e + d * 128.0 - d.orthogonal() * 110.0]]:
		var pts := PackedVector2Array(l)
		print("street ", s.plan_road(pts, false, "asphalt").error)
		s.build_road(pts, "asphalt")
		out.append(pts)
	return out
