extends "res://tests/scenarios/logistics.gd"
## Forklifts inside the houses: does the whole body keep clear of machines, posts, racks, rollers and of the other ones?
## Looks at every hall of the ready-made factory. ONLY=<hall,hall>, SECONDS each, TELL=1 names every place.

const BODY := {"house": [0.5, -0.4, 1.14], "electric": [0.58, -0.42, 1.68], "diesel": [0.8, -0.62, 2.55]}   ## half width, front, back


static func box(x: float, z: float, hx: float, hz: float, a: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Vector2 in [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]:
		out.append(Vector2(x, z) + q.rotated(-a))
	return out


static func body(type: String, at: Vector3, yaw: float) -> PackedVector2Array:
	var q: Array = BODY[type]
	var mid := (float(q[1]) + float(q[2])) * 0.5
	var c := at - HallFloor.ahead(yaw) * mid
	return box(c.x, c.z, q[0], (float(q[2]) - float(q[1])) * 0.5, yaw)


## How deep two convex shapes are in each other, 0 when they do not touch.
static func depth(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var out := INF
	for l: Array in [[a, b], [b, a]]:
		for i in l[0].size():
			var n: Vector2 = (l[0][(i + 1) % l[0].size()] - l[0][i]).orthogonal().normalized()
			var a0 := INF
			var a1 := -INF
			var b0 := INF
			var b1 := -INF
			for p: Vector2 in a:
				a0 = minf(a0, n.dot(p))
				a1 = maxf(a1, n.dot(p))
			for p: Vector2 in b:
				b0 = minf(b0, n.dot(p))
				b1 = maxf(b1, n.dot(p))
			out = minf(out, minf(a1 - b0, b1 - a0))
			if out <= 0.0:
				return 0.0
	return out


func run(tree: SceneTree) -> void:
	Settings.v.hints = false
	Game.start_demo("res://assets/demo_factory.dat")
	await enter(tree)
	var long := int(OS.get_environment("SECONDS")) if OS.has_environment("SECONDS") else 60
	var all := [0, 0, 0]
	var seen := {}
	w.cutaway = 1
	var ghosts := 0.0
	for x: Building in s.buildings.values():
		if not HallFloor.useful(x.def_id) or seen.has(x.def_id) or (OS.has_environment("ONLY") and not x.def_id in OS.get_environment("ONLY").split(",")):
			continue
		seen[x.def_id] = true
		w.camera.focus(x.center(), 60.0)
		s.fill_stocks()
		for i in 90:
			await t.process_frame
		var f: FloorView = w.yard.floors.get(x.id)
		if f == null:
			expect(false, "%s: nobody works here" % x.def_id)
			continue
		var things := []
		for e: Dictionary in HallFloor.solids().get(x.def_id, []):
			var q: Array = e.b
			if not e.has("s") and q[1] - q[4] * 0.5 < 2.0 and q[1] + q[4] * 0.5 > 0.34:
				things.append([box(q[0], q[2], q[3] * 0.5, q[5] * 0.5, float(q[6])), "thing %.1f %.1f (%.1f x %.1f, %.1f high)" % [q[0], q[2], q[3], q[5], q[1] + q[4] * 0.5]])
		for id: Variant in f.plan.ways:
			var y: Dictionary = f.plan.ways[id]
			if y.wide or not y.stand.is_finite():
				continue
			for i in y.pts.size() - 1:
				var a: Vector2 = y.pts[i]
				var z: Vector2 = y.pts[i + 1]
				var m := (a + z) * 0.5
				things.append([box(m.x, m.y, 0.6, a.distance_to(z) * 0.5 + (0.6 if i else 0.0), atan2((z - a).x, (z - a).y)), "rollers %.1f %.1f" % [m.x, m.y]])
		var hit := 0
		var met := 0
		var n := 0
		var far := 0.0
		var was := {}
		var spots := {}
		for i in long * 10:
			if i % 50 == 0:
				s.fill_stocks()
			for j in 3:
				await t.process_frame
			for c in f.crew.size():
				var me: Dictionary = f.crew[c]
				var mine := body(me.type, me.at, me.yaw)
				n += 1
				far += me.at.distance_to(was.get(c, me.at))
				was[c] = me.at
				var worst := 0.0
				var what := ""
				for o: Array in things:
					var d := depth(mine, o[0])
					if d > worst:
						worst = d
						what = o[1]
				if worst > 0.08:
					hit += 1
					var k := "%s by %s" % [what, me.steps[0][0] if not me.steps.is_empty() else "rest"]
					var l: Array = spots.get_or_add(k, [0, 0.0, Vector3.ZERO, 0.0])
					l[0] += 1
					if worst > l[1]:
						l[1] = worst
						l[2] = me.at
						l[3] = me.yaw
				for c2 in c:
					var d := depth(mine, body(f.crew[c2].type, f.crew[c2].at, f.crew[c2].yaw))
					if d > 0.05:
						met += 1
						if OS.has_environment("TELL"):
							var k := "forklift %d and %d" % [c2, c]
							var l: Array = spots.get_or_add(k, [0, 0.0, Vector3.ZERO, 0.0])
							l[0] += 1
							if d > l[1]:
								l[1] = d
								l[2] = me.at
								l[3] = me.yaw
		all[0] += n
		ghosts += f.ghosts
		all[1] += hit
		all[2] += met
		expect(hit * 100 <= n and met * 100 <= n, "%s: %d forklifts (%s) drove %d m, in something %.1f %%, in each other %.1f %%, %d pallets late, %d jams, %d ways not found, %.1f s through others" % [x.def_id, f.crew.size(), f.crew[0].type, far, 100.0 * hit / n, 100.0 * met / n, w.yard.late, w.yard.jams, f.lines, f.ghosts])
		w.yard.late = 0
		w.yard.jams = 0
		if OS.has_environment("TELL"):
			var l := spots.keys()
			l.sort_custom(func(a: String, b: String) -> bool: return spots[a][0] > spots[b][0])
			for k: String in l.slice(0, int(OS.get_environment("TELL"))):
				print("    %4d x up to %.2f m: %s, forklift at %.1f %.1f turned %d" % [spots[k][0], spots[k][1], k, spots[k][2].x, spots[k][2].z, rad_to_deg(spots[k][3])])
	print("  all: in something %.1f %%, in each other %.1f %%" % [100.0 * all[1] / all[0], 100.0 * all[2] / all[0]])
