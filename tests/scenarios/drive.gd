extends Node
## Drives vehicles over the obstacle course by themselves. KIND=tank,apc  Prints what the drivetrain does.

func run(t: SceneTree) -> void:
	Models.setup()
	var root := Node3D.new()
	t.root.add_child(root)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 42
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("8fa0a8")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("a8b4c0")
	root.add_child(env)
	var floor_ := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 2, 400)
	Arena._add(floor_, box, Transform3D(Basis.IDENTITY, Vector3(0, -1, 0)))
	root.add_child(floor_)
	var fm := MeshInstance3D.new()
	fm.mesh = PlaneMesh.new()
	fm.mesh.size = Vector2(400, 400)
	root.add_child(fm)
	root.add_child(Models.make("obstacle_course"))
	root.add_child(Arena.building_body("obstacle_course"))
	for k: String in OS.get_environment("KIND").split(",", false):
		var r := Rover.create(k)
		root.add_child(r)
		r.crewed = true
		r.place(Vector3(-48, 0, 0), -PI / 2)
		var path := PackedVector3Array([Vector3(-30, 0, 0), Vector3(0, 0, 0), Vector3(32, 0, 0), Vector3(52, 0, 0), Vector3(60, 0, 14), Vector3(50, 0, 26), Vector3(30, 0, 26)])
		var ix := [0]
		var gears := []
		r.shifted.connect(func(g: int) -> void: gears.append(g))
		var n := 0
		var worst := 0.0
		var us := 0
		while n < 60 * 45:
			await t.physics_frame
			n += 1
			if n > 60 and r.follow(path, ix, float(OS.get_environment("CRUISE")) if OS.has_environment("CRUISE") else 6.0):
				break
			worst = maxf(worst, rad_to_deg(acos(clampf(r.global_basis.y.y, -1, 1))))
			cam.position = r.global_position + Vector3(6, 5, 13)
			cam.look_at(r.global_position + Vector3(0, 0.8, 0))
			if n % 60 == 0:
				print("%s %4.1fs x %6.1f y %5.2f z %5.1f  v %5.1f  gear %d rpm %4d load %.1f tilt %4.1f  pitch %5.1f touch %d slip %.1f" % [k, n / 60.0, r.position.x, r.position.y, r.position.z, r.speed, r.gear, r.rpm, r.load_now,
					worst, rad_to_deg(asin(-r.global_basis.z.y)), r.wheels.filter(func(w: Dictionary) -> bool: return w.touch).size(), r.slip])
				worst = 0.0
			if OS.has_environment("SHOTS") and n % int(OS.get_environment("SHOTS")) == 0:
				await t.shot("d_%s_%02d" % [k, n / int(OS.get_environment("SHOTS"))])
		print(k, " done in ", n / 60.0, " s, gears ", gears)
		r.queue_free()
