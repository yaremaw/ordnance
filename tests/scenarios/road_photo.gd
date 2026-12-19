extends "res://tests/scenarios/player.gd"
## Photographs of an empty road through the forest, without interface. Pictures are twice as large as the window.
## KIND=gravel or asphalt (default gravel). The road is built in two pieces, so that the joint where one meets the next is
## in the pictures "joint_top" and "joint_slant"; "top" and "slant" look at a stretch from the game camera's angles.


func run(t: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Ordnance Works")
	await enter(t)
	await t.wait(1.0)
	s.money = 9e6
	var line := _straight()   # built like a player would, so the trees make way
	var kind := OS.get_environment("KIND") if OS.has_environment("KIND") else "gravel"
	var half := (line[0] + line[1]) * 0.5
	for piece: PackedVector2Array in [PackedVector2Array([line[0], half]), PackedVector2Array([half, line[1]])]:
		print("built ", s.build_road(piece, kind), " ", s.plan_road(piece, false, kind).error)
	await t.wait(3.0)
	for c in hud.get_children():
		if c is Dialog: c.close()
	hud.visible = false
	Pace.set_process(false)
	Pace.calm = false
	var sv := SubViewport.new()
	sv.size = Vector2i(2560, 1440)
	sv.world_3d = t.root.world_3d
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	t.root.add_child(sv)
	var eye := Camera3D.new()
	sv.add_child(eye)
	eye.environment = w.camera.environment
	eye.attributes = w.camera.attributes
	eye.far = w.camera.far
	eye.make_current()
	var all := Geo.length(line)
	w.camera.set_process(false)
	# place along the road, metres ahead that it looks, height, beside the middle, angle of view
	var dir := (line[-1] - line[0]).normalized()
	for v: Array in [["a_low", 0.055, 1.0, 1.2, 0.0, 45.0], ["b_low", 0.96, -1.0, 1.2, 0.0, 45.0], ["b_mid", 0.96, -1.0, 2.2, 0.0, 38.0],
			["joint_top", 0.5, 0.0, 34.0, 0.0, 36.0], ["joint_slant", 0.5, -1.0, 30.0, 0.0, 36.0], ["top", 0.3, 0.0, 34.0, 0.0, 36.0], ["slant", 0.3, -1.0, 30.0, 0.0, 36.0]]:
		if OS.has_environment("ONLY") and not v[0] in OS.get_environment("ONLY").split(","):
			continue
		var at := Way.at(line, all * float(v[1]))
		var to := at + dir * float(v[2]) * 60.0
		eye.fov = v[5]
		w.camera.focus(Vector3(at.x, 0, at.y), 20.0)
		if float(v[3]) > 10.0:   # from above, as the game camera sees it: straight down, or slanting from behind
			var from := at - dir * (0.4 if v[2] == 0.0 else 30.0)
			eye.look_at_from_position(Vector3(from.x, float(v[3]), from.y), Vector3(at.x, 0.0, at.y))
		else:
			eye.look_at_from_position(Vector3(at.x, float(v[3]), at.y), Vector3(to.x, float(v[3]) + 0.5, to.y))
		w.camera.global_transform = eye.global_transform
		await t.wait(4.0)
		w.camera.global_transform = eye.global_transform
		for n: Node in w.find_children("*", "", true, false):   # no signs and badges in the picture
			if n is SpriteBase3D or n is Label3D or n is MeshInstance3D and "badge" in String(n.name).to_lower():
				(n as Node3D).visible = false
				(n as VisualInstance3D).layers = 0
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await t.wait(0.5)
		await RenderingServer.frame_post_draw
		sv.get_texture().get_image().save_png("%s/road_%s.png" % [t.out, v[0]])
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		print(v[0], " ", at)


## The longest straight line over the land without hills, lake and railway, away from the other roads.
func _straight() -> PackedVector2Array:
	var best := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
	for k in 12:
		var d := Vector2.from_angle(PI * k / 12.0)
		for j in range(-12, 13):
			var o := Geo.LAND.get_center() + d.orthogonal() * j * 60.0
			var from := Vector2.INF
			var last := Vector2.INF
			for i in range(-95, 96):
				var p := o + d * i * 10.0
				var ok := Geo.inside(p, 12.0) and Geo.shore(p) > 25.0 and Geo.rail_distance(p) > 40.0 and Geo.road_distance(p) > 40.0 and p.distance_to(Vector2(-98, 74)) > 170.0 and not Geo.is_rough(p)
				if ok:
					if from == Vector2.INF: from = p
					last = p
					if from.distance_to(last) > best[0].distance_to(best[1]): best = PackedVector2Array([from, last])
				else: from = Vector2.INF
	print("straight ", best)
	return best
