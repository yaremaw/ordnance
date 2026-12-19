extends "res://tests/scenarios/look.gd"
## What the interface costs, part by part.
func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	await t.wait(2.0)
	Settings.v.resolution = 0
	Settings.changed.emit()
	w.camera.focus(Vector3(-70, 0, -50), 210.0)
	await t.wait(3.0)
	await took("UI all")
	hud.visible = false
	await took("UI hidden")
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	await took("UI hidden, asleep")
	hud.visible = true
	await took("UI shown, asleep")
	for c: Node in hud.get_children():
		if not c is CanvasItem or not c.visible: continue
		c.visible = false
		await took("UI without " + String(c.name) + " " + (c.get_script().resource_path.get_file() if c.get_script() else c.get_class()))
		c.visible = true
	hud.process_mode = Node.PROCESS_MODE_INHERIT
	await took("UI all")
