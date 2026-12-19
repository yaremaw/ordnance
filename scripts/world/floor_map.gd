class_name FloorMap
extends RefCounted
## How the forklifts of a house drive: with their whole body, along the aisles, in round corners, backwards where there
## is no room to turn. A state is a cell of half a metre, one of four directions and whether it drives backwards.
## Places where the body touches something are very dear, so they are only used when there is no other way at all.
## Everything is in the frame of the building.

const CELL := 0.5
const FINE := 0.25
const PAD := 20                      ## fine cells around the grounds
const BODY := [0.08, 0.6]            ## middles of the circles that make up a body, behind the front axle
const LOAD := -1.15                  ## and of the one around the forks
const WIDE := 0.6                    ## their radius
const AIR := 0.9                     ## this far away from everything is better still
const ARM := 1.1
const SPEED := 2.9
const BACK := 1.9                    ## backwards
const TURN := 1.5                    ## radians a second
const PUSH := 1.9                    ## metres a second and second
## Ways from one state to the next: [cells ahead, cells to the left, quarter turns to the left].
const MOVES := [[1, 0, 0], [2, 2, 1], [2, -2, -1], [3, 3, 1], [3, -3, -1], [4, 1, 0], [4, -1, 0], [0, 0, 1], [0, 0, -1]]

static var _base := {}               ## def_id -> [half, width, height, cells] of the empty hall

var half := Vector2.ZERO
var w := 0
var h := 0
var _fw := 0
var _fine := PackedByteArray()       ## 2 where the middle of a circle must not be, 1 near something
var _solid := PackedByteArray()      ## cells where nobody may be, as in the plan of the bays
var _star := AStar3D.new()
var _cost := PackedFloat32Array()    ## of every place and direction, 0 where nobody can stand
var _curves := []                    ## of every direction and move: places and turns on the way
var _task := -1
var _asked := []                     ## searches on other threads
var _one := Mutex.new()


static var _running := {}            ## tasks that nobody has waited for yet


static func start(job: Callable) -> int:
	var id := WorkerThreadPool.add_task(job)
	_running[id] = true
	return id


static func finish(id: int) -> void:
	if _running.erase(id):
		WorkerThreadPool.wait_for_task_completion(id)


static func done(id: int) -> bool:
	return not _running.has(id) or WorkerThreadPool.is_task_completed(id)


## Lets go of what is ready. The engine keeps a task, and with it the whole map (up to 150 MB), until somebody has
## waited for it, and nobody does when the player has left the hall before a driver got his answer.
static func sweep() -> void:
	for id: int in _running.keys():
		if WorkerThreadPool.is_task_completed(id):
			finish(id)


## Before the game closes: the engine crashes when scripts still run on other threads then.
static func finish_all() -> void:
	for id: int in _running.keys():
		finish(id)


## Starts to work out the map for a plan, on another thread.
func make(def_id: String, plan: BayWays) -> void:
	var m := HallFloor.blocked(def_id)
	half = m[0]
	w = m[1]
	h = m[2]
	_fw = w * 2 + PAD * 2
	_solid = PackedByteArray(plan._cells)
	var lines := []
	for id: Variant in plan.ways:
		var y: Dictionary = plan.ways[id]
		if y.stand.is_finite():
			lines.append([PackedVector2Array(y.pts), 1.45 if y.wide else 0.58])
	_task = FloorMap.start(func() -> void: _build(def_id, lines))   # it holds the map until it is done


func is_ready() -> bool:
	return _task < 0 or FloorMap.done(_task)


func wait() -> void:
	if _task >= 0:
		FloorMap.finish(_task)
		_task = -1


static var _lock := Mutex.new()


func _build(def_id: String, lines: Array) -> void:
	_lock.lock()
	if not _base.has(def_id):
		_base[def_id] = _empty(def_id)
	_fine = PackedByteArray(_base[def_id])
	_lock.unlock()
	for l: Array in lines:
		for i in l[0].size() - 1:
			var a: Vector2 = l[0][i]
			var b: Vector2 = l[0][i + 1]
			var long := a.distance_to(b) * 0.5 + (0.58 if i else 0.0)
			var flat := absf(a.x - b.x) > absf(a.y - b.y)
			_fill(_fine, (a.x + b.x) * 0.5, (a.y + b.y) * 0.5, long if flat else float(l[1]), float(l[1]) if flat else long, 0.0)
	_net()


