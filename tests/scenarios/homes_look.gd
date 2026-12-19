extends "res://tests/scenarios/player.gd"
## Pictures of a row of homes and workshops near the start, to judge colours and wear.


var spots := {}


func _put(id: String, at: Vector2, yaw: float) -> void:
	for d: Vector2 in [Vector2.ZERO, Vector2(8, 0), Vector2(0, 8), Vector2(-8, 0), Vector2(0, -8), Vector2(16, 8), Vector2(-16, -8)]:
		if s.check_place(id, at + d, yaw) in ["", "Not enough money"]:
			s._place(id, at + d, yaw)
			spots[id] = at + d
			return
	print("no place for ", id, ": ", s.check_place(id, at, yaw))


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Ordnance Works")
	await enter(tree)
	s.money = 9e6
	for c in hud.get_children():
		if c is Dialog: c.close()
	var hq: Vector2 = s.buildings.values().filter(func(b: Building) -> bool: return b.role == "hq")[0].pos
	var o := hq + Vector2(40, 30)
	var row := ["dormitory", "drawing_office", "housing", "design_bureau", "forge", "boiler_hut"]
	for i in row.size():
		_put(row[i], o + Vector2((i % 3) * 30, (i / 3) * 28), 0.0)
	s._changed()
	hud.visible = false
	Pace.set_process(false)
	var cam := w.camera
	w.cutaway = 2   # roofs stay on: these are looks at the outside
	if OS.get_environment("NOON") != "":
		w.land.clock = 0.52
	for v: Array in [["homes_a", o + Vector2(30, 10), 70.0, 0.5, 0.6], ["homes_b", o + Vector2(20, 0), 45.0, 2.6, 0.45]]:
		cam.focus(Vector3(v[1].x, 0, v[1].y), v[2]); cam.yaw = v[3]; cam.pitch = v[4]
		await t.wait(4.0)
		await t.shot(v[0])
	cam.focus(Vector3(hq.x, 3, hq.y), 30.0); cam.yaw = 0.6; cam.pitch = 0.45
	await t.wait(3.0)
	await t.shot("close_hq")
	for v: Array in [["close_logs", "drawing_office", 24.0], ["close_barrack", "dormitory", 30.0], ["close_block", "housing", 34.0],
			["close_office", "design_bureau", 34.0], ["close_forge", "forge", 26.0]]:
		if not spots.has(v[1]): continue
		var at: Vector2 = spots[v[1]]
		cam.focus(Vector3(at.x, 3, at.y), v[2]); cam.yaw = 0.35; cam.pitch = 0.32
		await t.wait(3.0)
		await t.shot(v[0])
