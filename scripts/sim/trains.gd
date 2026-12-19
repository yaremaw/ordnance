class_name Trains
extends RefCounted
## The railway of the simulation. Every train comes out of the haze in the west, waits at the home signal until there is
## something to load, calls at the station and leaves eastwards until it is out of sight. While one is loaded the next one is
## on its way, so there are up to four of them on the line.
##
## Sim.train is the train that calls next or stands at the station, saved with the game:
##   state   away (on its way to the home signal or waiting there), in, load, out
##   cars    "flat", "box" (both are loaded here), "gondola", "tankcar" (pass through), put: what lies on them, "" nothing
##   cargo   {key: number}, job: what is being loaded, goal: where the locomotive has to stand for the next wagon
##   s, v    metres along the route and speed of every vehicle, the locomotive first, g: how far each coupler is drawn out
##   b       pressure in the brake cylinders, notch: of the controller, road: 0 main line, 1 loading road
##   next    the train after it, gone: those that have left the station
##
## Physics: every vehicle has its mass, its own speed, rolling and curve resistance. The locomotive pulls with constant power
## above a starting effort. Couplers have slack: when it starts, wagon after wagon is picked up, when it brakes they run up
## on each other. Air brakes set from the front to the rear. All in steps of Sim.TICK.

const SLACK := 0.12              ## metres of play in a pair of couplers
const EFFORT := 400.0            ## kN at the start
const POWER := 2600.0            ## kW at the rails
const PLAN := 0.55               ## m/s² with which the driver means to brake
const BRAKES := 1.15             ## m/s² with full pressure
const LINE_V := 33.0             ## m/s on the open line
const YARD_V := 15.0             ## over the turnouts
const SHUNT_V := 3.0
const ENGINE := 120.0            ## tonnes
const EMPTY := {"flat": 21.0, "box": 25.0, "gondola": 78.0, "tankcar": 70.0}   ## tonnes, those that pass through are full
const HOLD := 22.0               ## seconds the home signal stays red after a train, not with an engine shed
const START := 60.0              ## metres from the end of the line where trains come into being
const FIRST := 2000.0            ## the first one is already on its way when the station is built
const UNSEEN := 3000.0           ## metres outside the land: up to here a train may still get other wagons
const BOX_AT := [-56.0, -8.0]    ## from where to where covered wagons can stand at the shed, in the frame of the station
const FLAT_AT := [4.0, 47.0]     ## flat wagons below the gantry
const STOP_AT := 70.0            ## where the locomotive stands at most

var rails := Rails.new()
var events := []                 ## [kind, train, vehicle, strength] for the eyes and ears: knock, horn, air, start
var _sim: WeakRef
var version := 0                 ## counts how often the tracks were laid
var _laid := ""                  ##   and what for


func _init(sim: SimLand) -> void:
	_sim = weakref(sim)


static func new_train(cars: Array, number: int) -> Dictionary:
	var n := cars.size()
	var t := {"state": "away", "x": 0.0, "t": 0.0, "cargo": {}, "cars": cars, "put": [], "job": {}, "no": number,
		"s": START, "v": [], "g": [], "b": [], "notch": 0.0, "road": 1}
	for i in n + 1:
		t.v.append(LINE_V)
		t.b.append(0.0)
	for i in n:
		t.put.append("")
		t.g.append(SLACK)
	return t


## All trains on the line, the one at the station first.
func all() -> Array:
	var sim: SimLand = _sim.get_ref()
	var out := []
	if sim.train.has("s"):
		out.append(sim.train)
	if not sim.train.get("next", {}).is_empty():
		out.append(sim.train.next)
	return out + sim.train.get("gone", [])


## Goods that have left the station and are not paid for yet.
func cargo() -> Dictionary:
	var sim: SimLand = _sim.get_ref()
	var out: Dictionary = sim.train.cargo.duplicate()
	for g: Dictionary in sim.train.get("gone", []):
		for k: String in g.cargo:
			out[k] = int(out.get(k, 0)) + int(g.cargo[k])
	return out


