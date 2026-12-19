extends Node
## The game scene: 3D world, mouse tools and interface around the running simulation.


func _ready() -> void:
	if Game.sim == null:  # started directly from the editor
		Game.sim = Sim.new()
		Game.sim.new_game()
	if Game.sim.transport.old_bays:
		await _rebuild()
		if not is_inside_tree():
			return
	var world := World.new()
	add_child(world)
	world.camera.target = Vector3(-184, 0, 10)
	world.camera.dist = 160
	world.camera.pitch = 0.62
	world.camera.snap_now()
	world.attach(Game.sim)
	var tools := Tools.new()
	world.add_child(tools)
	tools.setup(world)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	hud.setup(Game.sim, world, tools)
	var cover := CanvasLayer.new()
	cover.layer = 90
	add_child(cover)
	var back := ColorRect.new()
	back.color = UiKit.DEEP
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	var text := UiKit.label("Preparing the site…", 18, UiKit.CREAM2)
	text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	back.add_child(text)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# everything that drives in later, with turning wheels: reading a model takes up to 0.2 s
	var fleet := Node3D.new()
	world.add_child(fleet)
	for id: String in ["howitzer", "truck", "apc", "ifv", "tank", "spg", "locomotive", "flatcar", "boxcar", "gondola", "tankcar"]:
		fleet.add_child(Models.make(id))
		var n := Models.make(id)
		Models.rolling(n)
		fleet.add_child(n)
	for id: String in ["tank_drive", "apc_drive", "ifv_drive", "spg_drive", "truck_drive", "track_spg", "track_ifv", "howitzer_fire", "howitzer_drive", "hull_open", "gun_cart", "hull_block"]:
		fleet.add_child(Models.make(id, AssemblyView.PRIMER))
	for id: String in ["wip_billet", "wip_turned", "wip_rifle", "wip_case", "wip_grenade", "wip_shell", "wip_block", "wip_cast", "wip_flask", "wip_pulp",
			"item_mould", "empty_pallet"] + Fleet.LOADS.keys().map(func(k: String) -> String: return "item_" + k).filter(func(k: String) -> bool: return k != "item_howitzer"):
		Models.multi(id, [Transform3D.IDENTITY], fleet, false)
	for id: String in ["way_roll", "way_turn", "way_end", "way_gate", "way_plate", "bay_post", "section_sign", "rail_tie_wood", "rail_switch", "rail_buffer"]:
		Models.multi(id, [Transform3D.IDENTITY], fleet)
	var letters := Label3D.new()   # names of the sections
	letters.text = "ABCDEFGHIJKLMNOPQRSTUVWXYZ 1234567890"
	letters.font = UiKit.font(true)
	letters.font_size = 64
	letters.outline_size = 0
	fleet.add_child(letters)
	world.fleet.warm = true
	var sign := world._badge(fleet, 5.0)   # a warning over a building
	sign.get_node("icon").texture = Defs.icon("power")
	sign.visible = true
	var glow := MeshInstance3D.new()
	glow.mesh = PlaneMesh.new()
	glow.material_override = RoadView.fresh()
	fleet.add_child(glow)
	for id: String in ["foundry", "firing_line", "hq"]:   # with the hole that opens in front of the soldier
		var n := Models.make(id)
		Models.peek(n, true)
		fleet.add_child(n)
	Game.sim.nav._refresh()   # the map for finding ways
	while not Game.sim.transport.prepare(30000):
		await get_tree().process_frame
	await world.camera.warm_up()
	var until := Time.get_ticks_msec() + 3000   # grass in sight
	while not world.land.grass.is_settled() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	world.fleet.warm = false
	world.land.felling = true
	fleet.queue_free()
	var fade := create_tween()
	fade.tween_property(back, "modulate:a", 0.0, 0.25)
	fade.tween_callback(cover.queue_free)
	if OS.is_debug_build() and not Game.testing:
		add_child(Trace.new(world))
		add_child(GrassDebug.new(world))


## An older save: its loading bays get places from which the goods find a way into the buildings. Takes some seconds once.
func _rebuild() -> void:
	Game.paused_by_ui += 1
	var layer := CanvasLayer.new()
	add_child(layer)
	var back := ColorRect.new()
	back.color = UiKit.DEEP
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var text := UiKit.label("", 18, UiKit.CREAM2)
	text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	back.add_child(text)
	var done := 0.0
	while done < 1.0:
		text.text = "Older save: moving the loading bays, %d %%" % int(done * 100)
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_inside_tree():
			return
		done = Game.sim.transport.mend()
	Game.paused_by_ui -= 1
	layer.queue_free()
