class_name Tools
extends Node3D
## Mouse tools: select, place and turn buildings, connect buildings, set pylons, lay
## heating pipes, draw proving grounds, demolish. Roads have their own class, RoadTool. Nothing snaps to a grid.

signal tool_changed(mode: String)
signal hint(text: String, ok: bool)       ## small text at the cursor
signal picked(b: Building)                ## null when the player clicked empty land
signal zone_picked
signal link_picked(id: int)               ## the player clicked a loading bay

const HELP := {
	"build": "Click to place, anywhere on your land.  Near a road it lines up, Ctrl keeps it free.  Hold and drag or R to turn.  Shift places several.  It works once a road passes it.",
	"link": "Click the building that sends goods, then the one that receives them.  A vehicle and any missing road come with it.  Click a connected pair again for one more vehicle.",
	"cable": "Start at a powered building or a pylon. Click the ground to set pylons, then click a building to connect it.",
	"pipe": "Click the Boiler House, click the ground for every bend, then click the building to heat.  Right click takes a bend back.",
	"zone": "Click the corners one by one. Click the first corner again to close the area.",
	"demolish": "Click a building, loading bay, pylon, power line, heating pipe, road, track or train. Half the price comes back.",
	"rail": RailTool.HELP,
}
const OK_COL := Color(0.75, 0.86, 1.0, 0.42)
const BAD_COL := Color(0.9, 0.24, 0.16, 0.45)
const HELP_COL := Color(0.62, 0.86, 0.5)
const AMBER := Color(0.95, 0.65, 0.1, 0.3)

var world: World
var sim: Sim
var mode := ""
var def_id := ""
var yaw := 0.0
var mouse := Vector2.ZERO
var _from: Building
var _hover: Building
var _node := 0                       ## power line: where the next span starts
var _via := PackedVector2Array()     ## corners of a ground, bends of a pipe
var _want := {}                      ## building -> has a use for what the first one sends
var _rest := -1.0                    ## seconds until the connection is worked out
var road: RoadTool
var rail: RailTool
var _turned := false                 ## the player chose the facing
var _holding := false                ## left button is down while placing
var _hold_at := Vector2.ZERO         ## middle of the building while the button is held
var _grab := Vector2.ZERO            ## where the mouse took it
var _press_at := Vector2.ZERO
var _last := Vector2.INF
var _ghost: Node3D
var _ghost_mat: StandardMaterial3D
var _overlay: MeshInstance3D
var _plan := {}
var _room := 0.0                     ## radius around the pointer without trees, see _part_trees
var _room_at := Vector2.ZERO


func setup(w: World) -> void:
	world = w
	sim = w.sim
	road = RoadTool.new(self)
	rail = RailTool.new(self)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.roughness = 1.0
	_overlay = MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_overlay.material_override = m
	_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_overlay)
	sim.building_removed.connect(func(b: Building) -> void:
		if b == _from: _from = null
		if b == _hover: _hover = null
		if b.id == _node: _node = 0)


func set_mode(m: String, building := "") -> void:
	if m == "build" and building != def_id:
		_turned = false
	mode = m
	def_id = building if building != "" else def_id
	_hover = null
	_stop()
	road.forget()
	rail.forget()
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_overlay.mesh = null
	world.camera.left_pans = m == ""
	if m == "build":
		_ghost = Models.make(def_id)
		_ghost.scale = Vector3.ONE * World.scale_of(def_id)
		for mi: MeshInstance3D in _ghost.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = _ghost_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ghost.visible = false
		add_child(_ghost)
	if m != "":
		world.select(0)
	hint.emit("", true)
	tool_changed.emit(m)


## Forgets what was started, stays in the tool.
func _stop() -> void:
	_from = null
	_node = 0
	_via = PackedVector2Array()
	road.stop()
	rail.stop()
	_holding = false
	_plan = {}
	_rest = -1.0
	_last = Vector2.INF


func _busy() -> bool:
	return _from != null or _node != 0 or not _via.is_empty() or road.busy() or rail.busy() or _holding