static func length_of(t: Dictionary, i: int) -> float:
	return Rails.LENGTH["loco" if i == 0 else t.cars[i - 1]]


## Middle of a vehicle of a train in metres along its route, 0 is the locomotive.
static func middle(t: Dictionary, i: int) -> float:
	var s: float = t.s
	for k in i:
		s -= length_of(t, k) + float(t.g[k])
	return s - length_of(t, i) * 0.5


static func tail(t: Dictionary) -> float:
	var n: int = t.cars.size()
	return middle(t, n) - length_of(t, n) * 0.5


## Middle of wagon i of the train at the station.
func wagon(i: int) -> Vector3:
	var sim: SimLand = _sim.get_ref()
	return rails.at(int(sim.train.road), middle(sim.train, i + 1)) if sim.train.has("s") else Vector3.ZERO


# ==================================================================== running ==
func _mass(t: Dictionary, i: int) -> float:
	if i == 0:
		return ENGINE
	var m: float = EMPTY[t.cars[i - 1]]
	var k: String = t.put[i - 1]
	if k != "":
		m += (44.0 if Fleet.self_driving(k) else 6.0) if t.cars[i - 1] == "flat" else 34.0
	return m


## One step. goal: where the front of the locomotive shall come to rest, INF for nowhere. limit: how fast it may go here.
func run(t: Dictionary, dt: float, goal: float, limit: float) -> void:
	var v: Array = t.v
	var g: Array = t.g
	var b: Array = t.b
	var n := v.size()
	var d: float = goal - float(t.s)
	var way := -1.0 if d < -0.02 else 1.0
	var far := absf(d)
	var fast: float = v[0] * way
	var stands := absf(v[0]) < 0.005
	if far < 0.02 and rests(t):
		return
	if fast > 18.0 and limit >= LINE_V and far > 2500.0:   # out on the line it runs like one piece
		v.fill(move_toward(fast, LINE_V, 0.2 * dt))
		t.s += v[0] * dt
		return
	var w := PackedFloat64Array()
	for i in n:
		w.append(1.0 / _mass(t, i))
	var allowed := minf(limit, sqrt(2.0 * PLAN * maxf(far - 0.4, 0.0)) + 0.1)
	var pinned := far < 1.6 and absf(fast) < 0.9    # the last metre with the straight air brake, a matter of feeling
	# the driver
	var err := allowed - fast
	var demand := 0.0
	if far < 0.02:
		t.notch = 0.0
		demand = 0.5
	elif err > 0.0 and not (fast > 1.0 and allowed < limit and err < 0.4):
		t.notch = move_toward(float(t.notch), clampf(err * 0.6, 0.12, 1.0), dt * 0.4)
	else:
		t.notch = move_toward(float(t.notch), 0.0, dt * 2.0)
		if err < 0.3:
			demand = clampf((fast * fast / (2.0 * maxf(far, 0.5)) if allowed < limit else 0.0) / BRAKES + (0.3 - err) * 0.5, 0.05, 1.0)
	if demand > 0.1 and float(b[0]) < 0.04 and fast > 3.0:
		events.append(["air", t, 0, demand])
	if stands and float(t.notch) > 0.0 and far > 1.0 and limit > SHUNT_V + 0.1:
		events.append(["start", t, 0, 1.0])
	# forces
	for i in n:
		var from: float = demand if i == 0 else b[i - 1]
		b[i] += (from - float(b[i])) * minf(1.0, dt / (0.5 if i == 0 else 0.16))
		var speed := absf(v[i])
		var drag := (0.018 + 0.0002 * speed + 0.00002 * speed * speed) + float(b[i]) * BRAKES
		if speed > YARD_V * 0.3 and limit <= YARD_V:
			drag += 0.02   # turnouts and curves
		v[i] = move_toward(v[i], 0.0, drag * dt)
		if i == 0 and float(t.notch) > 0.0:
			v[0] += way * float(t.notch) * minf(EFFORT, POWER / maxf(absf(fast), 1.0)) * w[0] * dt
	if far < 0.02:
		t.s = goal if goal < INF else t.s
		v[0] = 0.0
		pinned = true
	elif pinned:
		v[0] = way * minf(minf(maxf(absf(fast), 0.05) + 0.3 * dt, limit), clampf(far * 0.8, 0.06, far / dt))
	# couplers: no impulse while there is play, then both go on together
	for k in 8:
		var quiet := true
		for j in n - 1:
			var i := j if k % 2 == 0 else n - 2 - j
			var gap: float = g[i] + (v[i] - v[i + 1]) * dt
			var over := gap - SLACK if gap > SLACK else minf(gap, 0.0)
			if absf(over) < 1e-5:
				continue
			quiet = false
			var dv := over / dt
			if k == 0 and float(g[i]) > 0.004 and float(g[i]) < SLACK - 0.004 and absf(dv) > 0.03:
				events.append(["knock", t, i, minf(absf(dv), 1.0)])
			var a := 0.0 if i == 0 and pinned else w[i]
			var c := w[i + 1]
			v[i] -= dv * a / (a + c)
			v[i + 1] += dv * c / (a + c)
		if quiet:
			break
	if far >= 0.02:
		t.s += v[0] * dt
	for i in n - 1:
		g[i] = clampf(g[i] + (v[i] - v[i + 1]) * dt, 0.0, SLACK)
	if events.size() > 60:
		events = events.slice(-30)


