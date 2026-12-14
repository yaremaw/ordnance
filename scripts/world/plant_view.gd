class_name PlantView
extends Node3D
## Opens a hall and shows the work inside: goods on the lines, cranes, robots, presses, welders and workers.
## Where everything stands comes from assets/halls.json, written together with the models.

const CUT := 1.35          ## height of the walls that stay when the roof is off
## What travels on the roller lines inside the halls: goods in, goods out, where they change, scale. "" = product of the recipe.
const FLOW := {
	"machine_shop": ["item_steel", "item_parts", 0.42, 0.85], "small_arms": ["item_parts", "item_rifle", 0.5, 0.72],
	"chem_plant": ["item_chemicals", "item_explosives", 0.5, 0.9], "munitions": ["item_explosives", "", 0.45, 0.8],
	"foundry": ["item_mould", "item_castings", 0.55, 1.15], "engine_works": ["item_castings", "item_engine", 0.4, 1.25],
}
const PRIMER := "#5c3a30"  ## red lead paint on unfinished vehicles
const HIDDEN := Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3(0, -50, 0))

static var _halls := {}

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
var _stations := []
var _cars := []            ## vehicles on the assembly line
var _car_key := ""
var _people: MultiMesh
var _ready_live := false


static func halls() -> Dictionary:
	if _halls.is_empty():
		_halls = JSON.parse_string(FileAccess.get_file_as_string("res://assets/halls.json"))
	return _halls


func setup(building: Building, model: Node3D) -> void:
	b = building
	_model = model
	model.add_child(self)
	add_child(_live)
	_shell = model.find_child("shell")
	_inside = model.find_child("inside")
	has_shell = _shell != null
	var moving := func(n: String) -> bool: return n.begins_with("crane") or n.begins_with("arm_") or n.begins_with("ram_") or n.begins_with("spin_")
	if has_shell:
		_shadow = [Models.simple_shadow(model, b.def_id, func(n: String) -> bool: return n != "inside" and not moving.call(n)),
			Models.simple_shadow(model, b.def_id + "+", func(n: String) -> bool: return n != "shell" and not moving.call(n))]
	else:
		Models.simple_shadow(model, b.def_id, func(n: String) -> bool: return not moving.call(n))
	for n: Node3D in model.find_children("crane*", "MeshInstance3D"):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for e: Dictionary in halls().get(b.def_id, []):
		var p := Vector3(e.p[0], e.p[1], e.p[2])
		match e.k:
			"crane":
				var n: Node3D = model.find_child(e.part)
				_cranes.append({"n": n, "x": n.position.x, "run": e.run, "to": n.position.x, "v": 0.0, "wait": randf() * 4.0})
			"arm":
				var n: Node3D = model.find_child(e.part)
				_arms.append({"n": n, "to": 0.0, "hold": 0.0, "base": float(e.a), "tip": Vector3(0, float(e.tip[1]) - 0.6, -float(e.tip[2])).rotated(Vector3.UP, e.a)})
			"line":
				_lines.append({"p": p, "dir": Vector3.RIGHT.rotated(Vector3.UP, e.a), "a": float(e.a), "l": float(e.l), "phase": 0.0, "mm": []})
			"work":
				_spots.append({"p": p, "a": float(e.a), "t": randf() * 9.0})
			"walk":
				_walks.append({"a": p, "b": Vector3(e.to[0], p.y, e.to[1]), "s": randf() * 30.0})
			"spark":
				if e.c != "cool":
					_sparks.append({"p": p, "c": e.c})
			"melt":
				_sparks.append({"p": p, "c": "melt"})
			"station":
				_stations.append(p)
	_stations.sort_custom(func(u: Vector3, v: Vector3) -> bool: return u.x < v.x)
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
		_inside.visible = open > 0.01
		_shadow[0].visible = open < 0.5
		_shadow[1].visible = open >= 0.5
		for c: Dictionary in _cranes:
			c.n.visible = open > 0.01 or not _is_indoor(c.n)
		for l: Array in [_arms, _rams]:
			for a: Dictionary in l:
				a.n.visible = open > 0.01
		for n: Node3D in _spins:
			n.visible = open > 0.01
	_live.visible = open > 0.4 or not has_shell


func _is_indoor(n: Node3D) -> bool:
	return n.name != "crane"


## k: game time of this frame. near: is the camera close enough for small movements.
func update(dt: float, k: float, near: bool) -> void:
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
	for i in _lines.size():
		_move_line(_lines[i], k * rate, i)
	_move_people(k)
	_weld(k, busy)
	if not _stations.is_empty():
		_assembly(k)
	if b.def_id == "truck_depot":
		_park()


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


