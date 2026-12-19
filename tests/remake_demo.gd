extends SceneTree
## Brings the ready-made factory up to date: connections that lost their road get a new one, service buildings, heating
## pipes and modernisations are added. godot --headless --path . -s tests/remake_demo.gd -- FROM TO
const NEAR := {"boiler_house": "machine_shop", "substation": "vehicle_assembly", "repair_shop": "foundry", "motor_pool": "truck_depot",
	"open_store": "warehouse", "water_tower": "housing", "parking": "hq"}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var s := Sim.new()
	s.from_dict(FileAccess.open(a[0], FileAccess.READ).get_var())
	s.make_sandbox()
	while s.transport.mend() < 1.0:
		pass
	var tr := s.transport
	for r: Dictionary in tr.routes.values().filter(func(q: Dictionary) -> bool: return q.error != "" or q.bays[0].is_empty()):
		var from: Building = s.buildings[r.a]
		var to: Building = s.buildings[r.b]
		tr.remove(r.id)
		for b: Building in [from, to]:
			if tr.of_building(b.id).is_empty() and s.has_outputs(b):   # it stands too close to the road for lorries
				var spot := []
				for n in 60:
					var at := b.pos + Vector2.from_angle(n * 2.4) * n * 1.5
					spot = s.beside_road(b.def_id, at)
					if spot and Building.overlap(s.probe(b.def_id, spot[0], spot[1]).poly(), b.poly()):
						break
				if spot:
					b.pos = spot[0]
					b.yaw = spot[1]
					s._changed()
					s._refresh_topology()
					tr._look_again()
		var p := tr.plan(from, to)
		print(from.def_id, from.pos.round(), " > ", to.def_id, to.pos.round(), ": ", r.error, " -> ", p.error, " ", p.roads.size(), " new roads, joined: ", not tr.join(from, to).is_empty())
	for id: String in NEAR:
		if s.first_of(id) == null:
			add(s, id, NEAR[id])
	var station := s.first_of("rail_station")
	for id: String in (["rail_warehouse", "rail_crane", "loco_shed"] if station else []):
		var found := s.first_of(id) != null
		for n in range(1, 120):   # along the track, as near to the station as there is room
			if found:
				break
			for side: float in [1.0, -1.0]:
				var spot := SimLand.snap(id, station.pos + Vector2(side * n * 4.0, 0), 0.0)
				if not found and s.check_place(id, spot[0], spot[1]) == "":
					print(id, " at ", s.build(id, spot[0], spot[1]).pos)
					found = true
		if not found:
			print("no place for ", id)
	var boiler := s.first_of("boiler_house")
	if boiler:
		var all := s.buildings.values().filter(func(b: Building) -> bool: return b != boiler)
		all.sort_custom(func(x: Building, y: Building) -> bool: return x.pos.distance_to(boiler.pos) < y.pos.distance_to(boiler.pos))
		for b: Building in all:
			var id := s.build_pipe(boiler, b)
			if id:
				print("pipe to ", b.def_id, " ", roundi(Geo.length(s.pipes[id].pts)), " m")
	for b: Building in s.buildings.values():
		for id: String in SimWorks.refits_of(b.def_id):
			if hash([b.id, id]) % 5 < 3:
				s.refit(b, id)
	for n in 12:   # enough light and people for all of it
		var need := 0.0
		var give := 0.0
		var people := 0
		for b: Building in s.buildings.values():
			need += b.power_need()
			give += float(b.def.get("supply", 0))
			people += int(b.def.workers)
		print("power ", roundi(need), " of ", roundi(give), ", people ", people, " beds ", s.beds())
		if need * 1.1 > give:
			add(s, "power_plant", "power_plant")
		elif people * 1.08 > s.beds():
			add(s, "housing", "housing")
		else:
			break
	s._refresh_topology()
	for b: Building in s.buildings.values():
		if s.takes_power(b) and not b.def.has("supply") and b.net < 0:
			print("line to ", b.def_id, ": ", light(s, b))
			s._refresh_topology()
	var lost := tr.routes.values().filter(func(q: Dictionary) -> bool: return q.error != "" or q.bays[0].is_empty()).size()
	var bad := s.buildings.values().filter(func(b: Building) -> bool: return not s._fits_here(b)).size()
	print("buildings ", s.buildings.size(), " misplaced ", bad, " connections ", tr.routes.size(), " lost ", lost, " pipes ", s.pipes.size())
	FileAccess.open(a[1], FileAccess.WRITE).store_var(s.to_dict())
	quit()


## As near to another building as there is room beside a road.
func add(s: Sim, id: String, near: String) -> Building:
	var goal := s.first_of(near)
	var best := []
	var low := INF
	var deep: float = Defs.BUILDINGS[id].size.y * 0.5 + 8.0
	for r: Dictionary in s.roads.values():
		for q: Vector2 in Geo.resample(r.pts, 12.0):
			var d := q.distance_to(goal.pos)
			if d > low or d > 260.0:
				continue
			var t := Way.dir(r.pts, Way.along(r.pts, q))
			for side in [1.0, -1.0]:
				var spot := s.beside_road(id, q + Vector2(-t.y, t.x) * side * deep)
				if spot.size() and d < low and s.check_place(id, spot[0], spot[1]) == "":
					low = d
					best = spot
	if best.is_empty():
		print("no place for ", id)
		return null
	var b := s.build(id, best[0], best[1])
	print(id, " at ", b.pos, ", ", roundi(low), " m from ", near)
	return b


## A power line from the nearest place that has power.
func light(s: Sim, b: Building) -> String:
	var ends := []
	for c: Dictionary in s.cables.values():
		ends.append_array([c.a, c.b])
	ends = ends.filter(func(a: int) -> bool: return s.pylons.has(a) or s.buildings[a].net >= 0)
	ends.sort_custom(func(x: int, y: int) -> bool: return s.node_pos(x).distance_to(b.pos) < s.node_pos(y).distance_to(b.pos))
	for start: int in ends.slice(0, 8):
		var a := start
		var set_ := []
		for n in 10:
			if s.build_cable(a, b.id):
				return "%d pylons" % set_.size()
			var best := Vector2.INF
			for r: float in [0.9, 0.75, 0.6, 0.45]:
				for i in 36:
					var p := s.node_pos(a) + Vector2.from_angle(i * TAU / 36.0) * Defs.SPAN * r
					if p.distance_to(b.pos) < best.distance_to(b.pos) and s.check_pylon(p) == "" and s.check_span(a, p) == "":
						best = p
			var id := s.build_pylon(best, a) if best.is_finite() else 0
			if id == 0:
				break
			set_.append(id)
			a = id
		for id: int in set_:
			s.remove_pylon(id)
	return "no way"