static func rests(t: Dictionary) -> bool:
	return t.v.all(func(v: float) -> bool: return absf(v) < 0.01)


## How fast it may go at s, when it has to be slower from there on.
static func _until(s: float, there: float, v: float) -> float:
	return sqrt(v * v + 2.0 * PLAN * maxf(there - s, 0.0))


func _to_yard(t: Dictionary) -> float:
	if t.road == 0:
		return LINE_V
	var r := rails
	var a := r.s_of(1, r.west - 10.0)
	if t.s < a:
		return minf(LINE_V, _until(t.s, a, YARD_V))
	return YARD_V if tail(t) < r.s_of(1, r.east) else LINE_V


# =================================================================== timetable ==
## A helper that works: there, staffed and with power.
func helper(id: String) -> Building:
	var b: Building = _sim.get_ref().first_of(id)
	return b if b and b.staffed > 0 and b.power > 0.0 else null


## Lays the tracks as soon as there is a station, also while the game stands still.
func prepare() -> void:
	var sim: SimLand = _sim.get_ref()
	var st: Building = sim.first_of("rail_station")
	if st:
		_lay(st, sim.train)


func _lay(st: Building, t: Dictionary) -> void:
	var others := []
	var sign_ := "%s" % st.pos.snapped(Vector2.ONE * 0.1)
	var sim: SimLand = _sim.get_ref()
	for id: String in Rails.HELPERS:
		var b: Building = sim.first_of(id)
		if b:
			others.append({"def_id": id, "pos": b.pos, "yaw": b.yaw, "half": b.half})
			sign_ += id + str(b.pos.snapped(Vector2.ONE * 0.1))
	if sign_ == _laid:
		return
	for o: Dictionary in all():   # nothing jumps to another track below a train that runs
		if rails.open and not rests(o) and absf(float(o.x) - st.pos.x) < 900.0:
			return
	var were := all().map(func(o: Dictionary) -> float: return float(o.x))
	rails.lay(st.pos, others)
	_laid = sign_
	version += 1
	for i in were.size():
		all()[i].s = rails.s_of(int(all()[i].road), were[i])
	if not t.has("s"):
		_mend(st, t)


## A save from before the trains had a length: whatever was under way stands at the station.
func _mend(st: Building, t: Dictionary) -> void:
	var sim: SimLand = _sim.get_ref()
	var at_work: bool = t.state != "away"
	var cars: Array = t.cars if t.has("cars") else consist(st, {})
	var fresh := new_train(cars, 1)
	if at_work:
		fresh.state = "load"
		fresh.cargo = t.get("cargo", {})
		if t.has("put"):
			fresh.put = t.put
		for i in fresh.v.size():
			fresh.v[i] = 0.0
		fresh.s = rails.s_of(1, st.pos.x) + _first_stop(cars)
		fresh.next = new_train(consist(st, fresh), 2)
	else:
		fresh.s = rails.s_of(1, rails.home) - FIRST
	sim.train = fresh


