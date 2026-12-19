class_name Screen3D
extends CanvasLayer
## Draws the 3D world of a camera into a texture of its own and shows it behind the interface.
## That way the world can have fewer pixels than the window while the interface stays sharp, and the edge
## smoothing costs one pass. (The engine's own 3D scaling takes 25 ms a frame on Intel graphics.)

const FAST := 0.78   ## share of the usual width and height
const SMART := 4     ## edge smoothing that puts several pictures together, see gather.gdshader
const AUTO := 4      ## 3D resolution that follows the frame rate
## Steps of the automatic resolution in millions of pixels.
const STEPS: Array[float] = [0.62, 0.8, 0.95, 1.15, 1.45, 1.9, 2.6, 3.7, 5.5, 8.3]
const PLACES := [Vector2(0.0, -0.17), Vector2(-0.25, 0.17), Vector2(0.25, -0.39), Vector2(-0.375, -0.06), Vector2(0.125, 0.28),
	Vector2(-0.125, -0.28), Vector2(0.375, 0.06), Vector2(-0.44, 0.39)]

var source: Camera3D
## While the view turns or is dragged: fewer pixels on a slow graphics chip. Nobody sees detail in a moving picture, everybody sees it jerk.
var moving := false
var _vp := SubViewport.new()
var _cam := Camera3D.new()
var _twin := SubViewport.new()   ## takes turns with the first one while several pictures are put together
var _twin_cam := Camera3D.new()
var _fast := SubViewport.new()   ## a second, smaller picture: resizing one takes far too long
var _fast_cam := Camera3D.new()
var _hold := 0.0
var _slow := false
var _ms := 16.0
var _rect := TextureRect.new()
var _sums: Array[SubViewport] = [SubViewport.new(), SubViewport.new()]   ## the gathered picture: one is read while the other is written
var _sum_mats: Array[ShaderMaterial] = []
var _turn := 0
var _count := 0              ## pictures since the camera came to rest
var _last := Transform3D()
var _last_fov := 0.0
var _smart := false
var _step := 0               ## of STEPS
var _watch := 0.0            ## seconds in which the frame rate was measured for the automatic resolution
var _watched := 0
var _was := 0.0              ## ms before the last step down
var _locked := 0.0           ## seconds until a finer step is tried again
static var tune := {}   ## uniforms of screen.gdshader to try out in tests, over those of the quality


func _init(camera: Camera3D) -> void:
	source = camera
	layer = -1
	process_priority = 500   # when the camera stands where it will stand in this picture


func _ready() -> void:
	for pair: Array in [[_vp, _cam], [_twin, _twin_cam], [_fast, _fast_cam]]:
		var v: SubViewport = pair[0]
		v.audio_listener_enable_3d = false
		v.gui_disable_input = true
		v.world_3d = source.get_world_3d()
		v.add_child(pair[1])
		pair[1].make_current()
	add_child(_fast)
	# children are drawn before their parents: first the world, then the two that gather
	add_child(_sums[1])
	_sums[1].add_child(_sums[0])
	_sums[0].add_child(_vp)
	_sums[0].add_child(_twin)
	for i in 2:
		var v := _sums[i]
		v.disable_3d = true
		v.transparent_bg = true
		v.gui_disable_input = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/gather.gdshader")
		_sum_mats.append(m)
		var r := ColorRect.new()
		r.material = m
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(r)
	for i in 2:
		_sum_mats[i].set_shader_parameter("before", _sums[1 - i].get_texture())
	_fast.msaa_3d = Viewport.MSAA_DISABLED
	_step = _first_step()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.texture = _vp.get_texture()
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_rect.material = ShaderMaterial.new()
	_rect.material.shader = load("res://shaders/screen.gdshader")
	_rect.material.set_shader_parameter("grade", load("res://assets/textures/grade.res"))
	add_child(_rect)
	get_tree().root.size_changed.connect(_resize)
	Settings.changed.connect(func() -> void:
		_step = _first_step() if Settings.v.resolution != AUTO else _step
		_locked = 0.0
		_was = 0.0
		_resize())
	get_tree().root.disable_3d = true
	_resize()
	use_fast(false)


func _exit_tree() -> void:
	get_tree().root.disable_3d = false


func _resize() -> void:
	var aa: int = Settings.v.antialiasing
	var window := get_tree().root.size
	_vp.size = Vector2i(Vector2(window) * share()).max(Vector2i(64, 64))
	_vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_DISABLED][aa]
	_smart = aa == SMART
	_count = 0
	_watch = 0.0
	_watched = 0
	for v in _sums:
		v.size = window if _smart else Vector2i(2, 2)
		for r in v.get_children():
			if r is ColorRect:
				r.size = Vector2(v.size)
	_vp.mesh_lod_threshold = [4.0, 2.5, 1.0][Settings.v.quality]
	_twin.size = _vp.size if aa == SMART else Vector2i(2, 2)
	_twin.mesh_lod_threshold = _vp.mesh_lod_threshold
	_fast.size = Vector2i(Vector2(_vp.size) * FAST).max(Vector2i(64, 64))
	_fast.mesh_lod_threshold = maxf(2.5, _vp.mesh_lod_threshold)
	_rect.material.set_shader_parameter("smooth_edges", aa > 0)
	_rect.material.set_shader_parameter("sharpen", 0.05 if share() > 0.95 else 0.12)
	_show()