func _unhandled_input(e: InputEvent) -> void:
	if sim == null or not world.camera.enabled:
		return
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_RIGHT:
				if not e.pressed and world.camera.dragged < 6.0:
					if MouseGrip.worn:   # was it a click, or does the button come back at once to turn the view?
						await get_tree().create_timer(MouseGrip.SLACK * 0.001 + 0.05).timeout
						if not is_inside_tree() or world.camera.has_pointer():
							return
					_back()
			MOUSE_BUTTON_LEFT:
				if e.pressed and e.alt_pressed:
					return   # turns the view
				if e.pressed:
					_press_at = e.position
					if mode != "":
						_refresh(true)
						_press()
				elif mode == "":
					if world.camera.dragged < 6.0:
						_pick()
				elif _holding:
					_place()
				elif mode == "road" and road.busy() and e.position.distance_to(_press_at) > 24.0:
					_refresh(true)   # drawn by dragging instead of by two clicks
					road.press()
					_refresh(true)
				elif mode == "rail" and rail.busy() and e.position.distance_to(_press_at) > 24.0:
					_refresh(true)
					rail.press()
					_refresh(true)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if e.pressed and e.ctrl_pressed and mode == "build":
					_turn(deg_to_rad(4.0) * (1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1))
	elif e is InputEventKey and mode == "road" and e.keycode == KEY_SHIFT:
		_refresh(true)
	elif e is InputEventKey and e.pressed:
		if mode == "road" and not e.echo and e.physical_keycode == KEY_C:
			road.set_shape((RoadTool.shape + 1) % 3 if RoadTool.shape != RoadTool.PAVE else 0)
		elif mode == "road" and e.physical_keycode == KEY_Z and e.ctrl_pressed:
			road.undo()
		elif mode == "rail" and e.physical_keycode == KEY_Z and e.ctrl_pressed:
			rail.undo()
		elif e.physical_keycode == KEY_R and mode == "build":
			_turn(deg_to_rad(15.0 if not e.echo else 5.0) * (-1.0 if e.shift_pressed else 1.0))
		elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and mode == "zone" and _via.size() > 2:
			_close_zone()


## Right click takes back one step, then leaves the tool.
func _back() -> void:
	if mode == "road" and road.busy():
		road.back()
	elif mode == "rail" and rail.busy():
		rail.back()
	elif mode in ["zone", "pipe"] and not _via.is_empty():
		_via.remove_at(_via.size() - 1)
	elif _busy():
		_stop()
	elif mode != "":
		set_mode("")
		return
	_refresh(true)


## Draws the preview again after a change that did not come from the mouse.
func redraw() -> void:
	if mode != "":
		_refresh(true)


func _turn(a: float) -> void:
	if not Defs.BUILDINGS[def_id].get("fixed", false):
		yaw = wrapf(yaw + a, -PI, PI)
		_turned = true
		_refresh(true)


## Trees stand in the way of what the player is doing: around the pointer they make room.
func _part_trees(dt: float) -> void:
	var want := 0.0
	if mode == "build" and _ghost and _ghost.visible:
		want = (Defs.BUILDINGS[def_id].size as Vector2).length() * 0.5 + 16.0
		_room_at = Geo.v2(_ghost.position)
	elif mode != "":
		want = 26.0
		_room_at = _last if _last.is_finite() else _ground()
	_room = move_toward(_room, want, dt * maxf(60.0, absf(want - _room) * 7.0))
	world.land.flora.open(_room_at, _room)


func _process(dt: float) -> void:
	if world:
		_part_trees(dt)
	if _rest > 0.0 and mode == "link" and _from and _hover:
		_rest -= dt
		if _rest <= 0.0:
			_look_for_way()
	if sim and mode != "" and not (get_viewport().gui_get_hovered_control() is Control) and not world.camera.is_dragging():
		_refresh(false)


func _input(e: InputEvent) -> void:
	if e is InputEventMouse and not world.camera.has_pointer():
		mouse = e.position


func _ground() -> Vector2:
	return Geo.v2(world.camera.ground_at(mouse))


func _refresh(force: bool) -> void:
	var p := _ground()
	var over := world.building_under(mouse) if mode in ["link", "cable", "pipe", "demolish"] else null
	if not force and over == _hover and p.distance_to(_last) < 0.12:
		return
	_last = p
	_hover = over
	var sk := Sketch.new()
	match mode:
		"build":
			_preview_build(sk, p)
		"link":
			_preview_link(sk, p)
		"cable":
			_preview_cable(sk, p)
		"road":
			road.preview(sk, p)
		"rail":
			rail.preview(sk, p)
		"pipe":
			_preview_pipe(sk, p)
		"zone":
			_preview_zone(sk, p)
		"demolish":
			_preview_demolish(sk, p)
	_overlay.mesh = sk.commit()


func _mark(sk: Sketch, b: Building, col: Color) -> void:
	sk.poly(b.poly(0.8), Color(col, col.a * 0.4))
	sk.line(b.poly(0.8), 0.4, Color(col, 0.85), 0.36, true)