## Wagons for the next train: flat ones for guns and vehicles, covered ones for crates, sometimes others that only pass through.
func consist(st: Building, before: Dictionary) -> Array:
	var w: Dictionary = Defs.TRAINS[st.level - 1]
	var total := int(w.wagons)
	var heavy := 0
	var light := 0
	for of: Dictionary in [st.stock, st.inbound]:
		for k: String in of:
			if Defs.PRODUCTS.has(Defs.base_of(k)) and int(of[k]) > 0:
				if Defs.PRODUCTS[Defs.base_of(k)].ship == "heavy":
					heavy += int(of[k])
				else:
					light += ceili(float(of[k]) / int(w.cap))
	for i in before.get("cars", []).size():   # what the train at the station still takes
		if before.put[i] == "":
			if before.cars[i] == "flat":
				heavy = maxi(0, heavy - 1)
			elif before.cars[i] == "box":
				light = maxi(0, light - 1)
	var more := 1 if helper("rail_crane") else 0
	var flat := mini(heavy, total - (1 if light > 0 else 0))
	var closed := mini(light, total - flat)
	for i in total - flat - closed:   # the rest is there for what comes in the meantime
		if i % 2 == 0:
			flat += 1
		else:
			closed += 1
	flat += more
	var out := []
	for i in flat:
		out.append("flat")
	for i in closed:
		out.append("box")
	var n: int = before.get("no", 0) + 1
	if st.level > 1:
		for k: String in [["gondola"], [], ["tankcar", "tankcar"], ["gondola", "gondola"], [], ["tankcar"]][n % 6]:
			out.append(k)
	return out


func _first_stop(cars: Array) -> float:
	var flat := cars.count("flat")
	var first: float = Rails.LENGTH.loco + Rails.LENGTH.flat * 0.5
	return minf(STOP_AT, (FLAT_AT[0] + 2.5 if flat > 0 else BOX_AT[1] - 2.5) + first + Rails.LENGTH.flat * maxi(0, flat - 1))


## Is there anything that its wagons can take?
func _suits(st: Building, t: Dictionary) -> bool:
	for k: String in st.stock:
		if st.count(k) > 0 and t.cars.has("flat" if Defs.PRODUCTS[Defs.base_of(k)].ship == "heavy" else "box"):
			return true
	return false


