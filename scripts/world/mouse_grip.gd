class_name MouseGrip
extends RefCounted
## Takes the cursor away while the mouse turns the view and gives it back at the point that was clicked.
## It reads the system cursor once per frame instead of capturing the mouse, so the pointer speed set in Windows applies.
## The hidden cursor roams; near the edge of the window it is put back to the middle.


## The cursor of the system. Tests without a window put their own in its place.
class Cursor extends RefCounted:
	func place() -> Vector2i:
		return DisplayServer.mouse_get_position()

	func put(p: Vector2i) -> void:
		DisplayServer.warp_mouse(p - area().position)

	func area() -> Rect2i:
		return Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())

	func exists() -> bool:
		return DisplayServer.has_feature(DisplayServer.FEATURE_MOUSE)


static var cursor := Cursor.new()

## A worn mouse button lets go while it is held, mostly for 20 to 100 ms. Only after this many ms it counts as released.
## By the trace of 2026-12-19 it also lets go for 300 to 430 ms a few times a minute, and after a real release it closes
## again by itself for about 100 ms: a wait long enough for the first kept the view turning and the cursor hidden for up
## to a second after letting go. The user wants letting go to be quick; a long slip now stops the turn for a moment.
const SLACK := 150
static var worn := false   ## this mouse has done it

var at := Vector2i.ZERO        ## screen point that was clicked
var held := false
var _last := Vector2i.ZERO
var _first := Vector2.ZERO     ## moved between the click and now
var _since := 0


## Where the cursor is now. The engine only knows where the last event was, and after the cursor has been
## put back that is the wrong place for one picture.
static func pointer(view: Viewport) -> Vector2:
	if not cursor.exists():
		return view.get_mouse_position()
	return view.get_screen_transform().affine_inverse() * Vector2(cursor.place() - cursor.area().position)


## click: where the button went down, in the coordinates of the viewport. The cursor itself has moved on by now.
func take(view: Viewport, click: Vector2) -> void:
	if held:
		return
	held = true
	at = cursor.area().position + Vector2i((view.get_screen_transform() * click).round())
	_first = Vector2(cursor.place() - at)   # that much already turns the view
	_since = Time.get_ticks_msec()
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN
	_put(at)


## Steps in real pixels since the last call.
func poll() -> Vector2:
	if not held:
		return Vector2.ZERO
	var p := cursor.place()
	var d := Vector2(p - _last) + _first
	_first = Vector2.ZERO
	_last = p
	var area := cursor.area()
	var edge := mini(area.size.x, area.size.y)
	if Time.get_ticks_msec() - _since < 250 and area.grow(-edge / 6).has_point(at):
		_put(at)   # Windows may show it a moment longer: then it has to stand where it was clicked
	elif not area.grow(-edge / 3).has_point(p):
		_put(area.get_center())
	return d


func _put(p: Vector2i) -> void:
	cursor.put(p)
	_last = cursor.place()   # where it really is now, so a refused move does no harm


## What the hand did after letting go belongs to the cursor again.
func shift(by: Vector2) -> void:
	var a := cursor.area()
	at = (at + Vector2i(by)).clamp(a.position, a.end - Vector2i.ONE)


func release(mode := Input.MOUSE_MODE_VISIBLE) -> void:
	if not held:
		return
	held = false
	if DisplayServer.window_is_focused():
		cursor.put(at.clamp(cursor.area().position, cursor.area().end - Vector2i.ONE))
	Input.mouse_mode = mode
