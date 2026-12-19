class_name PlantView
extends Node3D
## Opens a hall and shows the work inside: goods on the lines, cranes, robots, presses, welders and workers.
## Where everything stands comes from assets/halls.json, written together with the models.

const CUT := 1.35          ## height of the walls that stay when the roof is off
const HIDDEN := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, -50, 0))


var b: Building
var open := 0.0            ## 0 roof on, 1 roof off
var want := false
var has_shell := false
var clock := 0.0
var _model: Node3D
var _shell: Node3D
var _inside: Node3D
var _live := Node3D.new()  ## everything added here, only there while the hall is open
var _shadow := []          ## [closed, open]
var _cranes := []
var _arms := []
var _rams := []
var _spins := []
var _lines := []
var _sparks := []
var _spots := []
var _walks := []
var _line: AssemblyView    ## vehicles or guns that are being built
var hoists := {}           ## name -> Hoist
var _gate := {}            ## door for finished vehicles
var _indoor := []          ## moving parts that are only there when the hall is open
var _people: MultiMesh
var _ready_live := false
var _roof := []            ## ventilators of a higher level that stand on the roof


func setup(building: Building, model: Node3D) -> void:
	b = building
	_model = model
	model.add_child(self)
	add_child(_live)
	_shell = model.find_child("shell")
	_inside = model.find_child("inside")
	has_shell = _shell != null
	var moving := func(n: String) -> bool: return n.begins_with("crane") or n.begins_with("arm_") or n.begins_with("ram_") or n.begins_with("spin_") \
		or n.begins_with("trolley_") or n.begins_with("rope_") or n.begins_with("hook_") or n.begins_with("gate_") or n.begins_with("slide_") or n.begins_with("dock") \
		or n.begins_with("refit_") or n.begins_with("lv")
	if has_shell:
		_shadow = [Models.simple_shadow(model, b.def_id, func(n: String) -> bool: return n != "inside" and not moving.call(n)),
			Models.simple_shadow(model, b.def_id + "+", func(n: String) -> bool: return n != "shell" and not moving.call(n))]
	else:
		Models.simple_shadow(model, b.def_id, func(n: String) -> bool: return not moving.call(n))
	for n: Node3D in model.find_children("crane*", "MeshInstance3D"):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for n: Node3D in model.find_children("refit_*", "MeshInstance3D") + model.find_children("lv*", "MeshInstance3D"):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if has_shell and String(n.name).begins_with("lv") and (n as MeshInstance3D).get_aabb().position.y + n.position.y > 4.0:
			_roof.append(n)
	var assembly := {}
	for e: Dictionary in HallFloor.halls().get(b.def_id, []):
		var p := Vector3(e.p[0], e.p[1], e.p[2])
		match e.k:
			"crane":
				var n: Node3D = model.find_child(e.part)
				if e.run[0] < e.run[1]:
					_cranes.append({"n": n, "x": n.position.x, "run": e.run, "to": n.position.x, "v": 0.0, "wait": randf() * 4.0})
				if has_shell:
					_indoor.append(n)
			"hoist":
				hoists[e.part] = Hoist.new(model, e)
			"arm":
				var n: Node3D = model.find_child(e.part)
				_arms.append({"n": n, "to": 0.0, "hold": 0.0, "base": float(e.a), "tip": Vector3(0, float(e.tip[1]) - 0.6, -float(e.tip[2])).rotated(Vector3.UP, e.a)})
			"flow":
				_lines.append(_flow(e))
			"assembly":
				assembly = e
			"gate":
				if e.part != "":
					_gate = {"n": model.find_child(e.part), "x": p.x, "open": 0.0}
			"work":
				_spots.append({"p": p, "a": float(e.a), "t": randf() * 9.0})
			"walk":
				_walks.append({"a": p, "b": Vector3(e.to[0], p.y, e.to[1]), "s": randf() * 30.0})
			"spark":
				if e.c != "cool":
					_sparks.append({"p": p, "c": e.c})
			"melt":
				_sparks.append({"p": p, "c": "melt"})
	if not assembly.is_empty():
		_line = AssemblyView.new(b, assembly, model, _live, hoists)
	for n: Node3D in model.find_children("slide_*", "MeshInstance3D"):
		_indoor.append(n)
	_spots.shuffle()
	for n: Node3D in model.find_children("ram_*", "MeshInstance3D"):
		_rams.append({"n": n, "y": n.position.y, "o": randf()})
	for n: Node3D in model.find_children("spin_*", "MeshInstance3D"):
		_spins.append(n)
	_apply()


## Particles, people and goods are created when the player first looks inside.
func _make_live() -> void:
	_ready_live = true
	var xfs := []
	for i in _spots.size() + _walks.size() * 2:
		xfs.append(HIDDEN)
	if not xfs.is_empty():
		_people = Models.crowd(xfs, _live)
	if _sparks.is_empty() and _arms.is_empty():
		return
	for i in mini(4, _sparks.size() + _arms.size()):
		_emit.append({"n": Fx.sparks(_live), "glow": Fx.glow(_live), "t": randf() * 2.0, "on": false, "kind": ""})