func update(dt: float) -> void:
	var sim: SimLand = _sim.get_ref()
	var st: Building = sim.first_of("rail_station")
	if st == null:
		if rails.open and (sim.train.has("s") or not sim.train.get("gone", []).is_empty()):
			_clear(sim)
			_run_gone(sim, dt)
		return
	_lay(st, sim.train)
	if not sim.train.has("s"):
		_mend(st, sim.train)
	var t: Dictionary = sim.train
	var r := rails
	var rail: float = sim.call("mod", "rail")
	match t.state:
		"away":
			_approach(t, dt, st, {}, r.s_of(1, r.home) - 6.0)
			t.t = maxf(0.0, float(t.get("hold", 0.0)))
			var ahead: float = r.s_of(1, r.home) - 6.0 - float(t.s)
			if ahead < 2600.0 and not t.has("next"):
				t.next = new_train(consist(st, t), int(t.no) + 1)
			if ahead > 400.0:
				t.t = maxf(t.t, (ahead - 400.0) / LINE_V)
			if t.has("hold"):
				t.hold = float(t.hold) - dt * rail
				if t.hold <= 0.0:
					t.erase("hold")
			if ahead < 400.0 and not t.has("hold") and rail > 0.0 and st.staffed > 0 and st.power > 0.0 and st.total() > 0:
				st.wait += dt
				if _suits(st, t):
					if st.wait > 5.0 or st.total() >= 12:
						t.state = "in"
						st.wait = 0.0
				elif st.wait > 12.0:   # no wagon for it: the train passes and the next one is another
					st.wait = 0.0
					t.road = 0
					_depart(sim)
		"in":
			var stop: float = r.s_of(1, st.pos.x) + _first_stop(t.cars)
			if not t.has("horn") and stop - float(t.s) < 420.0:
				t.horn = true
				events.append(["horn", t, 0, 1.0])
			run(t, dt, stop, _to_yard(t))
			if t.s == stop and rests(t):
				t.state = "load"
				t.t = 0.0
		"load":
			t.t += dt
			if t.has("goal"):
				run(t, dt, t.goal, SHUNT_V)
				if absf(float(t.goal) - float(t.s)) < 0.03 and rests(t):
					t.erase("goal")
			else:
				run(t, dt, t.s, SHUNT_V)
				if _load(sim, st, t, dt):
					sim.call("spend", 1500, "Transport")
					t.state = "out"
					t.t = 0.0
					events.append(["horn", t, 0, 0.7])
		"out":
			t.t += dt
			if t.t > 2.5:
				run(t, dt, INF, _to_yard(t))
			if tail(t) > r.s_of(1, r.sx + Rails.FRONT if helper("loco_shed") else r.east):
				_depart(sim)
	if not sim.train.get("next", {}).is_empty():
		_approach(sim.train.next, dt, st, sim.train, tail(sim.train) - 40.0 if sim.train.state == "away" else r.s_of(1, r.home) - 6.0)
	_run_gone(sim, dt)
	for o: Dictionary in all():
		o.x = r.at(int(o.road), o.s).x


## Comes closer and waits at the home signal or behind the train before it. As long as nobody can see it, it can still be
## put together.
func _approach(t: Dictionary, dt: float, st: Building, before: Dictionary, goal: float) -> void:
	if float(t.s) < goal + 1.0:
		var was: float = t.s
		run(t, dt, goal, LINE_V)
		var edge := rails.s_of(1, Geo.LAND.position.x - UNSEEN)
		if was < edge and float(t.s) >= edge:
			var cars := consist(st, before if not before.is_empty() else {"no": int(t.no) - 1})
			if cars != t.cars:
				var fresh := new_train(cars, int(t.no))
				for k: String in ["cars", "put", "v", "g", "b"]:
					t[k] = fresh[k]
	elif not rests(t):
		run(t, dt, t.s, LINE_V)


## The train has left the tracks of the station: the next one counts.
func _depart(sim: SimLand) -> void:
	var t: Dictionary = sim.train
	var next: Dictionary = t.get("next", {})
	if next.is_empty():
		next = new_train(consist(sim.first_of("rail_station"), t), int(t.no) + 1)
	var gone: Array = t.get("gone", [])
	t.erase("next")
	t.erase("gone")
	gone.append(t)
	next.gone = gone
	next.hold = 0.0 if helper("loco_shed") else HOLD
	sim.train = next


## The station is pulled down: whatever is on the line drives on and does not come back.
func _clear(sim: SimLand) -> void:
	if not sim.train.has("s"):
		return
	var gone: Array = sim.train.get("gone", [])
	for t: Dictionary in [sim.train, sim.train.get("next", {})]:
		if not t.is_empty():
			if t.state == "away":
				if float(t.s) < rails.s_of(0, Geo.LAND.position.x - UNSEEN):
					continue
				t.road = 0
			t.erase("next")
			t.erase("gone")
			t.state = "out"
			gone.append(t)
	sim.train = {"state": "away", "x": 0.0, "t": 4.0, "cargo": {}, "gone": gone}


func _run_gone(sim: SimLand, dt: float) -> void:
	var gone: Array = sim.train.get("gone", [])
	for t: Dictionary in gone.duplicate():
		run(t, dt, INF, _to_yard(t))
		t.x = rails.at(int(t.road), t.s).x
		if not t.cargo.is_empty() and rails.at(int(t.road), tail(t)).x > Geo.LAND.end.x:
			var x := Geo.LAND.end.x - 40.0
			for k: String in t.cargo:
				sim.call("_deliver", k, t.cargo[k], Vector3(x, 0, Geo.rail_z(x)))
			t.cargo = {}
		if float(t.s) > rails.length(int(t.road)) - 20.0:
			gone.erase(t)


