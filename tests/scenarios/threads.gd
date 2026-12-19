extends "res://tests/scenarios/logistics.gd"
## Looks at one hall after the other in quick succession while ways are searched on other threads: nothing may hang.
## Run with WET=1. ROUNDS: how often.


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	Game.speed = 3
	var halls: Array = s.buildings.values().filter(func(x: Building) -> bool: return HallFloor.useful(x.def_id))
	var n := 0
	var lost := 0
	for r in int(OS.get_environment("ROUNDS")) if OS.has_environment("ROUNDS") else 4:
		for x: Building in halls:
			w.camera.focus(x.center(), 60)
			for i in [40, 260, 12, 120][r % 4]:
				if i % 60 == 0:
					s.fill_stocks()
				await t.process_frame
				n += 1
			for f: FloorView in w.yard.floors.values():
				lost += f.lines
				f.lines = 0
		printerr("round %d at %d s" % [r, Time.get_ticks_msec() / 1000])
	expect(lost == 0, "%d pictures with searches on other threads, %d ways not found" % [n, lost])