# --------------------------------------------------------------- build ------
func _preview_build(sk: Sketch, p: Vector2) -> void:
	if _holding:
		var d := p - _hold_at
		if p.distance_to(_grab) > 3.0 and d.length() > 2.0 and not Defs.BUILDINGS[def_id].get("fixed", false):
			yaw = atan2(d.x, d.y)
			_turned = true
		p = _hold_at
	elif not _turned:
		var beside := sim.beside_road(def_id, p) if not Input.is_key_pressed(KEY_CTRL) else []
		if beside.is_empty():
			yaw = _facing(p)
		else:
			p = beside[0]
			yaw = beside[1]
	if Defs.BUILDINGS[def_id].get("rail_stop", false):   # with its back to the nearest track
		var st := sim.rail.place_stop(def_id, p)
		if not st.is_empty():
			p = st[0]
			yaw = st[1]
	var s := Sim.snap(def_id, p, yaw)
	_plan = {"pos": s[0], "yaw": s[1]}
	var err := sim.check_place(def_id, s[0], s[1])
	var b := Sim.probe(def_id, s[0], s[1])
	_ghost.visible = true
	_ghost.position = b.center()
	_ghost.rotation.y = s[1]
	_ghost_mat.albedo_color = Color(0.72, 0.8, 0.9, 0.62) if err == "" else Color(1.0, 0.4, 0.34, 0.6)
	_mark(sk, b, OK_COL if err == "" else BAD_COL)
	if b.def.cat != "range":  # arrow at the front, where the gates are
		var f := b.to_world(Vector2(0, b.half.y + 5.0))
		sk.line(PackedVector2Array([b.to_world(Vector2(-2.2, b.half.y + 2.4)), f, b.to_world(Vector2(2.2, b.half.y + 2.4))]), 0.5, Color(1, 1, 1, 0.7))
	if Defs.SERVICES.has(def_id):
		var n := _preview_service(sk, b)
		if err == "" and n != "":
			hint.emit("%s\n%s" % [Defs.money(Defs.BUILDINGS[def_id].cost), n], true)
			return
	if b.role == "chem_plant":
		var hazard: float = b.def.get("hazard", Defs.HAZARD)
		sk.line(b.poly(hazard), 0.5, Color(AMBER, 0.7), 0.3, true)
		if err == "":
			for o: Building in sim.buildings.values():
				if o.def.cat != "range" and Building.overlap(b.poly(hazard), o.poly()):
					hint.emit("Close to the %s. An accident would damage it" % o.def.name, false)
					return
	var note := ""
	if err == "" and not _reach_road(b):
		note = "\nNo road here yet, it will stand idle"
	hint.emit(err if err != "" else Defs.money(Defs.BUILDINGS[def_id].cost) + note, err == "")


## Would a building have a road here?
func _reach_road(b: Building) -> bool:
	if b.def.get("fixed", false) or b.def.cat == "range" or b.role in ["substation", "water_tower"]:
		return true
	if b.distance(Geo.closest_on_line(b.pos, RoadNet.highway())) < Defs.ROAD_REACH:
		return true
	return sim.roads.values().any(func(r: Dictionary) -> bool: return b.distance(Geo.closest_on_line(b.pos, r.pts)) < Defs.ROAD_REACH)


## What a service building would reach here, and who gets its help. Returns a line about it for the price tag.
func _preview_service(sk: Sketch, b: Building) -> String:
	var d: Dictionary = Defs.SERVICES[def_id]
	var r := float(d.get("reach", Defs.PIPE_MOST))
	var edge := ChainView.reach(b, r)
	sk.line(edge, 0.7, Color(OK_COL, 0.8), 0.36, true)
	if not _reach_road(b):
		return "No road here yet, it will stand idle"
	if not d.has("reach"):
		return "Its pipes may be %d m long" % roundi(r)
	sk.poly(edge, Color(OK_COL, 0.07), 0.28)
	var n := 0
	for o: Building in sim.helped_by(b):
		n += 1
		sk.poly(o.poly(0.8), Color(HELP_COL, 0.22))
		sk.line(o.poly(0.8), 0.5, Color(HELP_COL, 0.9), 0.36, true)
	return "Helps %d %s here" % [n, "building" if n == 1 else "buildings"] if n else "Nobody to help here"