var _emit := []


func _apply() -> void:
	if has_shell:
		var s := maxf(0.001, 1.0 - open)
		_shell.scale.y = s
		_shell.position.y = CUT * (1.0 - s)
		_shell.visible = open < 0.985
		if _inside:   # a house may have no inside part, e.g. a log house shown closed
			_inside.visible = open > 0.01
		_shadow[0].visible = open < 0.5
		_shadow[1].visible = open >= 0.5
		for n: Node3D in _indoor:
			n.visible = open > 0.01
		for h: Hoist in hoists.values():
			h.show(open > 0.01)
		for l: Array in [_arms, _rams]:
			for a: Dictionary in l:
				a.n.visible = open > 0.01
		for n: Node3D in _spins:
			n.visible = open > 0.01
		for n: Node3D in _roof:
			n.set_meta("lifted", open > 0.01)
		World.dress(_model, b)
	_live.visible = open > 0.4 or not has_shell


func is_lit() -> bool:
	return open > 0.4 or not has_shell


## k: game time of this frame. near: is the camera close enough for small movements.
func update(dt: float, k: float, near: bool) -> void:
	if not _gate.is_empty() and near:
		var need := b.rollout.any(func(c: Dictionary) -> bool: return float(c.s) > 4.5 and float(c.s) < _gate.x - Assembly.BOOTH.x + 6.0)
		_gate.open = move_toward(_gate.open, 1.0 if need else 0.0, k * 0.45)
		_gate.n.scale.y = maxf(0.06, 1.0 - _gate.open)
	var to := 1.0 if want else 0.0
	if has_shell and open != to:
		open = move_toward(open, to, dt * 2.6)
		_apply()
	var lit := open > 0.4 or not has_shell
	if not lit:
		return
	if not near:
		_live.visible = false
		return
	_live.visible = true
	if not _ready_live:
		_make_live()
	var busy: bool = b.status in ["ok", "low_power"] and (b.speed > 0.0 or b.def.cat != "production")
	var rate := clampf(b.speed if b.def.cat == "production" else 0.8, 0.35, 1.6) if busy else 0.0
	clock += k * rate
	_move_cranes(k * rate)
	_move_arms(k * rate)
	for r: Dictionary in _rams:
		var u: float = fposmod(clock * 0.42 + r.o, 1.0)
		r.n.position.y = r.y - 0.62 * (smoothstep(0.0, 0.28, u) - smoothstep(0.42, 0.8, u))
	for n: Node3D in _spins:
		n.rotation.x += k * rate * 9.0
	for l: Dictionary in _lines:
		_move_line(l, k * rate)
	for h: Hoist in hoists.values():
		h.wander(k * rate)
	_move_people(k)
	_weld(k, busy)
	if _line:
		var step := b.progress
		if busy:
			step += Game.sim.frac * b.speed / Assembly.cycle(b)
		_line.update(clampf(step, 0.0, 1.0) if b.working else 1.0)


func _move_cranes(k: float) -> void:
	for c: Dictionary in _cranes:
		var x: float = c.n.position.x
		if c.wait > 0.0:
			c.wait -= k
			if c.wait <= 0.0:
				c.to = c.x + randf_range(c.run[0], c.run[1])
		var d: float = c.to - x
		var top := 2.4
		var want_v := signf(d) * minf(top, sqrt(absf(d) * 0.9)) if c.wait <= 0.0 else 0.0
		c.v = move_toward(c.v, want_v, k * 0.9)
		c.n.position.x += c.v * k
		if c.wait <= 0.0 and absf(d) < 0.08 and absf(c.v) < 0.35:
			c.wait = randf_range(3.0, 9.0)


func _move_arms(k: float) -> void:
	for a: Dictionary in _arms:
		a.hold -= k
		var d := angle_difference(a.n.rotation.y, a.to)
		a.n.rotation.y += clampf(d, -k * 1.5, k * 1.5)
		if absf(d) < 0.01 and a.hold < -2.4:
			a.to = randf_range(-0.75, 0.75)
			a.hold = 0.0
		a.still = absf(d) < 0.01 and a.hold < -0.2


## A line from the notes of a model. Goods come out of a closed cell, change only inside closed machines and end in a cell.
func _flow(e: Dictionary) -> Dictionary:
	var pts := PackedVector3Array()
	for p: Array in e.pts:
		pts.append(Vector3(p[0], p[1], p[2]))
	var long := Geo.length3(pts)
	var n := ceili(long / float(e.gap)) + 1
	var l := {"pts": pts, "l": long, "gap": float(e.gap), "size": float(e.size), "steps": e.items, "n": n, "phase": randf(), "mm": {}, "kind": [], "lap": []}
	for i in n:
		l.kind.append("")
		l.lap.append(-1)
	return l


