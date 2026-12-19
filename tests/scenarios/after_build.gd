extends "res://tests/scenarios/flora.gd"
## What building something costs, one part after the other. With nothing else running.
func tell(name_: String, what: Callable) -> Variant:
	var a := Time.get_ticks_usec()
	var out: Variant = what.call()
	print("COST %-28s %6.1f ms" % [name_, (Time.get_ticks_usec() - a) / 1000.0])
	return out


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	s.money = 1e9
	w.camera.focus(Vector3(-160, 0, -8), 70.0)
	await t.wait(5.0)
	var at := Vector2(173.5, 166.6)
	w.process_mode = Node.PROCESS_MODE_DISABLED
	Game.process_mode = Node.PROCESS_MODE_DISABLED
	await t.process_frame
	var b: Building = tell("build: sim and view", func() -> Building: return s.build("warehouse", at, 0.4))
	tell("topology", s._refresh_topology)
	tell("roads.build", func() -> void: w.roads.build(w))
	tell("cables", w._build_cables)
	tell("update_wear", func() -> void: w.land.update_wear(s))
	tell("lamps", w.roads.place_lamps)
	for i in 3: tell("prepare", func() -> void: s.transport.prepare(1200))
	tell("views", func() -> void: w._update_views(0.02, 0.02))
	tell("fleet", func() -> void: w.fleet.begin(); w.yard.refresh(); w.fleet.update())
	for i in 4: tell("sim tick", func() -> void: s._tick(0.05))
	while not WorkerThreadPool.is_task_completed(w.land._wear_job.task):
		await t.process_frame
	tell("land: the mask is ready", func() -> void: w.land._process(0.02))
	tell("land: set_focus", func() -> void: w.land.set_focus(w.camera.global_position))
	tell("demolish", func() -> void: s.demolish(b.id))