## Until the player turns it, a building faces the nearest road.
func _facing(p: Vector2) -> float:
	var best := 45.0
	var out := yaw
	var lines := [RoadNet.highway()]
	for r: Dictionary in sim.roads.values():
		lines.append(r.pts)
	for l: PackedVector2Array in lines:
		var q := Geo.closest_on_line(p, l)
		if q.distance_to(p) < best and q.distance_to(p) > 1.0:
			best = q.distance_to(p)
			out = atan2(q.x - p.x, q.y - p.y)
	return out


func _place() -> void:
	_refresh(true)
	_holding = false
	if sim.build(def_id, _plan.pos, _plan.yaw):
		Sfx.play("place")
		if Input.is_key_pressed(KEY_SHIFT):
			_refresh(true)
		else:
			set_mode("")
	else:
		_fail()
		_refresh(true)


# ---------------------------------------------------------- connection ------
## Two clicks: who sends, who receives. The roads, bays and the first vehicle are worked out and shown before the
## second click. Over a pair that is connected already the click adds a vehicle.
func _preview_link(sk: Sketch, _p: Vector2) -> void:
	if _from:
		_mark(sk, _from, OK_COL)
	if _from == null:
		_plan = {}
		if _hover:
			var ok := sim.has_outputs(_hover)
			_mark(sk, _hover, OK_COL if ok else BAD_COL)
			hint.emit("Send from %s" % _hover.def.name if ok else "%s does not send anything" % _hover.def.name, ok)
		else:
			hint.emit("Click the building that sends goods", true)
		return
	for b: Building in sim.buildings.values():   # who has a use for the goods
		if b != _from and b != _hover and _takes(b):
			sk.line(b.poly(0.8), 0.35, Color(1, 1, 1, 0.55), 0.36, true)
	if _hover == null or _hover == _from:
		_plan = {}
		hint.emit("Now click the building that receives them" if not RailNet.is_stop(_from) else "Now click a building, or another stop for a train", true)
		return
	if RailNet.is_stop(_from) and RailNet.is_stop(_hover):   # a train between two stops
		var rp := sim.rail.plan_line(_from, _hover)
		var good: bool = rp.error == ""
		_mark(sk, _hover, OK_COL if good else BAD_COL)
		if rp.line.size() > 1:
			sk.line(Geo.resample(rp.line, 1.5), 1.1, Color(1, 1, 1, 0.75) if good else Color(BAD_COL, 0.8), 0.4)
		hint.emit("Train: an engine and %d wagons, %s\n%d m of track" % [RailNet.WAGONS, Defs.money(rp.cost), roundi(Geo.length(rp.line))] if good else rp.error, good)
		return
	var have := sim.transport.between(_from.id, _hover.id)
	if not have.is_empty():
		_plan = {"more": have.id}
		var err := sim.transport.check_buy(have.id)
		_mark(sk, _hover, OK_COL if err == "" else BAD_COL)
		var n := sim.transport.rigs_of(have.id).size()
		hint.emit("%s, %d on this way\nClick for one more, %s" % [Fleet.TYPES[have.type].name, n, Defs.money(Fleet.TYPES[have.type].cost)] if err == "" else err, err == "")
		return
	if _plan.get("to", 0) != _hover.id:   # takes a moment, so it waits until the mouse rests on the building
		_plan = {"to": _hover.id}
		_rest = 0.12
		_mark(sk, _hover, OK_COL)
		hint.emit("Looking for a way", true)
		return
	if not _plan.has("error"):
		_mark(sk, _hover, OK_COL)
		return
	var ok: bool = _plan.error == ""
	var col := OK_COL if ok else BAD_COL
	_mark(sk, _hover, col)
	var metres := 0.0
	for r: Dictionary in _plan.roads:
		sk.line(r.line, Geo.ROAD_W * 2.0, Color(col, 0.35), 0.3)
		metres += Geo.length(r.line)
	for q: PackedVector2Array in _plan.pads:
		sk.poly(q, Color(col, 0.5), 0.32)
	if _plan.line.size() > 1:
		sk.line(Geo.resample(_plan.line, 1.5), 0.7, Color(1, 1, 1, 0.75) if ok else Color(BAD_COL, 0.8), 0.4)
	if not ok:
		hint.emit(_plan.error if _plan.error != "Not enough money" else "Not enough money, it costs %s" % Defs.money(_plan.cost), false)
	else:
		hint.emit("%s, %s%s" % [Fleet.TYPES[_plan.type].name if Fleet.TYPES.has(_plan.type) else "They drive by themselves", Defs.money(_plan.cost),
			"\nwith %d m of new gravel road" % metres if metres > 0.0 else ""], true)
		if Fleet.TYPES.has(_plan.type):   # there was no room for the right one
			for k: String in sim.transport.cargo(_from, _hover):
				if not Fleet.can_carry(_plan.type, k):
					hint.emit("%s, %s\nIt cannot lift %s, and there is no room for a bigger one" % [Fleet.TYPES[_plan.type].name, Defs.money(_plan.cost), Defs.item_name(k).to_lower()], false)
					break


