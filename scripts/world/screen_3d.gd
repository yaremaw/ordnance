class_name Screen3D
extends CanvasLayer
## Draws the 3D world of a camera into a texture of its own and shows it behind the interface.
## That way the world can have fewer pixels than the window while the interface stays sharp, and the edge
## smoothing costs one pass. (The engine's own 3D scaling takes 25 ms a frame on Intel graphics.)

const FAST := 0.7   ## share of the usual width and height

var source: Camera3D
## While the view turns or is dragged: fewer pixels on a slow graphics chip. Nobody sees detail in a moving picture, everybody sees it jerk.
var moving := false
var _vp := SubViewport.new()
var _cam := Camera3D.new()
var _fast := SubViewport.new()   ## a second, smaller picture: resizing one takes far too long
var _fast_cam := Camera3D.new()
var _hold := 0.0
var _slow := false
var _ms := 16.0
var _rect := TextureRect.new()


func _init(camera: Camera3D) -> void:
	source = camera
	layer = -1


func _ready() -> void:
	for pair: Array in [[_vp, _cam], [_fast, _fast_cam]]:
		var v: SubViewport = pair[0]
		v.audio_listener_enable_3d = false
		v.gui_disable_input = true
		v.world_3d = source.get_world_3d()
		add_child(v)
		v.add_child(pair[1])
		pair[1].make_current()
	_fast.msaa_3d = Viewport.MSAA_DISABLED
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.texture = _vp.get_texture()
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_rect.material = ShaderMaterial.new()
	_rect.material.shader = load("res://shaders/screen.gdshader")
	add_child(_rect)
	get_tree().root.size_changed.connect(_resize)
	Settings.changed.connect(_resize)
	get_tree().root.disable_3d = true
	_resize()
	use_fast(false)


func _exit_tree() -> void:
	get_tree().root.disable_3d = false


func _resize() -> void:
	var aa: int = Settings.v.antialiasing
	_vp.size = Vector2i(Vector2(get_tree().root.size) * Settings.RESOLUTIONS[Settings.v.resolution]).max(Vector2i(64, 64))
	_vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][aa]
	_vp.mesh_lod_threshold = [4.0, 2.5, 1.0][Settings.v.quality]
	_fast.size = Vector2i(Vector2(_vp.size) * FAST).max(Vector2i(64, 64))
	_fast.mesh_lod_threshold = maxf(2.5, _vp.mesh_lod_threshold)
	_rect.material.set_shader_parameter("smooth_edges", aa > 0)
	_rect.material.set_shader_parameter("sharpen", 0.05 if Settings.v.resolution == 3 else 0.12)


func is_fast() -> bool:
	return _fast.render_target_update_mode == SubViewport.UPDATE_ALWAYS


func use_fast(on: bool) -> void:
	_fast.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
	_rect.texture = (_fast if on else _vp).get_texture()


func _process(dt: float) -> void:
	_hold = 0.12 if moving else maxf(0.0, _hold - dt)
	var fast := is_fast()
	if not fast:
		_ms = lerpf(_ms, dt * 1000.0, 0.1)
		_slow = _ms > 24.0   # a fast computer keeps the full picture
	if (_hold > 0.0 and _slow) != fast:
		use_fast(not fast)


## Called by the camera after it moved.
func follow() -> void:
	for c: Camera3D in [_cam, _fast_cam]:
		c.global_transform = source.global_transform
		c.fov = source.fov
		c.near = source.near
		c.far = source.far
