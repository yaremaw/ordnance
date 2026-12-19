extends Node
## Helpers that drive the game through real mouse and key events.
var t: SceneTree
var hud: Hud
var w: World
var s: Sim

## A cursor for runs without a window. As in Windows the game hears of a new place one picture later.
class FakeCursor extends MouseGrip.Cursor:
	var at := Vector2i(800, 450)
	var puts := 0
	func place() -> Vector2i: return at
	func put(p: Vector2i) -> void:
		at = p
		puts += 1
		_tell.call_deferred()
	func area() -> Rect2i: return Rect2i(0, 0, 1600, 900)
	func exists() -> bool: return true
	func _tell() -> void:
		await (Engine.get_main_loop() as SceneTree).process_frame
		var e := InputEventMouseMotion.new()
		e.device = 7
		e.position = at
		e.global_position = at
		Input.parse_input_event(e)

## Moves the mouse itself, not only an event.
func warp(p: Vector2) -> void:
	if MouseGrip.cursor is FakeCursor:
		MouseGrip.cursor.put(Vector2i(p))
	else:
		t.root.warp_mouse(p)

var moved := 0    ## and mouse movements
var foreign := 0  ## clicks and keys that came from somewhere else, such as a person at the computer

func _input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventKey) and not e.is_echo():
		if e.device == 7:
			return
		foreign += 1
		print("   foreign input: ", e.as_text(), " pressed ", e.is_pressed(), " at ", e.get("position"))

	elif e is InputEventMouseMotion and e.device != 7:
		moved += 1

func enter(tree: SceneTree) -> void:
	t = tree
	if DisplayServer.get_name() == "headless":
		MouseGrip.cursor = FakeCursor.new()
	await t.wait(2.5)
	while t.current_scene == null or t.current_scene.find_children("*", "Hud", true, false).is_empty():   # an older save is being changed
		await t.wait(0.5)
	while DisplayServer.get_name() != "headless" and t.current_scene.get_children().any(func(n: Node) -> bool: return n is CanvasLayer and n.layer == 90):
		await t.wait(0.5)   # the cover is still on
	hud = t.current_scene.find_children("*", "Hud", true, false)[0]
	w = hud.world
	s = hud.sim
	t.root.notification(Node.NOTIFICATION_WM_MOUSE_ENTER)

func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.device = 7
	e.position = p
	e.global_position = p
	if MouseGrip.cursor is FakeCursor and e is InputEventMouseMotion:
		MouseGrip.cursor.at = Vector2i(p)
	Input.parse_input_event(e)
	await t.process_frame
	await t.process_frame

func press(down: bool, p: Vector2, b := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.device = 7
	e.pressed = down
	e.position = p
	e.global_position = p
	Input.parse_input_event(e)
	await t.process_frame
	await t.process_frame

func click(p: Vector2) -> void:
	await move(p)
	await press(true, p)
	await press(false, p)

func key(k: int) -> void:
	for d in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.device = 7
		e.physical_keycode = k
		e.pressed = d
		Input.parse_input_event(e)
		await t.process_frame

func at(c: Vector2) -> Vector2:
	return w.camera.unproject_position(Geo.v3(c))

func on(b: Building) -> Vector2:
	return w.camera.unproject_position(b.center() + Vector3(0, 2, 0))

## Clicks a visible button by its text.
func button(text: String, from: Node = hud) -> void:
	for b: Button in from.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(text):
			await click(b.get_global_rect().get_center())
			return
	for l: Label in from.find_children("*", "Label", true, false):
		if l.is_visible_in_tree() and l.text.begins_with(text):
			await click(l.get_global_rect().get_center())
			return
	print("!! no button ", text)

func place(name_: String, cat: String, c: Vector2) -> Building:
	if not hud._shelf.visible:
		await key(KEY_1)
	await button(cat)
	await t.wait(0.2)
	await button(name_, hud._shelf)
	await click(at(c))
	var last: Building
	for b: Building in s.buildings.values(): last = b
	return last