func _takes(b: Building) -> bool:
	if not _want.has(b.id):
		_want[b.id] = sim.has_inputs(b) and not sim.transport.cargo(_from, b).is_empty()
	return _want[b.id]


func start_link(b: Building) -> void:
	_from = b
	_want = {}
	_refresh(true)


func _press_link() -> void:
	if _from == null:
		if _hover and sim.has_outputs(_hover):
			_from = _hover
			_want = {}
			Sfx.play("click")
		elif _hover:
			_fail()
	elif _hover == _from:
		_stop()
	elif _hover:
		if RailNet.is_stop(_from) and RailNet.is_stop(_hover):
			if sim.rail.add_line(_from, _hover).is_empty():
				_fail()
			else:
				Sfx.play("connect")
				_stop()
			return
		if _plan.has("more"):
			if sim.transport.buy(_plan.more):
				Sfx.play("connect")
			else:
				_fail()
			return
		if not _plan.has("error"):
			_work_out()
		if _plan.error == "" and not sim.transport.join(_from, _hover, _plan.type if _plan.type != "armour" else "").is_empty():
			Sfx.play("connect")
			_stop()
		else:
			_fail()


func _work_out() -> void:
	_rest = -1.0
	var to := _hover.id
	_plan = sim.transport.plan(_from, _hover)
	_plan.to = to


## The same spread over a few pictures: one kind of vehicle in each.
func _look_for_way() -> void:
	if not _plan.has("left"):
		_plan.left = sim.transport.candidates(_from, _hover) if not sim.transport.cargo(_from, _hover).is_empty() else [""]
	var p := sim.transport.plan(_from, _hover, _plan.left[0])
	_plan.left = _plan.left.slice(1)
	if p.error in ["", "Not enough money"] or _plan.left.is_empty():
		var first: Dictionary = _plan.get("first", p) if p.error != "" and p.error != "Not enough money" else p
		first.to = _hover.id
		_plan = first
		_rest = -1.0
		_refresh(true)
	else:
		_plan.first = _plan.get("first", p)
		_rest = 0.001


# --------------------------------------------------------- power lines ------
## Building or pylon under the mouse, 0 = open ground.
func _power_node(p: Vector2) -> int:
	if _hover:
		return _hover.id
	var best := 0
	var bd := 12.0
	for q: Dictionary in sim.pylons.values():
		# the mast can be pointed at as well as its foot
		var foot := world.camera.unproject_position(Geo.v3(q.pos))
		var top := world.camera.unproject_position(Geo.v3(q.pos, World.PYLON_H))
		var d := Geometry2D.get_closest_point_to_segment(mouse, foot, top).distance_to(mouse)
		if q.pos.distance_to(p) < 3.0:
			d = 0.0
		if d < bd:
			bd = d
			best = q.id
	return best


func _preview_cable(sk: Sketch, p: Vector2) -> void:
	var over := _power_node(p)
	_plan = {"over": over, "ok": false}
	if _node and sim.pylons.has(_node):
		sk.ring(sim.pylons[_node].pos, 1.8, 0.5, Color(1, 1, 1, 0.8))
	elif _node and sim.buildings.has(_node):
		_mark(sk, sim.buildings[_node], OK_COL)
	var err := ""
	if over and sim.buildings.has(over) and not sim.takes_power(sim.buildings[over]):
		err = "%s needs no power" % sim.buildings[over].def.name
	elif _node == 0:
		if over == 0:
			err = sim.check_pylon(p)
	elif over == _node:
		hint.emit("", true)
		return
	elif over:
		err = sim.check_span(_node, sim.node_pos(over), over)
	else:
		err = sim.check_pylon(p)
		if err == "":
			err = sim.check_span(_node, p)
	var ok := err == ""
	var col := OK_COL if ok else BAD_COL
	if over and sim.buildings.has(over):
		_mark(sk, sim.buildings[over], col)
	else:
		sk.ring(sim.pylons[over].pos if over else p, 1.8, 0.5, Color(col, 0.9))
	var cost := 0.0
	if _node:
		var s := sim.span(_node, sim.node_pos(over) if over else p, over)
		sk.line(s, 0.35, Color(col, 0.9), 0.4)
		cost = sim.span_cost(_node, sim.node_pos(over) if over else p, over)
		if over == 0:
			sk.ring(s[0], Defs.SPAN, 0.3, Color(1, 1, 1, 0.22))
	elif over == 0:
		cost = Defs.PYLON_COST
	if ok and not sim.can_pay(cost):
		ok = false
		err = "Not enough money"
	_plan.ok = ok
	if _node == 0 and over:
		hint.emit("Start the line here" if ok else err, ok)
	else:
		hint.emit(("Pylon, %s" if over == 0 else "Connect, %s") % Defs.money(cost) if ok else err, ok)


