extends "res://tests/scenarios/logistics.gd"


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	var t0 := Time.get_ticks_msec()
	var b := plant(s)
	print("  plant ", Time.get_ticks_msec() - t0, " ms")
	for x: Building in s.buildings.values():
		if not HallFloor.useful(x.def_id):
			continue
		BayWays._live.erase(x.id)
		var t := Time.get_ticks_usec()
		var p := BayWays.live(s, x)
		print("  %-18s %2d ways %6.1f ms, lost %s" % [x.def_id, p.ways.size(), (Time.get_ticks_usec() - t) / 1000.0, p.lost])
		if p.ways.size() and p.lost.is_empty():
			p._clean()
			for i in 2:
				t = Time.get_ticks_usec()
				var w: Dictionary = p._wants.values()[0]
				p._find(w)
				print("      one find %.1f ms" % [(Time.get_ticks_usec() - t) / 1000.0])
