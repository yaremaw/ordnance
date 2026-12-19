extends "res://tests/scenarios/flora.gd"
## Where roads meet buildings: pictures of driveways and loading bays on every kind of road. N: how many, FROM: the first.


func run(tree: SceneTree) -> void:
	Settings.v.quality = 1
	Settings.changed.emit()
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	hud.visible = false
	var kinds := {}
	for id: int in s.roads:   # all three surfaces
		kinds[id] = s.roads[id].kind
	print("roads ", kinds)
	var seen := {}
	var list := []
	for d: Array in w.roads._drives:
		var l: PackedVector2Array = d[0]
		var on := 0
		var best := INF
		for id: int in s.roads:
			var x := Geo.distance_to_line(l[1], s.roads[id].pts)
			if x < best:
				best = x
				on = id
		var b: Building = null
		for q: Building in s.buildings.values():
			if b == null or q.distance(l[0]) < b.distance(l[0]):
				b = q
		var kind: String = s.roads[on].kind if best < 6.0 else "highway"
		var key := [b.id]
		if not seen.has(key):
			seen[key] = true
			list.append([l, kind, b])
	print(list.size(), " places")
	var c: OrbitCamera = w.camera
	var from := int(OS.get_environment("FROM"))
	var n := int(OS.get_environment("N")) if OS.get_environment("N") != "" else 12
	for i in range(from, mini(from + n, list.size())):
		var l: PackedVector2Array = list[i][0]
		var mid := (l[0] + l[1]) * 0.5
		var out := (l[1] - l[0]).normalized()
		c.focus(Vector3(mid.x, 0, mid.y), 20.0)
		c.yaw = atan2(out.x, out.y) + 0.45
		c.pitch = 0.6
		await t.wait(2.0)
		await t.shot("door_%02d" % i)
		print(i, " ", list[i][2].def_id, " on ", list[i][1], " ", l[0].distance_to(l[1]))