# ===================================================================== loading ==
## Where the locomotive has to stand so that a wagon can be loaded: under the crane or at the goods shed.
func _stop_for(st: Building, t: Dictionary, i: int) -> float:
	var zero := rails.s_of(1, st.pos.x)
	var at := middle(t, i + 1) - zero
	var reach: Array = FLAT_AT if t.cars[i] == "flat" else BOX_AT
	if at > reach[0] and at < reach[1]:
		return t.s
	return float(t.s) + (reach[1] - 2.0 if at < reach[0] else reach[0] + 2.0) - at


## Puts the next gun, vehicle or crates on a wagon. False when nothing is left to do.
func _next_job(sim: SimLand, st: Building, t: Dictionary) -> bool:
	for i in t.cars.size():
		if t.put[i] != "" or not t.cars[i] in ["flat", "box"]:
			continue
		for k: String in st.stock.keys():
			var heavy: bool = Defs.PRODUCTS[Defs.base_of(k)].ship == "heavy"
			if heavy != (t.cars[i] == "flat"):
				continue
			if sim.gun_rest > 0.0 and heavy and not Fleet.self_driving(k):   # still on its way to the crane
				return true
			var stop := _stop_for(st, t, i)
			if absf(stop - float(t.s)) > 0.05:   # the train moves up first
				t.goal = stop
				return true
			var job := {"w": i, "key": k, "t": 0.0, "time": SimLand.LOAD_HEAVY * (0.5 if helper("rail_crane") else 1.0)}
			if Fleet.self_driving(k):
				var x := -1
				for j in st.rollout.size():
					if st.rollout[j].key == k and x < 0:
						x = j
				if x < 0 or float(st.rollout[x].v) > 0.0:   # it has not stopped yet
					continue
				job.row = int(st.rollout[x].row)
				job.s = float(st.rollout[x].s)
				st.rollout.remove_at(x)
			job.n = mini(st.count(k), 1 if heavy else int(Defs.TRAINS[st.level - 1].cap))
			if not heavy:
				job.time = 3.0 + SimLand.LOAD_CRATES * ceilf(float(job.n) / Fleet.pallet(k)) * (0.6 if helper("rail_warehouse") else 1.0)
			st.add(k, -int(job.n))
			t.cargo[k] = int(t.cargo.get(k, 0)) + int(job.n)
			t.put[i] = k
			t.job = job
			return true
	return false


## True when the train is ready to leave.
func _load(sim: SimLand, st: Building, t: Dictionary, dt: float) -> bool:
	if not t.job.is_empty():
		t.job.t += dt * st.speed
		if t.job.t < t.job.time:
			return false
		t.job = {}
		t.t = 0.0
	return not _next_job(sim, st, t) and float(t.t) > ((1.0 if helper("loco_shed") else 3.0) if not t.cargo.is_empty() else 12.0)


# ===================================================================== signals ==
## What the signals show: home, start (end of the loading road), main (beside it), far (in front of the home signal).
func lights() -> Dictionary:
	var sim: SimLand = _sim.get_ref()
	var t: Dictionary = sim.train
	var out := {"home": "red", "start": "red", "main": "red", "far": "yellow"}
	if not rails.open or not t.has("s"):
		return out
	var h := rails.s_of(1, rails.home)
	if t.state == "in" and float(t.s) < h + 8.0:
		out.home = "two_yellow"
	if t.state == "out" and float(t.s) < rails.s_of(1, sim.first_of("rail_station").pos.x + 96.0 if sim.first_of("rail_station") else 0.0) + 8.0:
		out.start = "green"
	for g: Dictionary in t.get("gone", []):
		if g.road == 0 and float(g.s) < h + 8.0:
			out.home = "green"
			out.far = "green"
		if g.road == 0 and float(g.s) < rails.s_of(0, rails.sx + 96.0) + 8.0:
			out.main = "green"
	return out
