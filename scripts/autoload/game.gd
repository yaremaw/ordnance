extends Node
## Owns the running simulation, time speed, saves and scene changes.

var testing := false   ## started by a test script
## Games from before the small start keep their files (save.dat and so on), they are not opened any more.
var manual_path := "user://works_save.dat"
var autosave_path := "user://works_autosave.dat"
var sandbox_path := "user://works_sandbox.dat"   ## kept apart, so playing around never replaces the campaign
const SPEEDS := [0.0, 1.0, 2.0, 4.0]

var sim: Sim
var speed := 1
var _last_speed := 1
var paused_by_ui := 0   ## open dialogs that stop time
var _auto := 0.0


func _ready() -> void:
	if "--windowed-test" in OS.get_cmdline_user_args():  # tests never touch the player's saves
		testing = true
		AudioServer.set_bus_mute(0, true)   # nobody wants to hear the tests
		manual_path = "user://test_save.dat"
		autosave_path = "user://test_autosave.dat"
		sandbox_path = "user://test_sandbox.dat"


func start_new(difficulty: String, company: String, sandbox := false) -> void:
	sim = Sim.new()
	sim.new_game(difficulty, company, 0, sandbox)
	_enter()


## Sandbox that starts with a complete, running factory.
func start_demo(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	sim = Sim.new()
	sim.from_dict(f.get_var())
	sim.make_sandbox()
	sim.company = "Sandbox"
	_enter()


func save_path() -> String:
	var best := ""
	var newest := 0
	for p: String in [manual_path, autosave_path, sandbox_path]:
		var t := FileAccess.get_modified_time(p) if FileAccess.file_exists(p) else 0
		if t > newest and _read(p) != null:
			newest = t
			best = p
	return best


func save_info() -> Dictionary:
	var p := save_path()
	if p == "":
		return {}
	var d: Variant = _read(p)
	return {"company": d.company, "day": int(d.day) + 1, "money": d.money, "sandbox": d.get("sandbox", false)} if d is Dictionary else {}


func _read(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8:
		return null
	var d: Variant = f.get_var()
	return d if d is Dictionary and d.get("version", 0) == 9 else null


func load_game() -> bool:
	var d: Variant = _read(save_path())
	if d == null:
		return false
	sim = Sim.new()
	sim.from_dict(d)
	_enter()
	return true


func save_game(auto := false) -> bool:
	if sim == null or sim.transport.old_bays:   # still being rebuilt
		return false
	var f := FileAccess.open(sandbox_path if sim.sandbox else (autosave_path if auto else manual_path), FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(sim.to_dict())
	return true


func _enter() -> void:
	speed = 1
	paused_by_ui = 0
	_auto = 0.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")


## The grey map for trying out the tank. It has no factory and no save.
func start_proving() -> void:
	sim = null
	get_tree().change_scene_to_file("res://scenes/proving_ground.tscn")


func to_menu() -> void:
	if sim and Settings.v.autosave:
		save_game(true)
	sim = null
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func set_speed(i: int) -> void:
	if i > 0:
		_last_speed = i
	speed = i


func toggle_pause() -> void:
	set_speed(_last_speed if speed == 0 else 0)


func time_scale() -> float:
	return 0.0 if paused_by_ui > 0 else SPEEDS[speed]


func _process(dt: float) -> void:
	if sim == null:
		return
	sim.advance(minf(dt, 0.1) * time_scale())
	_auto += dt
	if _auto > 120.0:
		_auto = 0.0
		if Settings.v.autosave:
			save_game(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and sim and Settings.v.autosave:
		save_game(true)
