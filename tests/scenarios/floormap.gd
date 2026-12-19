extends "res://tests/scenarios/logistics.gd"
## Prints the floor of the halls. # something stands there, S place, F table of a machine, P packing table, . free


func run(_tree: SceneTree) -> void:
	for id: String in OS.get_environment("VIEWS").split(",", false):
		var m := HallFloor.blocked(id)
		var rows := []
		for j in m[2]:
			var r := ""
			for i in m[1]:
				r += "#" if m[3][j * m[1] + i] else "."
			rows.append(r)
		for e: Dictionary in HallFloor.halls()[id]:
			if not e.k in ["slot", "feed", "pack"]:
				continue
			var c := func(p: Vector3, ch: String) -> void:
				var i := int((p.x + m[0].x) / 0.5)
				var j := int((p.z + m[0].y) / 0.5)
				if i >= 0 and j >= 0 and i < m[1] and j < m[2]:
					rows[j][i] = ch
			var p := Vector3(e.p[0], 0, e.p[2])
			c.call(p, {"slot": "S", "feed": "F", "pack": "P"}[e.k])
			c.call(p - HallFloor.ahead(e.a) * 2.45, "o")
		print("=== ", id, " ", m[0] * 2.0)
		for j in rows.size():
			print("%6.1f %s" % [j * 0.5 - m[0].y, rows[j]])