## The hall without its bays, in fine cells.
func _empty(def_id: String) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_fw * (h * 2 + PAD * 2))
	for e: Dictionary in HallFloor.solids().get(def_id, []):
		var q: Array = e.b
		if e.has("s") or q[1] - q[4] * 0.5 > 2.2 or q[1] + q[4] * 0.5 < 0.34:
			continue
		_fill(out, q[0], q[2], q[3] * 0.5, q[5] * 0.5, float(q[6]))
	for e: Dictionary in HallFloor.halls().get(def_id, []):
		match e.k:
			"slot":
				var gun: bool = e.r == "gun"
				_fill(out, e.p[0], e.p[2], 0.9 if gun else 0.6, 1.4 if gun else 0.6, float(e.a))
			"assembly":
				for x: float in e.at:
					_fill(out, x, e.line, 3.9, 1.5, 0.0)
			"park":
				_fill(out, e.p[0], e.p[2], 3.9, 1.5, 0.0)
			"work":
				_fill(out, e.p[0], e.p[2], 0.15, 0.15, 0.0)
	return out


func _fill(to: PackedByteArray, x: float, z: float, sx: float, sz: float, a: float) -> void:
	var r := Vector2(sx, sz).length() + AIR
	if absf(sin(a)) < 0.01 or absf(cos(a)) < 0.01:   # straight
		var s := Vector2(sx, sz) if absf(sin(a)) < 0.01 else Vector2(sz, sx)
		for j in range(maxi(0, int((z - s.y - AIR + half.y) / FINE) + PAD), mini(h * 2 + PAD * 2, int((z + s.y + AIR + half.y) / FINE) + PAD + 1)):
			var dz := maxf(0.0, absf((j - PAD + 0.5) * FINE - half.y - z) - s.y)
			for i in range(maxi(0, int((x - s.x - AIR + half.x) / FINE) + PAD), mini(_fw, int((x + s.x + AIR + half.x) / FINE) + PAD + 1)):
				var n := j * _fw + i
				if to[n] == 2:
					continue
				var dx := maxf(0.0, absf((i - PAD + 0.5) * FINE - half.x - x) - s.x)
				var far := dx * dx + dz * dz
				if far < AIR * AIR:
					to[n] = 2 if far < (WIDE - 0.06) * (WIDE - 0.06) else 1
		return
	for j in range(maxi(0, int((z - r + half.y) / FINE) + PAD), mini(h * 2 + PAD * 2, int((z + r + half.y) / FINE) + PAD + 1)):
		for i in range(maxi(0, int((x - r + half.x) / FINE) + PAD), mini(_fw, int((x + r + half.x) / FINE) + PAD + 1)):
			if to[j * _fw + i] == 2:
				continue
			var d := Vector2((i - PAD + 0.5) * FINE - half.x - x, (j - PAD + 0.5) * FINE - half.y - z).rotated(a).abs() - Vector2(sx, sz)
			var far := d.max(Vector2.ZERO).length()
			if far < AIR:
				to[j * _fw + i] = 2 if far < WIDE - 0.06 else 1


func _near(x: float, z: float) -> int:
	var i := int((x + half.x) / FINE + PAD)
	var j := int((z + half.y) / FINE + PAD)
	if i < 0 or j < 0 or i >= _fw or j >= h * 2 + PAD * 2:
		return 0
	return _fine[j * _fw + i]


## What it costs to stand somewhere: 1 is free, more near things, very much inside them.
func cost_at(x: float, z: float, yaw: float) -> float:
	var s := sin(yaw)
	var c := cos(yaw)
	var out := 1.0
	for q: float in BODY:
		var n := _near(x + s * q, z + c * q)
		if n:
			out += 14.0 if n == 2 else 0.15
	return out + [0.0, 0.1, 1.6][_near(x + s * LOAD, z + c * LOAD)]


