extends "res://tests/scenarios/look.gd"
## Where the time of a picture goes: scripts, drawing on the processor, the graphics chip, waiting.
var pre := 0
var post := 0
var sums := {}

func add(k: String, x: float) -> void: sums[k] = sums.get(k, 0.0) + x

func go(name_: String) -> void:
	for i in 15: await t.process_frame
	sums = {}
	var n := 0
	var a := Time.get_ticks_usec()
	var last_post := 0
	while Time.get_ticks_usec() - a < 1500000:
		await RenderingServer.frame_pre_draw
		var x := Time.get_ticks_usec()
		if last_post: add("outside", x - last_post)
		await RenderingServer.frame_post_draw
		last_post = Time.get_ticks_usec()
		add("draw+swap", last_post - x)
		add("setup", RenderingServer.get_frame_setup_time_cpu() * 1000)
		for v in vps:
			add("cpu", RenderingServer.viewport_get_measured_render_time_cpu(v) * 1000)
			add("gpu", RenderingServer.viewport_get_measured_render_time_gpu(v) * 1000)
		add("process", Performance.get_monitor(Performance.TIME_PROCESS) * 1000000)
		n += 1
	var s_ := "%-24s %.1f ms:" % [name_, (Time.get_ticks_usec() - a) / 1000.0 / n]
	for k: String in sums: s_ += "  %s %.1f" % [k, sums[k] / n / 1000.0]
	print(s_, "  draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

var vps := []

func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	var sc: Screen3D = w.find_children("*", "Screen3D", true, false)[0]
	Pace.set_process(false); Pace.calm = false
	Engine.max_fps = 0
	vps = [sc._vp.get_viewport_rid(), t.root.get_viewport_rid()]
	for v in vps: RenderingServer.viewport_set_measure_render_time(v, true)
	var c: Node = w.camera
	c.focus(Vector3(-60, 0, -10), 150.0); c.yaw = 0.5; c.pitch = 0.7
	await t.wait(3.0)
	sc.set_process(true)
	print("size ", sc._vp.size, " fast ", sc.is_fast(), " count ", sc._count)
	await go("full")
	Settings.v.resolution = 0
	sc.set_process(false)
	var was := sc._vp.size
	sc._vp.size = was / 4
	await go("tiny")
	w.process_mode = Node.PROCESS_MODE_DISABLED
	await go("tiny, world still")
	Game.process_mode = Node.PROCESS_MODE_DISABLED
	await go("+ game still")
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	await go("+ hud still")
	hud.visible = false
	await go("+ hud hidden")
	w.visible = false
	await go("+ no world")
	sc.visible = false
	sc._vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await go("+ no 3D picture")
	t.root.size = Vector2i(400, 225)
	await go("+ small window")
