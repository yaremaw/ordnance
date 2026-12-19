extends "res://tests/scenarios/player.gd"
## One walk through every panel of a new company without a window: only errors matter.
func run(t: SceneTree) -> void:
	Settings.v.hints = true
	Game.start_new("standard", "Ordnance Works")
	await enter(t)
	await t.wait(1.0)
	for c in hud.get_children():
		if c is Dialog: c.close()
	for b: String in ["diesel_generator", "dispatch_garage", "store_shed"]:
		var at := s.beside_road(b, s.first_of("gun_hangar").pos + Vector2(40, 30))
		if at: print(b, " ", s.check_place(b, at[0], at[1])); s.build(b, at[0], at[1])
	for st in 5:
		s.stage = st; Company.size = st; s.grown.emit(st)
		s.news = st
		hud._ask_growth()
		await t.wait(0.4)
		for c in hud.get_children():
			if c is Dialog: c.close()
		hud._refresh_orders()
		for i in 5:
			hud._category = i
			hud._fill_shelf()
			await t.process_frame
		for id: String in Defs.BUILDINGS: hud.build_card(id, 84).queue_free()
		for p: String in ["contracts", "designs", "workers", "logistics", "production", "finance"]:
			hud.act(["panel", p])
			await t.wait(0.15)
	for b: Building in s.buildings.values():
		hud.go_to(b)
		await t.wait(0.2)
	print(PlantFacts.new(s).advice().get("text"))
	print("saved ", Game.save_game(), " opens ", Game._read(Game.manual_path) != null, " ", Game.save_info())