## Steps in the fine map from the middle of a cell to the circles of a body that stands at v, turned by yaw.
func _steps(v: Vector3, yaw: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for q: float in BODY:
		out.append(floori((v.z + cos(yaw) * q) / FINE + 0.0001) * _fw + floori((v.x + sin(yaw) * q) / FINE + 0.0001))
	return out


func _net() -> void:
	_curves = []
	var checks := []    # of every direction and move: what has to be free
	var stands := []
	var loads := PackedInt32Array()
	for d in 4:
		var yaw := d * PI / 2
		var l := []
		var c := []
		for m: Array in MOVES:
			var line := _curve(yaw, m)
			l.append(line)
			var all := PackedInt32Array()
			for v in line:
				for q in _steps(v, v.y):
					if not all.has(q):
						all.append(q)
			c.append(all)
		_curves.append(l)
		checks.append(c)
		stands.append(_steps(Vector3.ZERO, yaw))
		loads.append(floori(cos(yaw) * LOAD / FINE + 0.0001) * _fw + floori(sin(yaw) * LOAD / FINE + 0.0001))
	_cost.resize(w * h * 4)
	var at := PackedInt32Array()     # free states
	var base := PackedInt32Array()
	for j in h:
		for i in w:
			if _solid[j * w + i]:
				continue
			var b := (j * 2 + 1 + PAD) * _fw + i * 2 + 1 + PAD
			for d in 4:
				var c := 1.0
				for q: int in stands[d]:
					var v := _fine[b + q]
					if v:
						c += 14.0 if v == 2 else 0.15
				var v2 := _fine[b + loads[d]]
				if v2:
					c += 1.6 if v2 == 2 else 0.1
				var n := (j * w + i) * 4 + d
				_cost[n] = c
				at.append(n)
				base.append(b)
	_star.reserve_space(at.size() * 2 + 8)
	for n in at:
		var c := _cost[n]
		var d := n % 4
		var p := Vector3((n / 4 % w + 0.5) * CELL - half.x + [0.0, ARM, 0.0, -ARM][d], 0, (n / 4 / w + 0.5) * CELL - half.y + [ARM, 0.0, -ARM, 0.0][d])
		_star.add_point(n * 2, p, c)
		p.y = 1.0
		_star.add_point(n * 2 + 1, p, c * 1.5)
		_star.connect_points(n * 2, n * 2 + 1)
	for u in at.size():
		var n := at[u]
		var d := n % 4
		var i := n / 4 % w
		var j := n / 4 / w
		var b := base[u]
		var clean := _cost[n] < 10.0
		var ax: int = [0, -1, 0, 1][d]
		var az: int = [-1, 0, 1, 0][d]
		for k in 8:   # the last one is the same as the one before from the other side
			var m: Array = MOVES[k]
			var x: int = i + ax * m[0] + az * m[1]
			var z: int = j + az * m[0] - ax * m[1]
			if x < 0 or z < 0 or x >= w or z >= h:
				continue
			var to: int = (z * w + x) * 4 + (d + m[2] & 3)
			var c2 := _cost[to]
			if c2 == 0.0:
				continue
			if k:
				if clean and c2 < 10.0:
					var ok := true
					for q: int in checks[d][k]:
						if _fine[b + q] == 2:
							ok = false
							break
					if not ok:
						continue
				elif k != 7:
					continue
			if k == 7:
				_star.connect_points(n * 2, to * 2)
			else:
				_star.connect_points(n * 2, to * 2, false)
				_star.connect_points(to * 2 + 1, n * 2 + 1, false)


## Places (x, z) and turns (y) on the way of a move, without its beginning and with its end.
func _curve(yaw: float, m: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var ahead := Vector2(-sin(yaw), -cos(yaw))
	var left := Vector2(ahead.y, -ahead.x)
	var add := func(a: float, l: float, turn: float) -> void:
		var p := ahead * a + left * l
		out.append(Vector3(p.x, yaw + turn, p.y))
	if m[0] == 0:
		for i in range(1, 7):
			add.call(0.0, 0.0, float(m[2]) * PI / 12.0 * i)
	elif m[2] != 0:
		var r: float = m[0] * CELL
		for i in range(1, 9):
			var u := i * PI / 16.0
			add.call(sin(u) * r, (1.0 - cos(u)) * r * m[2], u * m[2])
	elif m[1] != 0:
		var long: float = m[0] * CELL
		for i in range(1, 9):
			var u := i / 8.0
			add.call(u * long, (u * u * (3.0 - 2.0 * u)) * CELL * m[1], atan(6.0 * u * (1.0 - u) * CELL * m[1] / long))
	else:
		add.call(CELL, 0.0, 0.0)
	return out


func _state(at: Vector3, yaw: float) -> int:
	var i := int((at.x + half.x) / CELL)
	var j := int((at.z + half.y) / CELL)
	var d := posmod(roundi(yaw / (PI / 2)), 4)
	var best := -1
	var near := INF
	for r in [1, 4]:
		for y in range(maxi(0, j - r), mini(h, j + r + 1)):
			for x in range(maxi(0, i - r), mini(w, i + r + 1)):
				var n := (y * w + x) * 4 + d
				if _cost[n] == 0.0 or _star.is_point_disabled(n * 2):
					continue
				var far := Vector2((x + 0.5) * CELL - half.x - at.x, (y + 0.5) * CELL - half.y - at.z).length() + _cost[n] * 0.05
				if far < near:
					near = far
					best = n
		if best >= 0:
			break
	return best


## Cells near others who stand in the way, for one search.
func _shut(others: Array) -> PackedInt64Array:
	var out := PackedInt64Array()
	for o: Array in others:
		var c: Vector3 = o[0] - HallFloor.ahead(o[1]) * 0.6
		for j in range(maxi(0, int((c.z - 3.4 + half.y) / CELL)), mini(h, int((c.z + 3.4 + half.y) / CELL))):
			for i in range(maxi(0, int((c.x - 3.4 + half.x) / CELL)), mini(w, int((c.x + 3.4 + half.x) / CELL))):
				for d in 4:
					var n := (j * w + i) * 4 + d
					if _cost[n] > 0.0 and not _star.is_point_disabled(n * 2) and touch(Vector3((i + 0.5) * CELL - half.x, 0, (j + 0.5) * CELL - half.y), d * PI / 2, o[0], o[1]):
						_star.set_point_disabled(n * 2)
						_star.set_point_disabled(n * 2 + 1)
						out.append(n * 2)
	return out


## Are two forklifts in each other, with their forks?
static func touch(a: Vector3, ya: float, b: Vector3, yb: float, gap := 1.38) -> bool:
	if a.distance_squared_to(b) > 16.0:
		return false
	var fa := HallFloor.ahead(ya)
	var fb := HallFloor.ahead(yb)
	for p: float in [-LOAD, 0.0, -0.55, -1.1]:
		for q: float in [-LOAD, 0.0, -0.55, -1.1]:
			if (a + fa * p).distance_squared_to(b + fb * q) < gap * gap:
				return true
	return false


## The way from one place to another: {p: places, y: turns, t: seconds}, empty when there is none.
## others: [[place, turn], ...] who do not move.
func drive(from: Vector3, yaw: float, to: Vector3, turn: float, others := []) -> Dictionary:
	wait()
	return _search(from, yaw, to, turn, others)


## The same on another thread: {task, out}. out is a way in any case, with "lost" if it had to be a straight line.
func ask(from: Vector3, yaw: float, to: Vector3, turn: float, others: Array) -> Dictionary:
	wait()
	var box := {"out": {}, "task": -1, "step": null}   # complete from the start: a key added while the other thread writes breaks it
	box.task = FloorMap.start(func() -> void: box.out = _any(from, yaw, to, turn, others))
	_asked.append(box.task)
	return box


## Is the answer there?
func told(box: Dictionary, now := false) -> bool:
	if not _asked.has(box.task):
		return true
	if not now and not FloorMap.done(box.task):
		return false
	FloorMap.finish(box.task)
	_asked.erase(box.task)
	return true


func _any(from: Vector3, yaw: float, to: Vector3, turn: float, others: Array) -> Dictionary:
	var out := _search(from, yaw, to, turn, others)
	if out.is_empty():
		out = _search(from, yaw, to, turn, [])
	if out.is_empty():
		out = straight(from, yaw, to, turn)
		out.lost = true
	return out


func _search(from: Vector3, yaw: float, to: Vector3, turn: float, others: Array) -> Dictionary:
	_one.lock()
	var off := _shut(others)
	var a := _state(from, yaw)
	var z := _state(to, turn)
	var ids := _star.get_id_path(a * 2, z * 2) if a >= 0 and z >= 0 else PackedInt64Array()
	for n: int in off:
		_star.set_point_disabled(n, false)
		_star.set_point_disabled(n + 1, false)
	_one.unlock()
	if ids.is_empty() or (not others.is_empty() and _at(z * 2).distance_to(to) > 0.75):
		return {}
	var p := PackedVector3Array()
	var y := PackedFloat32Array()
	var stop := PackedByteArray()
	var add := func(v: Vector3, k: float, s := 0) -> void:
		p.append(Vector3(v.x, HallFloor.FLOOR, v.z))
		y.append(k)
		stop.append(s)
	add.call(_at(ids[0]), (ids[0] / 2 % 4) * PI / 2, 1)
	for i in range(1, ids.size()):
		var n0 := ids[i - 1]
		var n1 := ids[i]
		if n0 / 2 == n1 / 2:
			stop[-1] = 1
			continue
		var back := n0 % 2 == 1
		var s := n1 if back else n0
		var e := n0 if back else n1
		var d := s / 2 % 4
		var c0 := Vector2i(s / 8 % w, s / 8 / w)
		var c1 := Vector2i(e / 8 % w, e / 8 / w)
		var ahead := Vector2i(-roundi(sin(d * PI / 2)), -roundi(cos(d * PI / 2)))
		var left := Vector2i(ahead.y, -ahead.x)
		var q := c1 - c0
		var t := posmod(e / 2 % 4 - d, 4)
		var move := [q.x * ahead.x + q.y * ahead.y, q.x * left.x + q.y * left.y, -1 if t == 3 else t]
		var k := MOVES.find(move)
		var o := _at(s)
		var line: PackedVector3Array = _curves[d][k]
		if back:
			for u in range(line.size() - 2, -1, -1):
				add.call(o + Vector3(line[u].x, 0, line[u].z), line[u].y)
			add.call(o, d * PI / 2)
		else:
			for v: Vector3 in line:
				add.call(o + Vector3(v.x, 0, v.z), v.y)
		if move[0] == 0:
			stop[-1] = 1
			stop[-1 - line.size()] = 1
	stop[-1] = 1
	return _timed(p, y, stop, from, yaw, to, turn)


func _at(id: int) -> Vector3:
	var c := id / 8
	return Vector3((c % w + 0.5) * CELL - half.x, HallFloor.FLOOR, (c / w + 0.5) * CELL - half.y)


func _timed(p: PackedVector3Array, y: PackedFloat32Array, stop: PackedByteArray, from: Vector3, yaw: float, to: Vector3, turn: float) -> Dictionary:
	var n := p.size()
	for i in range(1, n):   # one after the other without jumps
		y[i] = y[i - 1] + angle_difference(y[i - 1], y[i])
	if n == 1:
		p.append(to)
		y.append(y[0])
		stop.append(1)
		n = 2
	# cells are not exactly where it stands and wants to go: that is made up for on the first and last metres
	var run := PackedFloat32Array([0.0])
	for i in range(1, n):
		run.append(run[-1] + p[i].distance_to(p[i - 1]) + absf(y[i] - y[i - 1]) * 0.3)
	var all := maxf(run[-1], 0.01)
	var da := Vector3(from.x - p[0].x, 0, from.z - p[0].z)
	var dz := Vector3(to.x - p[-1].x, 0, to.z - p[-1].z)
	var ya := angle_difference(y[0], yaw)
	var yz := angle_difference(y[-1], turn)
	var room := minf(2.0, all)
	for i in n:
		var u := 1.0 - smoothstep(0.0, room, run[i])
		var v := 1.0 - smoothstep(0.0, room, all - run[i])
		if all < 0.02:
			u = 1.0 - i
			v = i
		p[i] += da * u + dz * v
		y[i] += ya * u + yz * v
	var top := PackedFloat32Array()   # speed at every place
	for i in n:
		top.append(0.0 if stop[i] else SPEED)
	for i in range(1, n):
		var d := p[i].distance_to(p[i - 1])
		var r := absf(y[i] - y[i - 1])
		var v := minf(SPEED, TURN * d / r) if r > 0.001 else SPEED
		if d > 0.001 and (p[i] - p[i - 1]).dot(HallFloor.ahead(y[i])) < 0.0:
			v = minf(v, BACK)
		top[i] = minf(top[i], v)
		top[i - 1] = minf(top[i - 1], v)
	for i in range(1, n):
		top[i] = minf(top[i], sqrt(top[i - 1] * top[i - 1] + 2.0 * PUSH * p[i].distance_to(p[i - 1])))
	for i in range(n - 2, -1, -1):
		top[i] = minf(top[i], sqrt(top[i + 1] * top[i + 1] + 2.0 * PUSH * p[i].distance_to(p[i + 1])))
	var t := PackedFloat32Array([0.0])
	for i in range(1, n):
		var d := p[i].distance_to(p[i - 1])
		t.append(t[-1] + maxf(d / maxf(0.25, (top[i] + top[i - 1]) * 0.5), absf(y[i] - y[i - 1]) / TURN))
	return {"p": p, "y": y, "t": t, "i": 0, "now": 0.0}


func straight(from: Vector3, yaw: float, to: Vector3, turn: float) -> Dictionary:
	var p := PackedVector3Array()
	var y := PackedFloat32Array()
	var stop := PackedByteArray()
	var n := maxi(2, int(from.distance_to(to) / 0.3))
	for i in n + 1:
		p.append(from.lerp(to, i / float(n)))
		y.append(lerp_angle(yaw, turn, i / float(n)))
		stop.append(1 if i == 0 or i == n else 0)
	return _timed(p, y, stop, from, yaw, to, turn)


## Where somebody is on the way at a time: [place, turn].
static func pose(r: Dictionary, time: float) -> Array:
	var t: PackedFloat32Array = r.t
	var i := clampi(t.bsearch(time), 1, t.size() - 1)
	var u := clampf((time - t[i - 1]) / maxf(t[i] - t[i - 1], 0.0001), 0.0, 1.0)
	return [r.p[i - 1].lerp(r.p[i], u), lerpf(r.y[i - 1], r.y[i], u)]


## Places to wait: clear of the machines and of the places where the others work, with the back to something.
## busy: [[place, turn], ...] where forklifts work. part: does a cell belong to them?
## shun: [from, to, how near, how bad] of lines where nobody likes to have a forklift.
func parking(n: int, busy: Array, part: Callable, shun := []) -> Array:
	wait()
	var near := PackedFloat32Array()   # how far the next place is where somebody works
	near.resize(w * h)
	near.fill(3.4)
	var mid := Vector3.ZERO
	for b: Array in busy:
		mid += b[0] / busy.size()
		var c: Vector3 = b[0] - HallFloor.ahead(b[1]) * 0.6
		for j in range(maxi(0, int((c.z - 3.4 + half.y) / CELL)), mini(h, int((c.z + 3.4 + half.y) / CELL))):
			for i in range(maxi(0, int((c.x - 3.4 + half.x) / CELL)), mini(w, int((c.x + 3.4 + half.x) / CELL))):
				near[j * w + i] = minf(near[j * w + i], Vector2((i + 0.5) * CELL - half.x - c.x, (j + 0.5) * CELL - half.y - c.z).length())
	var list := []
	for j in range(1, h - 1):
		for i in range(1, w - 1):
			if _solid[j * w + i] or near[j * w + i] < 2.0 or not part.call(j * w + i):
				continue
			var at := Vector3((i + 0.5) * CELL - half.x, HallFloor.FLOOR, (j + 0.5) * CELL - half.y)
			var bad := 0.0
			for q: Array in shun:
				var p := Vector2(at.x, at.z)
				if Geometry2D.get_closest_point_to_segment(p, q[0], q[1]).distance_to(p) < q[2]:
					bad += q[3]
			for d in 4:
				var c := _cost[(j * w + i) * 4 + d]
				if c > 3.0:
					continue
				var y := d * PI / 2
				var back := _near(at.x + sin(y) * 1.4, at.z + cos(y) * 1.4) == 2
				var side := _near(at.x + cos(y) * 0.75, at.z - sin(y) * 0.75) == 2 or _near(at.x - cos(y) * 0.75, at.z + sin(y) * 0.75) == 2
				list.append([at.distance_to(mid) * 0.25 + (0.0 if back else 3.0) + (0.0 if side else 1.5) + (3.4 - near[j * w + i]) * 3.0 + c * 0.5 + bad, at, y])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := []
	for q: Array in list:
		if out.size() >= n:
			break
		if out.all(func(o: Array) -> bool: return o[0].distance_to(q[1]) > 2.0 and not touch(o[0], o[1], q[1], q[2], 1.6)):
			out.append([q[1], q[2]])
	return out
