extends "res://tests/scenarios/logistics.gd"
## Every lorry of a depot is in the picture once: in its stall or on the road, never a second time in the yard.


## Lorries standing in the depot's own model, next to the ones the fleet draws.
func _extra(b: Building) -> int:
	var n := 0
	for c: Node in w._views[b.id].node.find_children("*", "Node3D", true, false):
		if c.scene_file_path.ends_with("truck.glb") and c.is_visible_in_tree():
			n += 1
	return n


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_new("standard", "Test", true)
	await enter(tree)
	s.next_event = 999.0
	var b := plant(s)
	w.camera.focus(b.td.center(), 60)
	await t.wait(1.5)
	var own := s.transport.traffic.rigs.values().filter(func(v: Rig) -> bool: return v.type == "lorry" and v.owner == b.td.id)
	expect(own.size() == b.td.trucks.size(), "%d lorries for %d places of the depot" % [own.size(), b.td.trucks.size()])
	var home := own.filter(func(v: Rig) -> bool: return v.state != "away").size()
	expect(home > 0 and w.fleet._kit.has("lorry") and w.fleet._kit.lorry.body.shown > 0, "%d stand in their stalls, %d in the picture" % [home, w.fleet._kit.lorry.body.shown])
	var most := _extra(b.td)
	for i in 30:   # some leave with goods and come back
		feed(s)
		await t.wait(0.2)
		most = maxi(most, _extra(b.td))
	expect(w._views[b.td.id].node.is_visible_in_tree() and most == 0, "no lorry stands there a second time (%d)" % most)
