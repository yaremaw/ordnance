extends SceneTree
## How many pallets the test plant moves in ten minutes when there is always something to carry. Without graphics:
##   godot --headless --path . -s tests/flow_bench.gd

const LINKS := [["y1", "ms"], ["ms", "sa"], ["sa", "td"], ["y2", "cp"], ["cp", "wh"], ["y1", "wh"], ["ms", "wh"], ["wh", "mu"], ["mu", "td"], ["y3", "fo"], ["fo", "wh"], ["wh", "ap"], ["ap", "rs"], ["y4", "wh"], ["wh", "ew"], ["wh", "va"]]


func _init() -> void:
	var g := Sim.new()
	g.new_game("standard", "Bench", 1)
	g.make_sandbox()
	var tb := TestBuilder.new(g)
	for k: String in TestLayout.STREETS:
		tb.road(TestLayout.STREETS[k])
	g._refresh_topology()
	var b := {}
	for k: String in TestLayout.SITES:
		var x: Array = TestLayout.SITES[k]
		b[k] = tb.put_by(x[0], x[1], x[2])
	b.y2.import_kind = "chemicals"
	b.y4.import_kind = "electronics"
	b.rs = tb.put("rail_station", -70, -190)
	for k: Array in LINKS:
		tb.link(b[k[0]], b[k[1]], 1 if k[1] == "rs" else 2)
	var t0 := Time.get_ticks_msec()
	for i in 6000:
		if i % 50 == 0:
			for r: Dictionary in g.transport.routes.values():
				var x: Building = g.buildings[r.a]
				var z: Building = g.buildings[r.b]
				if x.total() < 100:
					for k: String in g.transport.cargo(x, z):
						x.stock[k] = 60
				if z.total() > 100 and z.def_id != "warehouse":
					z.stock = {}
		g.transport.advance(0.1)
	var all := 0.0
	var l := []
	for r: Dictionary in g.transport.routes.values():
		var trips: int = g.transport.rigs_of(r.id).reduce(func(n: int, v: Rig) -> int: return n + v.trip, 0)
		l.append("%s>%s %s %d trips, bays %d+%d" % [g.buildings[r.a].def_id, g.buildings[r.b].def_id, r.type, trips, r.bays[0].size(), r.bays[1].size()])
		all += trips
	print("trips %d, taken home %d, %d ms, errors %d" % [all, g.transport.traffic.jams, Time.get_ticks_msec() - t0, tb.errors.size()])
	for x: String in l:
		print("   ", x)
	quit()
