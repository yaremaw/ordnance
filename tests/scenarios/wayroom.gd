extends "res://tests/scenarios/logistics.gd"
## Where along the walls of every kind of building a bay would find a way into the house: "o" yes, "." no


func run(_tree: SceneTree) -> void:
	var sim := Sim.new()
	sim.new_game("standard", "Test", 1)
	for id: String in HallFloor.halls():
		if not HallFloor.useful(id):
			continue
		var b := Building.new()
		b.id = 9000
		b.def_id = id
		b.setup() if b.has_method("setup") else null
		var p := BayWays.live(sim, b)
		for type: String in ["electric", "diesel", "truck", "tugger"]:
			var out := []
			for side: int in [3, 0, 2, 1]:
				var room := Lanes.width(b, side) * 0.5 - Transport.slot_of(type) * 0.5 - 0.4
				var l := ""
				var x := -room
				while x <= room:
					l += "o" if p.has_room(sim, {"b": 9000, "side": side, "x": x, "type": type}) else "."
					x += 1.0
				out.append("%d %s" % [side, l])
			print("%-16s %-9s %s" % [id if type == "electric" else "", type, "   ".join(out)])
