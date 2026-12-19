extends "res://tests/scenarios/logistics.gd"
## How long a supplier's lorry is on the way, and how much reaches a yard in comparison with what its customer can use.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	s.next_event = 999.0
	var b := plant(s)
	for x: Building in s.buildings.values():
		x.net = 0
	s.make_sandbox()
	var y: Building = b.y1
	var last := ""
	var got := 0
	var at := 0.0
	var have := 0
	for i in 8000:
		s._tick(Sim.TICK)
		y.stock.clear()   # a customer that takes everything
		var st: String = y.trucks[0].state
		for v: Rig in s.transport.traffic.rigs.values():
			if v.owner == y.id and v.type == "lorry" and v.slot == 0:
				st += " " + v.state
		if st != last and i < 4000:
			print("  %.1f s  %s, waiting at the supplier %d, speed %.2f" % [i * Sim.TICK, st, y.wait, y.speed])
			last = st
	print("  bought %s" % [s.ledger])
