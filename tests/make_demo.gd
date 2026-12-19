extends SceneTree
## Builds the plant of "Ready factory" and the menu and lets it run for some days: assets/demo_factory.dat
## godot --headless --path . -s tests/make_demo.gd
const V := preload("res://tests/plans.gd")
const HALLS := [["diesel_station", 5, 98.0, -1], ["diesel_station", 6, 8.0], ["supply_shed", 6, 30.0], ["machine_hall", 6, 62.0], ["rifle_works", 6, 104.0], ["transformer_kiosk", 6, 132.0], ["truck_depot", 6, 168.0], ["supply_shed", 6, 24.0, -1], ["small_foundry", 6, 58.0, -1], ["shell_shop", 6, 102.0, -1], ["warehouse", 6, 160.0, -1], ["diesel_station", 6, 130.0, -1],
	["powder_hut", 7, 30.0], ["supply_shed", 7, 54.0], ["dormitory", 7, 84.0], ["diesel_station", 7, 30.0, -1], ["drawing_office", 7, 54.0, -1], ["field_kitchen", 7, 76.0, -1], ["crew_huts", 7, 92.0, -1]]

func _initialize() -> void:
	var s := Sim.new()
	s.new_game("standard", "Ordnance Works", 7)
	s.money = 4e6
	s.stage = 2; Company.size = 2; s.workforce = 260
	var lines: Array = V.streets(s)
	var d := Way.dir(lines[4], 0.0)
	var c: Vector2 = lines[5][-1]
	for l: Array in [[lines[4][-1], lines[4][-1] + d.orthogonal() * 190.0], [c, c - d * 110.0]]:
		var pts := PackedVector2Array(l)
		print("street ", s.plan_road(pts, false, "asphalt").error)
		s.build_road(pts, "asphalt")
		lines.append(pts)
	V.fill(s, V.EARLY, lines)
	V.fill(s, V.LATER, lines)
	V.fill(s, HALLS, lines)
	for b: Building in s.buildings.values():
		b.condition = 100.0
	var t0 := Time.get_ticks_msec()
	for n in 40:
		for i in 240:
			s.advance(0.1)
		if not s.event.is_empty(): s.choose(0)
		for o in s.offers.duplicate(): s.accept_offer(o.id)
		for b: Building in s.buildings.values():   # what they lack gets brought by hand, the plant shall run from its first minute
			b.condition = maxf(b.condition, 85.0)
		print((Time.get_ticks_msec() - t0) / 1000, "s day %.0f $%d people %d/%d beds %d power %d/%d made %s routes %d" % [s.day, s.money, s.workforce, s.jobs(), s.beds(), s.power_demand, s.power_supply, s.made, s.transport.routes.size()])
	for b: Building in s.buildings.values(): print(b.def_id, " ", b.pos.round(), " ", b.status, " ", b.import_kind if b.role == "raw_yard" else b.recipe, " ", b.stock)
	print(s.transport.routes.values().map(func(r): return "%s>%s %s%s" % [s.buildings[r.a].def_id, s.buildings[r.b].def_id, r.sent, r.error]))
	s.news = -1
	if OS.get_cmdline_user_args().has("save"):
		var f := FileAccess.open("res://assets/demo_factory.dat", FileAccess.WRITE)
		f.store_var(s.to_dict())
	quit()