## Width of the 3D picture as a part of the window.
func share() -> float:
	if Settings.v.resolution != AUTO:
		return Settings.RESOLUTIONS[Settings.v.resolution]
	return _share_of(_step)


func _share_of(step: int) -> float:
	var w := get_tree().root.size
	return minf(1.0, sqrt(STEPS[step] * 1.0e6 / maxf(1.0, w.x * w.y)))


func _first_step() -> int:
	return 1 if RenderingServer.get_video_adapter_type() != RenderingDevice.DEVICE_TYPE_DISCRETE_GPU else STEPS.size() - 1


## Finds the finest picture that keeps the frame rate the player asked for. Looks only while the view rests.
func _follow_rate(dt: float) -> void:
	_locked = maxf(0.0, _locked - dt)
	if Settings.v.resolution != AUTO or is_fast() or _count < 10 or dt > 0.12 or Game.sim == null or not DisplayServer.window_is_focused():
		return
	_watch += dt
	_watched += 1
	if _watch < 3.0:
		return
	var ms := _watch * 1000.0 / _watched
	var goal: float = 1000.0 / Settings.v.goal
	_watch = 0.0
	_watched = 0
	var to := _step
	if _was > 0.0 and ms > _was * 0.97 and ms > goal * 1.03:   # fewer pixels did not help, so it is something else
		to = _step + 1
		_locked = 90.0
		_was = 0.0
	elif ms > (goal * 1.03 if _step > 1 else 31.0) and _step > 0 and _locked == 0.0:   # the coarsest one only below 32 pictures a second
		to = _step - 1
		_was = ms
	elif ms < (goal * 0.8 if _step > 0 else 25.0) and _share_of(_step) < 1.0 and _locked == 0.0:
		to = _step + 1
		_was = 0.0
	else:
		if _was > 0.0:
			_locked = 60.0
		_was = 0.0
	if to != _step:
		_step = to
		_resize()


## Which picture is on the screen.
func _show() -> void:
	var fast := is_fast()
	var sum := _smart and not fast and _count > 0
	_rect.texture = (_fast if fast else _sums[_turn] if sum else _vp).get_texture()
	_rect.material.set_shader_parameter("gathered", sum)
	var env := source.get_world_3d().environment
	_rect.material.set_shader_parameter("plain", env != null and env.get_meta("plain", false))
	# the illustrated look (2026-12-18): brushed surfaces and outlines; the steps are measured in pixels of the picture shown
	_rect.material.set_shader_parameter("reach", 1.0 if sum else share() * (FAST if fast else 1.0))
	var low: bool = Settings.v.quality == 0   # the brush costs about 4 ms on Intel graphics: Low keeps only the colours
	_rect.material.set_shader_parameter("paint", 0.0 if low else 0.6)
	_rect.material.set_shader_parameter("ink", 0.0 if low else 0.55)
	for k: String in tune:
		_rect.material.set_shader_parameter(k, tune[k])


## Moves the camera by a part of a pixel and adds the picture to the ones before.
func _gather() -> void:
	var still := _last.is_equal_approx(_cam.global_transform) and _last_fov == _cam.fov
	_last = _cam.global_transform
	_last_fov = _cam.fov
	for v in _sums:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not _smart or is_fast() or not still:
		if _count > 0:
			_count = 0
			_cam.set_perspective(source.fov, source.near, source.far)
			_twin.render_target_update_mode = SubViewport.UPDATE_DISABLED
			if not is_fast():
				_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_show()
		return
	var second := _count % 2 == 1
	var at: Vector2 = PLACES[_count / 2 % PLACES.size()]
	var tall := 2.0 * source.near * tan(deg_to_rad(source.fov) * 0.5)
	var now := _twin if second else _vp
	var last := _vp if second else _twin
	now.render_target_update_mode = SubViewport.UPDATE_ONCE
	last.render_target_update_mode = SubViewport.UPDATE_DISABLED
	(_twin_cam if second else _cam).set_frustum(tall, Vector2(at.x, -at.y) / float(_vp.size.y) * tall, source.near, source.far)
	_turn = 1 - _turn
	var m := _sum_mats[_turn]
	m.set_shader_parameter("now", now.get_texture())
	m.set_shader_parameter("last", last.get_texture())
	m.set_shader_parameter("twin", second)
	m.set_shader_parameter("shift", at)
	m.set_shader_parameter("share", maxf(0.1, 1.0 / (_count + 1)))
	m.set_shader_parameter("seed", float(_count % 64))
	_sums[_turn].render_target_update_mode = SubViewport.UPDATE_ONCE
	_count += 1
	_show()


func is_fast() -> bool:
	return _fast.render_target_update_mode == SubViewport.UPDATE_ALWAYS


func use_fast(on: bool) -> void:
	_fast.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
	_twin.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_show()


func _process(dt: float) -> void:
	_hold = 0.12 if moving else maxf(0.0, _hold - dt)
	var fast := is_fast()
	if not fast:
		_ms = lerpf(_ms, dt * 1000.0, 0.1)
		_slow = _ms > 1050.0 / Settings.v.goal   # a fast computer keeps the full picture
	if (_hold > 0.0 and _slow) != fast:
		use_fast(not fast)
	_follow_rate(dt)
	_gather()


## Called by the camera after it moved.
func follow() -> void:
	for c: Camera3D in [_cam, _twin_cam, _fast_cam]:
		c.global_transform = source.global_transform
		if c.fov != source.fov or c.near != source.near or c.far != source.far:
			c.set_perspective(source.fov, source.near, source.far)