## Which model an item is at a place of the line. recipe: what it becomes.
static func token(steps: Array, at: float, recipe: String) -> String:
	for s: Array in steps:
		if at >= float(s[1]):
			continue
		var t: String = s[0]
		if t == "*":
			return "item_" + recipe
		if t.begins_with("@"):   # the one of these goods that the recipe needs
			for k: String in t.substr(1).split(" ", false):
				if Defs.RECIPES[recipe].in.has(k):
					return "item_" + k
			return "item_" + t.substr(1).get_slice(" ", 0)
		if t.contains(":"):
			for q: String in t.split(" ", false):
				if q.get_slice(":", 0) == recipe:
					return q.get_slice(":", 1)
			return t.get_slice(" ", 0).get_slice(":", 1)
		return t
	return ""


func _move_line(l: Dictionary, k: float) -> void:
	if b.recipe == "":
		return
	var was: float = l.get("u", -1.0)
	l.phase += k * 0.4
	# the line moves one place, stops for the work, and moves on
	var u: float = floorf(l.phase) + smoothstep(0.0, 0.5, fposmod(l.phase, 1.0))
	if u == was:
		return
	l.u = u
	var used := {}
	for i in l.n:
		var lap := floori((i + u) / l.n)
		var x: float = (i + u - lap * l.n) * l.gap
		if lap != l.lap[i]:   # begins again inside the first cell, with what the hall makes now
			l.kind[i] = b.recipe
			l.lap[i] = lap
		if x > l.l:
			continue
		var id := token(l.steps, x, l.kind[i])
		if not l.mm.has(id):
			var xfs := []
			for j in l.n:
				xfs.append(HIDDEN)
			l.mm[id] = Models.multi(id, xfs, _live, false)
		var r := RangeShow.along_path(l.pts, x / l.l)
		used[[id, i]] = true
		var at := Transform3D(Basis(Vector3.UP, atan2(-r[1].z, r[1].x)).scaled(Vector3.ONE * l.size), r[0])
		l.mm[id].multimesh.set_instance_transform(i, at)
		if Models.keep:
			l.mm[id].get_meta("xfs")[i] = at
	for key: Array in l.get("used", {}):
		if not used.has(key):
			l.mm[key[0]].multimesh.set_instance_transform(key[1], HIDDEN)
			if Models.keep:
				l.mm[key[0]].get_meta("xfs")[key[1]] = HIDDEN
	l.used = used


func _move_people(k: float) -> void:
	if _people == null:
		return
	var here := b.staffed if b.slots() > 0 else 0
	var carriers := mini(_walks.size() * 2, maxi(0, here - 3))
	var at_work := mini(_spots.size(), here - carriers)
	var working := 1.0 if b.status in ["ok", "low_power"] else 0.0
	for i in _spots.size():
		if i >= at_work:
			_people.set_instance_transform(i, HIDDEN)
			continue
		var s: Dictionary = _spots[i]
		_people.set_instance_transform(i, Transform3D(Basis(Vector3.UP, s.a + sin(clock * 0.4 + s.t) * 0.25 * working), s.p))
		_people.set_instance_custom_data(i, Color(s.t, 0.0, working, 1.0))
	for i in _walks.size() * 2:
		var j := _spots.size() + i
		if i >= carriers:
			_people.set_instance_transform(j, HIDDEN)
			continue
		var w: Dictionary = _walks[i / 2]
		var l: float = w.a.distance_to(w.b)
		w.s += k * 0.65
		var s := fposmod(w.s + i * l * 0.7, l * 2.0)
		var back := s > l
		var d: Vector3 = (w.b - w.a) / l * (-1.0 if back else 1.0)
		var p: Vector3 = w.a.lerp(w.b, (2.0 * l - s if back else s) / l) + Vector3(-d.z, 0, d.x) * 0.35
		_people.set_instance_transform(j, Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), p))
		_people.set_instance_custom_data(j, Color(i * 1.7, 1.0, 0.0, 1.0))


func _weld(k: float, busy: bool) -> void:
	for e: Dictionary in _emit:
		e.t -= k if busy else 0.0
		if not busy and e.on:
			e.on = false
			e.n.emitting = false
			e.glow.visible = false
		if e.t <= 0.0:
			e.on = not e.on and busy
			e.t = randf_range(1.2, 3.6) if e.on else randf_range(0.4, 2.2)
			if e.on:
				var still := _arms.filter(func(a: Dictionary) -> bool: return a.get("still", false))
				if not still.is_empty() and (randf() < 0.6 or _sparks.is_empty()):
					var a: Dictionary = still.pick_random()
					e.n.position = a.n.position + a.tip.rotated(Vector3.UP, a.n.rotation.y)
					e.kind = "weld"
				elif not _sparks.is_empty():
					var s: Dictionary = _sparks.pick_random()
					e.n.position = s.p
					e.kind = s.c
				else:
					e.on = false
				e.glow.position = e.n.position
			e.n.emitting = e.on
		e.glow.visible = e.on and e.kind != "chips"
		if e.on:
			e.glow.modulate = (Color(0.75, 0.88, 1.0) if e.kind == "weld" else Color(1.0, 0.62, 0.25)) * randf_range(0.45, 1.0)
			e.glow.scale = Vector3.ONE * randf_range(0.6, 1.1) * (2.4 if e.kind == "melt" else 1.0)
