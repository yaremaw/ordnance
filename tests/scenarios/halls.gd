extends "res://tests/scenarios/late.gd"
## A look into every hall, all of them supplied. VIEWS=foundry,munitions limits it, NEAR=1 moves closer.


func run(tree: SceneTree) -> void:
	tree.process_frame
	load_demo()
	await enter(tree)
	hud.visible = false
	w.land.clock = float(OS.get_environment("CLOCK")) if OS.has_environment("CLOCK") else 0.4
	var only := OS.get_environment("VIEWS").split(",", false)
	var seen := {}
	for b: Building in Game.sim.buildings.values():
		if b.recipe != "":
			for k: String in Defs.RECIPES[b.recipe]["in"]:
				b.stock[k] = int(Defs.RECIPES[b.recipe]["in"][k]) * 2
			b.progress = 0.4
			b.working = true
	for b: Building in Game.sim.buildings.values():
		if seen.has(b.def_id) or not HallFloor.halls().has(b.def_id) or (only.size() and not only.has(b.def_id)):
			continue
		seen[b.def_id] = true
		var size: float = maxf(b.half.x, b.half.y)
		cam(b.pos, size * (1.4 if OS.has_environment("NEAR") else 2.3), b.yaw + 0.5, 0.62)
		await t.wait(5.0)
		await t.shot("h_" + b.def_id)
