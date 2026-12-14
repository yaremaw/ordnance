extends "res://tests/scenarios/late.gd"
## Fixed set of views for judging the graphics.


func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	hud.visible = false
	var views := {
		"wide": [Vector2(-20, 10), 400, 0.45, 0.85], "mid": [Vector2(-40, -50), 150, 0.6, 0.62], "close": [Vector2(-10, -40), 60, 0.9, 0.5],
		"ship": [Vector2(215, 5), 130, -0.6, 0.6], "rail": [Vector2(10, -160), 100, 0.35, 0.5], "woods": [Vector2(-200, 150), 110, 2.4, 0.3],
		"range": [Vector2(125, -100), 120, 0.6, 0.55], "low": [Vector2(-40, 0), 150, 2.6, 0.24], "yard": [Vector2(-30, -20), 34, 0.4, 0.6],
		"road": [Vector2(-190, 40), 70, 0.4, 0.7], "coast": [Vector2(225, 90), 130, -0.3, 0.4], "top": [Vector2(0, 0), 420, 0.0, 1.5],
	}
	var only := OS.get_environment("VIEWS").split(",", false)
	w.land.clock = 0.4
	for k: String in views:
		if only.size() and not only.has(k):
			continue
		var v: Array = views[k]
		cam(v[0], v[1], v[2], v[3])
		await t.wait(1.0)
		await t.shot("g_" + k)
	for k: String in ["night", "dusk"]:
		if only.size() and not only.has(k):
			continue
		w.land.clock = 0.97 if k == "night" else 0.76
		cam(Vector2(-30, -40), 140, 0.6, 0.45)
		await t.wait(1.0)
		await t.shot("g_" + k)
