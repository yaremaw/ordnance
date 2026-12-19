extends "res://tests/scenarios/player.gd"
## Pictures of the entrance of the ready-made factory: the Site Office and the Log House by the road from the gate.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo(OS.get_environment("SAVE") if OS.has_environment("SAVE") else "res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	await t.wait(4.0)
	var a := s.first_of("site_office")
	var b := s.first_of("log_house")
	var mid := (a.center() + b.center()) * 0.5 if a and b else (a if a else b).center()
	for x: Array in [[mid, 70.0, "entrance"], [b.center() if b else mid, 34.0, "entrance_house"]]:
		w.camera.focus(x[0], x[1])
		await t.wait(2.5)
		await t.shot(x[2])
