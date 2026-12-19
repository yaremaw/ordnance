class_name AssemblyView
extends RefCounted
## The line in an assembly hall: shows every car of Building.line at its station with the parts it has got so far.
## Parts never appear in the open. They come out of closed stores on carriages or out of cells on a table, and cranes
## set them down. One step of the line is b.progress from 0 to 1: the cars move on first, then the stations work.

const PRIMER := "#5c3a30"    ## red lead paint on unfinished vehicles
const MOVE := [0.1, 0.34]
const WHEELS := [0.38, 0.5, 0.56, 0.64]    ## a carriage comes, stands, goes back
const TRACKS := [0.68, 0.78, 0.84, 0.92]
const OUT := [0.04, 0.2]     ## engine and turret roll out of their cell
const CRANE := [0.4, 0.8]
const PAINT := 0.62

var b: Building
var cars := []               ## [{key, node, wheels, tracks, top, open, painted}], null where nothing stands
var _note: Dictionary
var _live: Node3D
var _slides := {}            ## side (+1 = +z) -> [part, its place at the vehicle]
var _hoists := {}
var _engine: Node3D
var _y := 0.0
var _z := 0.0


func _init(building: Building, note: Dictionary, model: Node3D, live: Node3D, hoists: Dictionary) -> void:
	b = building
	_note = note
	_live = live
	_hoists = hoists
	_y = float(note.p[1])
	_z = float(note.line)
	for s: Array in [["slide_l", 1.0], ["slide_r", -1.0]]:
		var n: Node3D = model.find_child(s[0])
		if n:
			_slides[s[1]] = [n, n.position]
	for i in count():
		cars.append(null)
	for e: String in ["engine", "turret"]:
		if note.has(e):
			var h: Hoist = hoists[note[e].hoist]
			h.rest = Vector3(note[e].to[0], 6.2, note[e].to[1])
			h.move(h.rest)


func count() -> int:
	return _note.at.size() - 1


## Place of station i, -1 is the welding cell.
func station(i: int) -> Vector3:
	return Vector3(_note.at[i + 1], _y, _z)


func _make(key: String) -> Dictionary:
	var n := Models.make(Defs.model_of(key) + "_drive", PRIMER)
	n.rotation.y = -PI / 2
	var c := {"key": key, "node": n, "wheels": [], "tracks": [], "top": [], "open": null, "painted": false}
	for x: Node3D in n.find_children("*", "MeshInstance3D", true, false):
		var id := String(x.name)
		x.set_meta("at", x.position)
		if id.begins_with("wheel") or id.begins_with("cog"):
			c.wheels.append(x)
			(x as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif id.begins_with("track"):
			c.tracks.append(x)
		elif id.begins_with("turret"):
			c.top.push_front(x)
		elif id.begins_with("barrel"):
			c.top.append(x)
	if _note.has("engine") and not c.top.is_empty():   # the hole in the deck until the turret is on
		var o := Models.make("hull_open")
		o.position = Vector3(c.top[0].position.x, c.top[0].position.y, c.top[0].position.z)
		n.add_child(o)
		c.open = o
	_live.add_child(n)
	return c


func _match() -> void:
	var n := count()
	var want := []
	for i in n:
		want.append(b.line[i] if i < b.line.size() else "")
	var have := cars.map(func(c: Variant) -> String: return c.key if c else "")
	if want == have:
		return
	if have[-1] == "" and want.slice(1) == have.slice(0, n - 1):   # the line has moved on
		cars.pop_back()
		cars.push_front(null)
		have.pop_back()
		have.push_front("")
	for i in n:
		if want[i] != have[i]:
			if cars[i]:
				cars[i].node.queue_free()
			cars[i] = _make(want[i]) if want[i] != "" else null


static func _ride(p: float, t: Array) -> float:
	return smoothstep(t[0], t[1], p) - smoothstep(t[2], t[3], p)


## p: how far the step has come, 1 while the line stands.
func update(p: float) -> void:
	_match()
	var first: Variant = cars[0]
	var roll := smoothstep(MOVE[0], MOVE[1], p)
	for i in cars.size():
		if cars[i]:
			cars[i].node.position = station(i - 1).lerp(station(i), roll)
	# wheels and tracks
	var back: float = _note.slide
	var come := _ride(p, WHEELS) if first else 0.0
	if first and not first.tracks.is_empty():
		come += _ride(p, TRACKS)
	for s: float in _slides:
		var n: Node3D = _slides[s][0]
		n.position = _slides[s][1] + Vector3(0, 0, s * back * (1.0 - come))
	for i in cars.size():
		if cars[i] == null:
			continue
		for l: Array in [[cars[i].wheels, WHEELS], [cars[i].tracks, TRACKS]]:
			var off: float = back * (1.0 - smoothstep(l[1][0], l[1][1], p)) if i == 0 else 0.0
			for x: Node3D in l[0]:
				x.visible = i > 0 or p > l[1][0] - 0.02
				x.position = x.get_meta("at") + Vector3(-off if String(x.name).contains("_l") else off, 0, 0)
	if _note.has("engine"):
		_fit_engine(p)
	_fit_turret(p)
	var last: Variant = cars[-1]
	if last and not last.painted and p > PAINT:
		last.painted = true
		Models.repaint(last.node, Defs.paint_of(last.key))


func _q(p: float) -> float:
	return (p - CRANE[0]) / (CRANE[1] - CRANE[0])


func _from_cell(e: Dictionary, p: float) -> Vector3:
	return Vector3(e.from[0], e.y, e.from[1]).lerp(Vector3(e.to[0], e.y, e.to[1]), smoothstep(OUT[0], OUT[1], p))


func _fit_engine(p: float) -> void:
	var e: Dictionary = _note.engine
	var c: Variant = cars[int(e.st) - 1]
	if _engine == null:
		_engine = Models.make("item_engine")
		_live.add_child(_engine)
	var h: Hoist = _hoists[e.hoist]
	if c == null:
		_engine.visible = false
		h.move(h.hook.lerp(h.rest, 0.05))
		return
	var a := _from_cell(e, p)
	var ring: Vector3 = c.open.position if c.open else Vector3(0, 1.5, 0)
	var to: Vector3 = c.node.position + Vector3(0, 0.35, 0) + ring.rotated(Vector3.UP, -PI / 2) * Vector3(1, 0, 1)
	var q := _q(p)
	_engine.position = h.carry(a, to, 1.1, q, 4.2)
	_engine.visible = p > OUT[0] - 0.02 and q < 1.0


func _fit_turret(p: float) -> void:
	var e: Dictionary = _note.turret
	var at := int(e.st) - 1
	var h: Hoist = _hoists[e.hoist]
	for i in cars.size():
		var c: Variant = cars[i]
		if c == null:
			if i == at:
				h.move(h.hook.lerp(h.rest, 0.05))
			continue
		var on := i > at
		var off := Vector3.ZERO
		if i == at and not c.top.is_empty():
			var foot: Vector3 = c.top[0].get_meta("at")
			var to: Vector3 = c.node.position + foot.rotated(Vector3.UP, -PI / 2)
			var q := _q(p)
			var now := h.carry(_from_cell(e, p), to, 1.0, q, to.y + 2.6)
			off = (now - to).rotated(Vector3.UP, PI / 2)
			on = q >= 1.0
		for x: Node3D in c.top:
			x.visible = i > at or (i == at and p > OUT[0] - 0.02)
			x.position = x.get_meta("at") + (off if i == at else Vector3.ZERO)
		if c.open:
			c.open.visible = not on