func _press_cable() -> void:
	var over: int = _plan.over
	if not _plan.ok:
		if over != _node:
			_fail()
		return
	if _node == 0 and over:
		_node = over
		Sfx.play("click")
	elif over:
		if sim.build_cable(_node, over):
			Sfx.play("connect")
			_node = over if sim.pylons.has(over) else 0
	else:
		var id := sim.build_pylon(_last, _node)
		if id:
			_node = id
			Sfx.play("place", 0.6)


# ------------------------------------------------------- heating pipes ------
## From a boiler house over the clicked bends to a building. The rules and the price are in SimWorks.
func _preview_pipe(sk: Sketch, p: Vector2) -> void:
	_plan = {"ok": false}
	for q: Dictionary in sim.pipes.values():
		sk.line(q.pts, 0.5, Color(1, 1, 1, 0.5), 0.4)
	if _from == null:
		for b: Building in sim.buildings.values():
			if b.role == "boiler_house" and b != _hover:
				sk.line(b.poly(0.8), 0.4, Color(1, 1, 1, 0.7), 0.36, true)
		if _hover == null:
			hint.emit("Click a boiler house" if sim.first_role("boiler_house") else "Build a Boiler Hut first", sim.first_role("boiler_house") != null)
			return
		var err := ""
		if _hover.role != "boiler_house":
			err = "Heating pipes start at a Boiler House"
		elif sim.pipes_of(_hover.id).size() >= int(Defs.SERVICES[_hover.def_id].pipes) * _hover.level:
			err = "This Boiler House has no boiler left"
		_mark(sk, _hover, OK_COL if err == "" else BAD_COL)
		_plan.ok = err == ""
		hint.emit("Start the pipe here, %d of %d laid" % [sim.pipes_of(_hover.id).size(), int(Defs.SERVICES[_hover.def_id].pipes) * _hover.level] if err == "" else err, err == "")
		return
	_mark(sk, _from, OK_COL)
	if _hover == _from:
		hint.emit("", true)
		return
	for b: Building in sim.buildings.values():   # who is still cold
		if b != _from and b != _hover and b.def.cat in Defs.SERVICES.boiler_house.cats and sim.aid(b, "heat") <= 0.0 and b.distance(_from.pos) < Defs.PIPE_MOST:
			sk.line(b.poly(0.8), 0.35, Color(1, 1, 1, 0.55), 0.36, true)
	var pts: PackedVector2Array
	var err := ""
	if _hover:
		pts = sim.pipe_way(_from, _hover, _via)
		err = sim.check_pipe(_from, _hover, pts)
	else:
		pts = PackedVector2Array([_from.edge(_via[0] if _via.size() else p)])
		pts.append_array(_via)
		pts.append(p)
		err = _pipe_error(pts)
	var ok := err == ""
	var col := OK_COL if ok else BAD_COL
	if _hover:
		_mark(sk, _hover, col)
	sk.line(pts, 1.3, Color(col, 0.35), 0.36)
	sk.line(pts, 0.5, Color(col, 0.95), 0.42)
	for q in _via:
		sk.disc(q, 0.8, Color(1, 1, 1, 0.85), 0.44)
	if _hover == null:
		sk.ring(p, 1.2, 0.35, Color(col, 0.9))
	_plan.ok = ok
	var l := Geo.length(pts)
	hint.emit("%s%d m, %s" % ["Heat the %s\n" % _hover.def.name if _hover else "", roundi(l), Defs.money(sim.pipe_cost(pts))] if ok else err, ok)


