extends "res://tests/scenarios/field.gd"
## Soldier and tank cross a raised road: nobody sinks in or gets stuck at the kerb. Then pictures of vehicles on the road.

var shot := {}


func run(tree: SceneTree) -> void:
	load_demo()
	await enter(tree)
	w.land.clock = 0.4
	var at := Vector2.INF   # beside a road of asphalt, with nothing around
	for r: Dictionary in s.roads.values():
		var q := Way.at(r.pts, Geo.length(r.pts) * 0.5)
		if r.kind == "asphalt" and Geo.length(r.pts) > 30.0 and s.buildings.values().all(func(b: Building) -> bool: return b.distance(q) > 14.0):
			var d := Way.dir(r.pts, Geo.length(r.pts) * 0.5)
			at = q + Vector2(-d.y, d.x) * 8.0
	print("beside a road at ", at)
	for who: String in ["soldier"]:
		go(who, "gate", ["tank"])
		await secs(1.0)
		var me: Node3D = f.trooper if who == "soldier" else f.rovers[0]
		for way: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			me.global_position = Geo.v3(at, w.roads.lift(at) + 0.1)
			await secs(0.6)
			var high := 0.0
			var deep := 0.0
			var from := me.global_position
			for i in 30:
				await secs(0.12, func() -> void: f.walk(way.x, way.y, true))
				var p := me.global_position
				var l := w.roads.lift(Vector2(p.x, p.z))
				high = maxf(high, p.y)
				deep = minf(deep, p.y - l)
				if l > 0.25 and not shot.has(who):
					shot[who] = true
					f.walk(0, 0)
					await secs(0.5)
					await t.shot("walk_" + who)
			print("%-8s %s went %.1f m, highest %.2f, at most %.2f under the road" % [who, way, from.distance_to(me.global_position), high, -deep])
			f.walk(0, 0)
		f.quit()
		await t.wait(2.0)
	go("tank", "gate")
	await secs(1.0)
	var road := Geo.closest_on_line(at, s.roads[s.road_spot(at, 12.0).id].pts)
	for side: float in [1.0, -1.0]:   # over the road from both sides, at walking pace and faster
		var d := (road - at).normalized() * side
		f.seat.place(Geo.v3(road - d * 13.0, 0.5), atan2(-d.x, -d.y))
		f.yaw = atan2(-d.x, -d.y)
		await secs(1.0)
		f.seat.throttle = 0.5 if side > 0.0 else 1.0
		var out := ""
		for i in 22:
			await secs(0.25)
			var p := f.seat.position
			out += "%.1f:%.2f/%.2f " % [Geo.v2(p).distance_to(road), p.y, w.roads.lift(Geo.v2(p))]
			if i == 9 and side > 0.0 or i == 6 and side < 0.0:
				await t.shot("tank%d" % int(side + 1.0))
		f.seat.throttle = 0.0
		print("tank, metres to the road : height / ground  ", out)
