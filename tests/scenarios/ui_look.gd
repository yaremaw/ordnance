extends "res://tests/scenarios/player.gd"
## Pictures of the whole interface in one run. PART=menu,hud,build,panels,sheet,overlay,tools,field picks some of them.


func part(id: String) -> bool:
	var p := OS.get_environment("PART")
	return p == "" or id in p.split(",")


func snap(name_: String, rest := 0.5) -> void:
	await t.wait(rest)
	await t.shot("ui_" + name_)


func cam(c: Vector2, d: float, yaw := 0.45, pitch := 0.75) -> void:
	w.camera.target = Geo.v3(c)
	w.camera.dist = d
	w.camera.yaw = yaw
	w.camera.pitch = pitch
	w.camera.snap_now()


func run(tree: SceneTree) -> void:
	t = tree
	if part("menu"):
		t.change_scene_to_file("res://scenes/menu.tscn")
		await t.wait(4)
		await snap("menu")
	Game.sim = Sim.new()
	if OS.get_environment("DEMO") != "":
		Game.sim.from_dict(FileAccess.open("res://assets/demo_factory.dat", FileAccess.READ).get_var())
		Game.sim.event = {}
		Game.sim.next_event = 99999.0
		Game.sim.money = 6000000.0
	else:
		Game.sim.new_game()
	t.change_scene_to_file("res://scenes/game.tscn")
	while t.current_scene == null or t.current_scene.find_children("*", "Hud", true, false).is_empty():
		await t.wait(0.5)
	await enter(t)
	await t.wait(4.0)
	if part("hud"):
		await snap("hud")
	if part("build"):
		await key(KEY_1)
		await snap("build")
	if part("info"):
		hud._open_shelf()
		hud._category = 0
		hud._fill_shelf()
		await t.wait(0.3)
		hud._show_info("munitions", hud._shelf_body.find_children("*", "MarginContainer", true, false)[10])
		await snap("info")
		hud._close_shelf()
	if part("days"):   # some history for the numbers
		var was: Dictionary = s.made.duplicate()
		var from := s.day
		for i in 1400:
			s.advance(0.06)
			if i % 4 == 0:
				hud.facts.tick()
			if i % 60 == 0:
				await t.process_frame
		for k: String in s.made:
			if s.made[k] != was.get(k, 0):
				print("made a day %s %.1f, facts %.1f" % [k, (s.made[k] - was.get(k, 0)) / (s.day - from), hud.facts.stage(k).made])
		for k: String in Defs.RAW:
			print("raw ", k, " ", hud.facts.stage(k).made, " used ", hud.facts.stage(k).used)
	if part("hud2"):
		cam(Vector2(-60, -40), 190.0)
		await snap("hud2", 1.5)
	if part("sheet"):
		ProductionView.product = "all"
		hud.open_flow()
		await snap("sheet_all", 1.5)
		hud.flow._hover("engine")
		await snap("sheet_hover", 0.3)
		for p: String in ["rifle", "shell", "tank"]:
			hud.flow._choose(p)
			await snap("sheet_" + p, 0.3)
		hud.close_flow()
	if part("inspector"):
		for id: String in ["machine_shop", "raw_yard"]:
			if s.first_of(id):
				hud.go_to(s.first_of(id))
				await snap("inspector_" + id, 1.5)
		hud.panel._scroll.scroll_vertical = 900
		hud.go_to(s.first_of("machine_shop"))
		await t.wait(0.4)
		hud.panel._scroll.scroll_vertical = 900
		await snap("inspector_low", 0.4)
		hud.close_panel()
	if part("overlay"):
		cam(Vector2(-80, -40), 260.0, 0.45, 0.85)
		for m: String in ChainView.MODES:
			hud.chain.set_mode(m)
			await snap("over_" + m, 1.2)
		hud.chain.set_mode("sections")
	if part("support"):
		for id: String in Defs.BUILD_ORDER.support:
			if not s.unlock(id):
				s.unlocked[id] = true
		cam(Vector2(-60, -40), 230.0, 0.45, 0.95)
		for id: String in ["repair_shop", "substation"]:
			hud.place(id)
			hud.tools.mouse = Vector2(800, 430)
			hud.tools._refresh(true)
			await snap("place_" + id, 0.6)
		hud.tools.set_mode("")
		hud._back_to = ""
		hud._close_shelf()
	if part("pipe"):
		var b := boiler()
		if b:
			cam(b.pos, 170.0, 0.45, 0.95)
			hud.use_pipe(b)
			var near: Array = s.buildings.values().filter(func(x: Building) -> bool: return x != b and s.check_pipe(b, x, s.pipe_way(b, x)) == "")
			near.sort_custom(func(x: Building, y: Building) -> bool: return x.distance(b.pos) < y.distance(b.pos))
			print("can heat ", near.map(func(x: Building) -> String: return x.def_id))
			if not near.is_empty():
				await t.wait(0.3)
				hud.tools.mouse = w.camera.unproject_position(near[0].center())
				hud.tools._refresh(true)
				await snap("pipe_preview", 0.4)
				for x: Building in near.slice(0, 3):
					if hud.tools.mode != "pipe":
						hud.use_pipe(b)
					hud.tools.mouse = w.camera.unproject_position(x.center())
					hud.tools._refresh(true)
					hud.tools._press_pipe()
				print("pipes laid ", s.pipes.size())
			hud.tools.set_mode("")
			hud.go_to(b)
			await snap("boiler", 1.5)
			hud.close_panel()
			hud.chain.set_mode("heat")
			cam(b.pos, 220.0, 0.45, 0.9)
			await snap("over_heat2", 1.0)
			hud.chain.set_mode("heat")
	if part("panels"):
		for id: String in ["logistics", "contracts", "designs", "workers", "finance", "range", "field"]:
			hud.open_panel(id)
			await snap("panel_" + id, 0.5)
		var list: Array = s.transport.routes.values()
		if not list.is_empty():
			hud.show_link(list[0].id)
			await snap("panel_link", 0.5)
		hud.close_panel()
	if part("dialog"):
		Dialog.pause(hud)
		await snap("pause", 0.5)
		Dialog.settings(hud)
		await snap("settings", 0.5)
		for c in hud.get_children():
			if c is Dialog:
				c.queue_free()
	if part("scale"):   # the largest interface size has the least room
		t.root.content_scale_factor = 1.3
		hud._open_shelf()
		hud._category = 0
		hud._fill_shelf()
		await snap("big_shelf", 1.0)
		hud._close_shelf()
		ProductionView.product = "tank"
		hud.open_flow()
		await snap("big_sheet", 1.5)
		hud.close_flow()
		hud._on_picked(s.first_of("machine_shop"))
		await snap("big_inspector", 1.0)
		hud.close_panel()
		t.root.content_scale_factor = 1.0
	if part("field"):
		await t.wait(0.3)
		hud.start_field("soldier", "gate", ["truck"])
		await snap("field", 4.0)


## A Boiler House near the middle of the plant, wherever there is room.
func boiler() -> Building:
	var b := s.first_of("boiler_house")
	if b:
		return b
	for r: float in [30.0, 50.0, 70.0, 90.0, 120.0]:
		for i in 24:
			var p := Vector2(-60, -40) + Vector2.from_angle(i * TAU / 24.0) * r
			if s.check_place("boiler_house", p, 0.0) == "":
				return s.build("boiler_house", p, 0.0)
	return null
