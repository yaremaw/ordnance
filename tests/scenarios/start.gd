extends Node
func run(t: SceneTree) -> void:
	Game.start_new("standard", "Ordnance Works")
	await t.wait(4)
	await t.shot("start_intro")
	var hud: Hud = t.current_scene.find_children("*", "Hud", true, false)[0]
	for c in hud.get_children():
		if c is Dialog: c.close()
	await t.wait(1)
	await t.shot("start")
	hud._dock_pressed("build")
	await t.wait(0.6)
	await t.shot("shelf")