## The same rules as at the end, for a pipe that has not arrived yet.
func _pipe_error(pts: PackedVector2Array) -> String:
	if Geo.length(pts) > Defs.PIPE_MOST:
		return "Too long, the heat is lost on the way"
	for i in pts.size() - 1:
		for x: Building in sim.buildings.values():
			if x != _from and x.crosses(pts[i], pts[i + 1], 1.0):
				return "The %s is in the way" % x.def.name
	for q in Geo.resample(pts, 4.0):
		if Geo.is_rough(q):
			return "Cannot be laid here"
		if Geo.rail_distance(q) < Geo.RAIL_W + 1.0:
			return "Too close to the railway"
		if sim.zone_at(q):
			return "Reserved for the proving ground"
	return "" if sim.can_pay(sim.pipe_cost(pts)) else "Not enough money"


func start_pipe(b: Building) -> void:
	_from = b
	_refresh(true)


func _press_pipe() -> void:
	if _hover != null and _hover == _from:
		_stop()
	elif not _plan.ok:
		_fail()
	elif _from == null:
		_from = _hover
		Sfx.play("click")
	elif _hover == null:
		_via.append(_last)
		Sfx.play("place", 0.6)
	elif sim.build_pipe(_from, _hover, _via):
		Sfx.play("connect")
		_via = PackedVector2Array()   # the next one starts at the same boiler house
		if sim.pipes_of(_from.id).size() >= int(Defs.SERVICES[_from.def_id].pipes) * _from.level:
			_stop()


# ----------------------------------------------------- proving grounds ------
func _preview_zone(sk: Sketch, p: Vector2) -> void:
	var closing := _via.size() > 2 and p.distance_to(_via[0]) < 5.0
	var pts := _via if closing else _via + PackedVector2Array([p])
	for v in _via:
		sk.disc(v, 1.0, Color(1, 1, 1, 0.75))
	if closing:
		sk.ring(_via[0], 2.4, 0.5, Color(1, 1, 1, 0.9))
	if pts.size() < 3:
		sk.disc(p, 1.0, OK_COL)
		if pts.size() == 2:
			sk.line(pts, 0.6, Color(OK_COL, 0.8))
		hint.emit("Up to %s m². Set the first corner" % Defs.commas(sim.permit_info().area) if _via.is_empty() else "Set the next corner", true)
		return
	var c := sim.check_zone(pts)
	var ok: bool = c.error == ""
	var small: bool = c.area < Defs.ZONE_MIN and not closing
	var col := OK_COL if ok or small else BAD_COL
	sk.poly(pts, Color(col, 0.22))
	sk.line(pts, 0.6, Color(col, 0.85), 0.36, true)
	var size_ := "%s of %s m²" % [Defs.commas(c.area), Defs.commas(sim.permit_info().area)]
	hint.emit("%s\n%s" % [size_, Defs.money(c.cost) if ok else c.error], ok or small)


func _close_zone() -> void:
	if sim.set_zone(_via):
		Sfx.play("place")
		set_mode("")
		zone_picked.emit()
	else:
		_fail()


# ------------------------------------------------------------- demolish ------
func _find_target(p: Vector2) -> Dictionary:
	if _hover:
		return {"kind": "building", "id": _hover.id} if _hover.role != "hq" else {"kind": "hq"}
	var n := _power_node(p)
	if n:
		return {"kind": "pylon", "id": n}
	var link := _link_at(p)
	if link:
		return {"kind": "link", "id": link}
	for q: Dictionary in sim.pipes.values():
		if Geo.distance_to_line(p, q.pts) < 1.8:
			return {"kind": "pipe", "id": q.id}
	for l: Dictionary in sim.rail.lines.values():
		if l.path.size() > 1 and Geo.distance_to_line(p, Way.cut(l.path, float(l.s) - RailNet.length_of(l), float(l.s))) < 2.2:
			return {"kind": "train", "id": l.id}
	var t := sim.rail.track_at(p, 2.2)
	if t:
		return {"kind": "track", "id": t}
	for r: Dictionary in sim.roads.values():
		if Geo.distance_to_line(p, r.pts) < Geo.ROAD_W:
			return {"kind": "road", "id": r.id}
	for c: Dictionary in sim.cables.values():
		var e := sim.cable_ends(c)
		if Geometry2D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p) < 2.0:
			return {"kind": "cable", "id": c.id}
	return {}


## The connection whose loading bay lies at a place, 0 = none.
func _link_at(p: Vector2) -> int:
	for r: Dictionary in sim.transport.routes.values():
		for y: Dictionary in r.bays[0] + r.bays[1]:
			if Geometry2D.is_point_in_polygon(p, sim.transport.pad(y)):
				return r.id
	return 0


