extends Node
## Waits for the graphics chip before a picture is begun and looks at the mouse meanwhile.
## Without this the engine waits blindly inside the driver, and a click is noticed up to one whole picture too late.
## Some of the waiting is always left to the driver, so the chip does not run dry.
## Works only while the view rests: turning and aiming keep the even rhythm of the driver.

const LEFT := 5.0      ## ms that stay with the driver
const MOST := 25.0
const EVERY := 90      ## pictures between two looks for spare time

var wait := 0.0        ## ms per picture
var blocked := 0.0
var calm := true       ## set by the camera
var _done := 0         ## when the scripts of this picture were finished
var _spent: Array[float] = []
var _sums: Array[float] = []   ## spent and waited together
var _since := 60
var _probing := false
var _over := 0
var _level := 0.0


class Last extends Node:
	func _process(_dt: float) -> void:
		Pace._done = Time.get_ticks_usec()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100000
	var l := Last.new()
	l.process_priority = 100000
	add_child(l)
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_on_drawn)
	else:
		set_process(false)


func _on_drawn() -> void:
	if _done and calm and Game.sim and DisplayServer.window_is_focused():
		measure((Time.get_ticks_usec() - _done) / 1000.0)


## spent: from the end of the scripts to the end of the drawing; that is work and the driver's waiting in one.
## How much of it is waiting shows when the wait here is raised now and then until the whole picture takes longer.
func measure(spent: float) -> void:
	_spent.append(spent)
	if _spent.size() > EVERY + 30:
		_spent.pop_front()
	if _probing:
		_over = _over + 1 if spent + wait > _level + 3.0 else 0
		if _over < 2 and wait < MOST:
			wait = minf(MOST, wait + 2.0)
			return
		_probing = false
		_since = 0
	_sums.append(spent + wait)
	if _sums.size() > 20:
		_sums.pop_front()
	_since += 1
	blocked = spent - _spent.min()
	wait = clampf(wait + clampf(0.3 * (blocked - LEFT), -3.0, 1.5), 0.0, MOST)
	if _since >= EVERY and _sums.size() >= 20:
		_probing = true
		_over = 0
		_level = _sums.reduce(func(x: float, y: float) -> float: return x + y) / _sums.size()


func _process(_dt: float) -> void:
	if Game.sim == null or not calm or wait < 1.0 or not DisplayServer.window_is_focused():
		return
	var end := Time.get_ticks_usec() + int(wait * 1000.0)
	while Time.get_ticks_usec() < end:
		OS.delay_msec(1)
		DisplayServer.process_events()
