extends "res://tests/scenarios/late.gd"
## Vehicles side by side in the paint of every specification, for judging models and camouflage.


func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	hud.visible = false
	w.land.clock = 0.42
	var at := Vector3(-40, 0, 100)
	var x := 0.0
	for spec in ["", "desert", "arctic"]:
		var z := 0.0
		for id in ["tank", "spg", "apc", "howitzer"]:
			var n := Models.make(id, spec)
			n.position = at + Vector3(x, 0, z)
			n.rotation.y = 2.5
			w.add_child(n)
			z += 8.5
		x += 9.0
	for id in ["truck", "locomotive"]:
		var n := Models.make(id)
		n.position = at + Vector3(x, 0, 4)
		n.rotation.y = 2.5
		w.add_child(n)
		x += 8.0
	w.camera.target = at + Vector3(14, 0, 12)
	w.camera.dist = 44
	w.camera.yaw = 0.5
	w.camera.pitch = 0.5
	w.camera.snap_now()
	await t.wait(1)
	await t.shot("p_all")
	w.camera.target = at + Vector3(5, 1, 4)
	w.camera.dist = 20
	w.camera.snap_now()
	await t.wait(1)
	await t.shot("p_near")
