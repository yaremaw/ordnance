class_name Trace
extends Node
## Records what the mouse and the camera did in every picture, to look up a jump that the player reports.
## Stays on this computer: user://trace.csv, overwritten by every session, the last 20 minutes.

const HEAD := "ms,dt,field,aim,turn,mode,cursor_x,cursor_y,pointer_x,pointer_y,x,y,z,pitch,yaw,want_yaw,lead_x,lead_z,kick,shake,fast,wait,blocked,buttons,focus"

var world: World
var _rows: Array[PackedFloat32Array] = []
var _next := 0


func _init(w: World) -> void:
	world = w
	process_priority = 50


func _process(dt: float) -> void:
	var c := world.camera
	var f := world.field
	var m := DisplayServer.mouse_get_position()
	var p := f.pointer if f else Vector2.ZERO
	var row := PackedFloat32Array([Time.get_ticks_msec(), dt * 1000.0, f != null, f != null and f.view.looking, f._turning if f else c._turning != 0, Input.mouse_mode, m.x, m.y, p.x, p.y,
		c.position.x, c.position.y, c.position.z, c.rotation.x, c.rotation.y, f.yaw if f else c.yaw, f._lead.x if f else 0.0, f._lead.z if f else 0.0, f._kick.length() if f else 0.0, c._shake,
		c._screen.is_fast(), Pace.wait, Pace.blocked, Input.get_mouse_button_mask(), get_window().has_focus()])
	if _rows.size() < 40000:
		_rows.append(row)
	else:
		_rows[_next] = row
		_next = (_next + 1) % _rows.size()


func _exit_tree() -> void:
	if _rows.is_empty():
		return
	var out := FileAccess.open("user://trace.csv", FileAccess.WRITE)
	if out == null:
		return
	out.store_line(HEAD)
	for i in _rows.size():
		var r := _rows[(_next + i) % _rows.size()]
		var s := PackedStringArray()
		for x in r:
			s.append(str(snappedf(x, 0.0001)))
		out.store_line(",".join(s))
