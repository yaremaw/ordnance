extends Node
## The game scene: 3D world, mouse tools and interface around the running simulation.


func _ready() -> void:
	if Game.sim == null:  # started directly from the editor
		Game.sim = Sim.new()
		Game.sim.new_game()
	var world := World.new()
	add_child(world)
	world.camera.target = Vector3(-165, 0, 5)
	world.camera.dist = 150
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
	back.color = Color("10151a")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	var text := UiKit.label("Preparing the site…", 18, Color("c9d1d6"))
	text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	back.add_child(text)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# everything that drives in later, with turning wheels: reading a model takes up to 0.2 s
	var fleet := Node3D.new()
	world.add_child(fleet)
	for id: String in ["howitzer", "apc", "tank", "spg", "patrol_boat", "corvette", "locomotive", "flatcar", "boxcar"]:
		fleet.add_child(Models.make(id))
		var n := Models.make(id)
		Models.rolling(n)
		fleet.add_child(n)
	for id: String in ["bay_hatch", "bay_table", "bay_rollers", "bay_post", "section_sign"]:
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
	world.fleet.warm = false
	fleet.queue_free()
	var fade := create_tween()
	fade.tween_property(back, "modulate:a", 0.0, 0.25)
	fade.tween_callback(cover.queue_free)
	if OS.is_debug_build() and not Game.testing:
		add_child(Trace.new(world))
