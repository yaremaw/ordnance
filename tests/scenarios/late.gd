extends "res://tests/scenarios/player.gd"
func load_demo() -> void:
	Game.sim = Sim.new()
	var f := FileAccess.open("res://assets/demo_factory.dat", FileAccess.READ)
	Game.sim.from_dict(f.get_var())
	Game.sim.event = {}
	Game.sim.next_event = 99999.0
	Game.sim.money = 6000000
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func cam(c: Vector2, d: float, yaw := 0.45, pitch := 0.7) -> void:
	w.camera.target = Geo.v3(c)
	w.camera.dist = d
	w.camera.yaw = yaw
	w.camera.pitch = pitch
	w.camera.snap_now()

func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	s.offers.append(s.make_contract()); s.offers.append(s.make_contract()); s.offers.append(s.make_contract())
	s.accept_offer(s.offers[0].id)
	s.orders_changed.emit()
	cam(Vector2(-40, 0), 420)
	await t.wait(1)
	await t.shot("l_wide")
	for p in ["contracts", "designs", "workers", "range"]:
		hud.open_panel(p)
		await t.wait(0.4)
		await t.shot("l_" + p)
	hud.close_panel()
	cam(s.first_of("shipyard").pos, 150, -0.6, 0.6)
	await t.wait(3)
	await t.shot("l_ship")
	cam(s.first_of("rail_station").pos, 130, 0.3, 0.6)
	await t.wait(1)
	await t.shot("l_rail")
	for id in ["vehicle_assembly", "rail_station", "warehouse", "foundry"]:
		hud._show_building(id)
		await t.wait(1.2)
		await t.shot("l_b_" + id)
	hud.close_panel()
	hud.visible = false
	w.land.clock = 0.97
	cam(Vector2(-40, 0), 260, 0.6, 0.6)
	await t.wait(1)
	await t.shot("l_night")
	w.land.clock = 0.78
	await t.wait(1)
	await t.shot("l_dusk")
	hud.visible = true
	w.land.clock = 0.4
	s.fire_event("fire")
	await t.wait(1)
	await t.shot("l_event")
