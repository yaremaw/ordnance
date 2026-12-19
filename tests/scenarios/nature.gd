extends "res://tests/scenarios/player.gd"
## Trees that fall for a new building, and a lorry that drives into the lake and against the end of the country.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Ordnance Works")
	await enter(tree)
	for c in hud.get_children():
		if c is Dialog: c.close()
	Pace.set_process(false)
	hud.visible = false
	var at := Vector2(-60, 20)
	w.camera.focus(Geo.v3(at), 95.0)
	w.camera.pitch = 0.5
	w.camera.yaw = 0.6
	await t.wait(3.0)
	print("NATURE place: '", s.check_place("machine_shop", at, 0.0), "'")
	s._place("machine_shop", at, 0.0)
	await t.wait(1.0)
	await t.shot("fall1")
	await t.wait(0.7)
	await t.shot("fall2")
	await t.wait(4.0)
	await t.shot("fall3")
	hud.start_field("truck", "factory", [])
	await t.wait(1.5)
	var r: Rover = w.field.rovers[0]
	var shore := Geo.LAKE + Vector2.from_angle(PI) * (Geo.lake_r(PI) + 26.0)
	for v: Array in [["lake", shore, -PI * 0.5], ["end", Vector2(Geo.LAND.position.x - 12.0, 300), PI * 0.5]]:
		r.place(Geo.v3(v[1], Geo.height(v[1].x, v[1].y) + 0.6), v[2])
		for i in 11:
			if i < 3:
				r.linear_velocity = -r.global_basis.z * 14.0
			if i % 2 == 0:
				print("NATURE %s %.1f s at %s shore %.1f outside %.1f speed %.1f" % [v[0], i * 0.5, r.global_position.round(), Geo.shore(Geo.v2(r.global_position)), Geo.outside(Geo.v2(r.global_position)), r.linear_velocity.length()])
			if i == 5:
				await t.shot("drive_" + v[0])
			await t.wait(0.5)
