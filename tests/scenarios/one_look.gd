extends "res://tests/scenarios/player.gd"
## Pictures of one building only, the one being worked on: ONE=<building id>. The Site Office is the one the game
## starts with; any other is placed near it. NOON=1 for the midday light.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Ordnance Works")
	await enter(tree)
	s.money = 9e6
	for c in hud.get_children():
		if c is Dialog: c.close()
	var id := OS.get_environment("ONE")
	var hq: Vector2 = s.buildings.values().filter(func(b: Building) -> bool: return b.role == "hq")[0].pos
	var at := hq
	if id != "site_office":
		at = hq + Vector2(45, 30)
		for d: Vector2 in [Vector2.ZERO, Vector2(10, 0), Vector2(0, 10), Vector2(-10, 0), Vector2(20, 10), Vector2(-20, -10)]:
			if s.check_place(id, at + d, 0.0) in ["", "Not enough money"]:
				at += d
				s._place(id, at, 0.0)
				break
		s._changed()
	hud.visible = false
	Pace.set_process(false)
	w.cutaway = 2   # roofs stay on: a look at the outside
	if OS.get_environment("NOON") != "":
		w.land.clock = 0.52
	var size: Vector2 = Defs.BUILDINGS[id].size
	var dist := maxf(size.length() * 1.6, 24.0) * (0.6 if OS.get_environment("CLOSE") != "" else 1.0)   # CLOSE=1: nearer
	var cam := w.camera
	for v: Array in [["front", 0.6, 0.45], ["corner", -0.5, 0.4], ["back", 2.6, 0.45], ["roof", 0.3, 0.95], ["back_high", 3.6, 0.8]]:
		cam.focus(Vector3(at.x, 3, at.y), dist); cam.yaw = v[1]; cam.pitch = v[2]
		await t.wait(3.0)
		await t.shot(id + "_" + v[0])
	if OS.get_environment("NOSHADOW") != "":   # the last view once more without the sun's shadows: what is shadow, what is paint?
		for l: DirectionalLight3D in w.find_children("*", "DirectionalLight3D", true, false):
			l.shadow_enabled = false
		await t.wait(1.0)
		await t.shot(id + "_noshadow")