func _preview_demolish(sk: Sketch, p: Vector2) -> void:
	_plan = _find_target(p)
	match _plan.get("kind", ""):
		"building":
			_mark(sk, _hover, BAD_COL)
			hint.emit("Demolish %s, %s back" % [_hover.def.name, Defs.money(sim.refund_of(_hover))], true)
		"hq":
			hint.emit("The headquarters stays", false)
		"link":
			var r: Dictionary = sim.transport.routes[_plan.id]
			for y: Dictionary in r.bays[0] + r.bays[1]:
				sk.poly(sim.transport.pad(y), BAD_COL, 0.32)
			var n := sim.transport.rigs_of(r.id).size()
			hint.emit("Remove the connection %s to %s\nand sell its vehicles, %s back" % [sim.buildings[r.a].def.name, sim.buildings[r.b].def.name,
				Defs.money(n * Fleet.TYPES[r.type].cost * Fleet.SELL)], true)
		"pipe":
			var q: Dictionary = sim.pipes[_plan.id]
			sk.line(q.pts, 1.4, Color(BAD_COL, 0.9), 0.4)
			hint.emit("Remove the heating pipe to the %s, %s back" % [sim.buildings[q.b].def.name, Defs.money(sim.pipe_cost(q.pts) * 0.5)], true)
		"pylon":
			sk.ring(sim.pylons[_plan.id].pos, 2.0, 0.6, Color(BAD_COL, 0.9))
			for c: Dictionary in sim.cables.values():
				if c.a == _plan.id or c.b == _plan.id:
					sk.line(sim.cable_ends(c), 0.4, Color(BAD_COL, 0.8))
			hint.emit("Remove pylon and its lines", true)
		"cable":
			sk.line(sim.cable_ends(sim.cables[_plan.id]), 0.6, Color(BAD_COL, 0.9))
			hint.emit("Remove power line", true)
		"track":
			var pts: PackedVector2Array = sim.rail.tracks[_plan.id].pts
			sk.line(pts, 4.2, BAD_COL)
			hint.emit("Take up this track, %s back" % Defs.money(Geo.length(pts) * RailNet.COST * 0.5), true)
		"train":
			var l: Dictionary = sim.rail.lines[_plan.id]
			sk.line(Way.cut(l.path, float(l.s) - RailNet.length_of(l), float(l.s)), 4.0, BAD_COL)
			hint.emit("Sell this train, %s back" % Defs.money((RailNet.LOCO + RailNet.WAGON * RailNet.WAGONS) * 0.5), true)
		"road":
			sk.line(sim.roads[_plan.id].pts, Geo.ROAD_W * 2.0, BAD_COL)
			hint.emit("Remove this piece of road, %s back" % Defs.money(sim.road_worth(sim.roads[_plan.id])), true)
		_:
			hint.emit("", true)


func _demolish() -> void:
	match _plan.get("kind", ""):
		"building":
			sim.demolish(_plan.id)
		"link":
			sim.transport.remove(_plan.id)
		"pipe":
			sim.remove_pipe(_plan.id)
		"pylon":
			sim.remove_pylon(_plan.id)
		"cable":
			sim.remove_cable(_plan.id)
		"road":
			sim.remove_road(_plan.id)
		"track":
			sim.rail.remove(_plan.id)
		"train":
			sim.rail.remove_line(_plan.id)
		"hq":
			_fail()
			return
		_:
			return
	Sfx.play("demolish", 0.7)
	_hover = null


# -------------------------------------------------------------- clicks ------
func _fail() -> void:
	Sfx.play("error", 0.6)


func _pick() -> void:
	var b := world.building_under(mouse)
	world.select(b.id if b else 0)
	if b:
		Sfx.play("click", 0.5)
	elif sim.zone_at(_ground()) != 0:
		zone_picked.emit()
		return
	else:
		var r := _link_at(_ground())
		if r:
			Sfx.play("click", 0.5)
			link_picked.emit(r)
			return
	picked.emit(b)


func _press() -> void:
	match mode:
		"build":
			_holding = true
			_grab = _ground()
			_hold_at = _plan.pos
			return
		"link":
			_press_link()
		"cable":
			_press_cable()
		"pipe":
			_press_pipe()
		"road":
			road.press()
		"rail":
			rail.press()
		"zone":
			if _via.size() > 2 and _last.distance_to(_via[0]) < 5.0:
				_close_zone()
			else:
				_via.append(_last)
				Sfx.play("click", 0.6)
		"demolish":
			_demolish()
	if mode != "":
		_refresh(true)
