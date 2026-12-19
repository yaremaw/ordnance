extends "res://tests/scenarios/player.gd"
## The sandbox plant for some days on each kind of road: what arrives, what the repairs cost, whether anybody gets stuck.
## DAYS=<n>, works with --headless.


func run(_tree: SceneTree) -> void:
	var days := int(OS.get_environment("DAYS")) if OS.has_environment("DAYS") else 20
	for kind: String in ["gravel", "asphalt", "slabs"]:
		var f := FileAccess.open("res://assets/demo_factory.dat", FileAccess.READ)
		var g := Sim.new()
		g.from_dict(f.get_var())
		g.make_sandbox()
		var metres := 0.0
		for r: Dictionary in g.roads.values():
			r.kind = kind
			metres += Geo.length(r.pts)
		g._changed()
		g._refresh_topology()
		g.next_event = 9999.0
		var before := 0
		for r: Dictionary in g.transport.routes.values():
			before += r.sent
		var paid := 0.0
		var last := 0.0
		var stuck := 0.0
		for i in roundi(days * Defs.DAY / Sim.TICK):
			if i % 100 == 0:
				g.fill_stocks()
			g._tick(Sim.TICK)
			var now := -float(g.ledger.get("Road repairs", 0.0))
			paid += now - last if now >= last else now
			last = now
			for v: Rig in g.transport.traffic.rigs.values():
				stuck = maxf(stuck, v.stuck if v.state == "drive" else 0.0)
		var sent := 0
		for r: Dictionary in g.transport.routes.values():
			sent += r.sent
		var busy := g.roads.values().map(func(r: Dictionary) -> float: return r.wheels)
		busy.sort()
		print("%s: %.0f m, %d pallets, repairs $%.0f a day, jams %d, longest wait %.0f s, wheels/day per road: most %.0f, middle %.0f; tracks most %.0f; errors %d" % [kind, metres, sent - before, paid / days, g.transport.traffic.jams, stuck,
			busy[-1], busy[busy.size() / 2], g.roads.values().map(func(r: Dictionary) -> float: return r.tracks).max(), g.transport.routes.values().filter(func(r: Dictionary) -> bool: return r.error != "").size()])
		if kind == "asphalt":
			for r: Dictionary in g.roads.values():
				var l := Geo.length(r.pts)
				print("   %4.0f m: wheels %.1f tracks %.1f passes a day, repairs per metre gravel %.2f asphalt %.2f slabs %.2f" % [l, r.wheels / l, r.tracks / l, g.road_upkeep(r, "gravel") / l, g.road_upkeep(r, "asphalt") / l, g.road_upkeep(r, "slabs") / l])
