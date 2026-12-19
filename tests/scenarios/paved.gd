extends "res://tests/scenarios/flora.gd"
## Pictures of the three kinds of road side by side, of a junction between them, and of the road tool's buttons.


func run(tree: SceneTree) -> void:
	Settings.v.hints = true
	Settings.v.quality = int(OS.get_environment("Q")) if OS.has_environment("Q") else 1
	Settings.changed.emit()
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	var i := 0
	var c: OrbitCamera = w.camera
	for kind: String in Defs.ROAD_ORDER:   # three beside each other, one across
		var l := PackedVector2Array([Vector2(-30, 178 + i * 16), Vector2(90, 178 + i * 16)])
		print(kind, " ", s.check_road(l))
		s.build_road(l, kind)
		i += 1
	s.build_road(PackedVector2Array([Vector2(20, 171), Vector2(26, 217)]), "asphalt")
	c.focus(Vector3(40, 0, 195), 62.0)
	c.yaw = 0.3
	c.pitch = 0.75
	await t.wait(4.0)
	hud.visible = false
	await t.shot("three")
	c.focus(Vector3(50, 0, 181), 26.0)
	c.pitch = 0.5
	await t.wait(2.0)
	await t.shot("near")
	c.focus(Vector3(60, 0, 209), 24.0)
	c.pitch = 0.95
	await t.wait(2.0)
	await t.shot("near2")
	hud.visible = true
	for v: Array in [["plant", Vector2(-60, -10), 150.0], ["yard", Vector2(-40, 10), 60.0], ["highway", Geo.GATE, 60.0]]:
		c.focus(Vector3(v[1].x, 0, v[1].y), v[2])
		c.yaw = 0.5
		c.pitch = 0.7
		await t.wait(2.5)
		await t.shot(v[0])
	hud.use_tool("road")
	RoadTool.kind = "asphalt"
	tools_pave()
	c.focus(Vector3(60, 0, 30), 90.0)
	await t.wait(3.0)
	for id: int in s.roads:   # over the main road
		if s.roads[id].kind == "slabs":
			await move(at(Way.at(s.roads[id].pts, 60.0)))
			break
	await t.wait(0.5)
	await t.shot("tool")
	var links := s.transport.routes.values()
	hud.show_link(links[0].id)
	await t.wait(0.8)
	await t.shot("link")
	for k in 3:
		var n := Engine.get_process_frames()
		await t.wait(2.0)
		print("tool frames a second: ", (Engine.get_process_frames() - n) / 2.0, " busy ", hud.tools.road.busy())
	hud.tools.set_mode("")
	await t.wait(2.0)
	var n := Engine.get_process_frames()
	await t.wait(2.0)
	print("without tool: ", (Engine.get_process_frames() - n) / 2.0)


func tools_pave() -> void:
	hud.tools.road.set_shape(RoadTool.PAVE)
