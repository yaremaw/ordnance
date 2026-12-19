extends "res://tests/scenarios/logistics.gd"
## Which storage places, feed tables and packing cells of every kind of building a forklift can get at.


func run(_tree: SceneTree) -> void:
	for id: String in HallFloor.halls():
		if not HallFloor.useful(id):
			continue
		var m := HallFloor.blocked(id)
		var z := HallFloor.split(m[3], m[1])
		var out := {}
		for e: Dictionary in HallFloor.halls()[id]:
			if not e.k in ["slot", "feed", "pack"]:
				continue
			var o := {"p": Vector3(e.p[0], e.p[1], e.p[2]), "a": float(e.get("a", 0.0))}
			var n := HallFloor.nose(id, o)
			var part := 0
			if n > 0.0:
				var q := HallFloor.before(o, HallFloor.REACH[HallFloor.fork_of(id)], n)
				part = z[int((q.z + m[0].y) / 0.5) * m[1] + int((q.x + m[0].x) / 0.5)]
			var k: String = e.k + " " + str(e.get("r", "")) + " part " + str(part)
			out.get_or_add(k, []).append(Vector2(o.p.x, o.p.z).snappedf(0.1))
		print(id)
		for k: String in out:
			print("    ", k, ": ", out[k].size(), " ", out[k].slice(0, 5))