func _move_line(l: Dictionary, k: float, index: int) -> void:
	var f: Array = FLOW.get(b.def_id, [])
	if f.is_empty():
		return
	var out: String = f[1] if f[1] != "" else "item_" + (b.recipe if b.recipe != "" else "ammo")
	const GAP := 2.3
	var n := int(l.l / GAP)
	if l.mm.is_empty() or l.out != out:
		for m: Node in l.mm:
			m.queue_free()
		l.out = out
		l.mm = []
		var xfs := []
		for i in n:
			xfs.append(HIDDEN)
		for id: String in [f[0], out]:
			l.mm.append(Models.multi(id, xfs, _live, false))
		l.phase = index * 0.4
	l.phase += k * 0.45
	# the line moves one place, stops for the work, and moves on
	var u: float = floorf(l.phase) + smoothstep(0.0, 0.5, fposmod(l.phase, 1.0))
	var size: float = f[3]
	for i in n:
		var x := fposmod(i * GAP + u * GAP, n * GAP) + 0.4
		var fade := smoothstep(0.0, 0.6, x) * (1.0 - smoothstep(l.l - 0.9, l.l - 0.1, x))
		var first: bool = x / l.l < f[2]
		var xf := Transform3D(Basis(Vector3.UP, l.a).scaled(Vector3.ONE * maxf(0.001, fade * size)), l.p + l.dir * x)
		l.mm[0].multimesh.set_instance_transform(i, xf if first else HIDDEN)
		l.mm[1].multimesh.set_instance_transform(i, HIDDEN if first else xf)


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


## Trucks that wait for a load stand on the marked places.
func _park() -> void:
	while _cars.size() < b.trucks.size():
		var n := Models.make("truck")
		n.position = Vector3(-4.8 + _cars.size() * 3.6, 0.15, 10.0)
		n.rotation.y = PI + randf_range(-0.03, 0.03)
		_live.add_child(n)
		_cars.append(n)
	for i in _cars.size():
		_cars[i].visible = i < b.trucks.size() and b.trucks[i].state == "idle"


# ======================================================== vehicle assembly ==
## Every station adds something: hull, wheels and tracks, turret and gun, paint. One job moves the line by one station.
func _assembly(k: float) -> void:
	var run := b.recipe != "" and (b.working or b.progress > 0.0)
	var key := b.product_key() if run else ""
	if key != _car_key:
		_car_key = key
		for c: Node3D in _cars:
			c.queue_free()
		_cars.clear()
		if run:
			for i in _stations.size() + 1:
				var done := i >= _stations.size() - 1
				var n := Models.make(b.recipe + "_drive", b.spec if done else PRIMER)
				n.rotation.y = -PI / 2
				n.set_meta("painted", done)
				for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
					if String(mi.name).begins_with("wheel") or String(mi.name).begins_with("cog"):
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_live.add_child(n)
				_cars.append(n)
	if not run:
		return
	var p := b.progress
	var roll := smoothstep(0.0, 0.14, p)
	var last := _stations.size() - 1
	for i in _cars.size():
		var n: Node3D = _cars[i]
		var to: Vector3 = _stations[i] if i <= last else _stations[last] + Vector3(17, 0, 0)
		var from: Vector3 = _stations[i - 1] if i > 0 else _stations[0]
		n.position = from.lerp(to, roll)
		if i == 0:  # the crane sets down a new hull
			n.position.y += 5.0 * (1.0 - smoothstep(0.0, 0.16, p))
			n.visible = p > 0.005
		elif i > last:
			n.visible = p < 0.14
		var paint_at := i == last and p < 0.5
		if n.get_meta("painted") == paint_at and i == last:
			n.set_meta("painted", not paint_at)
			Models.repaint(n, PRIMER if paint_at else b.spec)
		for c: Node3D in n.get_children():
			var id := String(c.name)
			if id.begins_with("wheel") or id.begins_with("cog"):
				c.visible = i > 1 or (i == 1 and p > 0.3)
			elif id.begins_with("track"):
				c.visible = i > 1 or (i == 1 and p > 0.7)
			elif id.begins_with("turret") or id.begins_with("barrel"):
				if not c.has_meta("y"):
					c.set_meta("y", c.position.y)
				c.visible = i >= last or (i == last - 1 and p > 0.2)
				c.position.y = float(c.get_meta("y")) + (4.0 * (1.0 - smoothstep(0.2, 0.62, p)) if i == last - 1 else 0.0)
