extends Node
## Small sound player. One-shots come from a pool; loops follow the ambience volume.

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _loops := {}
var _last := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 18:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for n: String in ["ambient", "factory"]:
		_add_loop(n, "ambience")


func _add_loop(n: String, group: String) -> void:
	var s: AudioStreamWAV = load("res://assets/audio/%s.wav" % n).duplicate()
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = -60
	add_child(p)
	p.play()
	_loops[n] = {"player": p, "level": 0.0, "group": group, "pitch": 1.0}


func play(id: String, volume := 1.0, pitch_spread := 0.05) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last.get(id, -999)) < 45:
		return
	_last[id] = now
	if not _streams.has(id):
		_streams[id] = load("res://assets/audio/%s.wav" % id)
	var g: float = volume * Settings.v.master * Settings.v.effects
	if g < 0.005:
		return
	for p in _pool:
		if not p.playing:
			p.stream = _streams[id]
			p.volume_db = linear_to_db(g)
			p.pitch_scale = randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
			p.play()
			return


func loop_level(id: String, level: float) -> void:
	_loops[id].level = level


## Loops that belong to a machine, such as an engine: level and pitch follow it.
func machine(id: String, level: float, pitch := 1.0) -> void:
	if not _loops.has(id):
		if level <= 0.0:
			return
		_add_loop(id, "effects")
	_loops[id].level = level
	_loops[id].pitch = pitch


func _process(dt: float) -> void:
	for l: Dictionary in _loops.values():
		var g: float = maxf(0.0005, l.level * Settings.v.master * Settings.v[l.group])
		l.player.volume_db = lerpf(l.player.volume_db, linear_to_db(g), minf(1.0, dt * (3.0 if l.group == "ambience" else 14.0)))
		l.player.pitch_scale = lerpf(l.player.pitch_scale, l.pitch, minf(1.0, dt * 12.0))
		l.player.stream_paused = l.level <= 0.0 and l.player.volume_db < -55.0
