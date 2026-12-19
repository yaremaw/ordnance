class_name Sections
extends RefCounted
## The plant is divided into sections: materials, munitions, armour and so on. A new building joins the nearest
## section of its kind or opens a new one, and a yard of raw materials joins the facility beside it. The player can rename a section and move a building to another one.

signal changed

const NEAR := 55.0          ## metres between buildings of one section
const KINDS := {
	"materials": {"name": "Materials", "color": Color(0.80, 0.62, 0.30), "of": ["raw_yard", "foundry", "machine_shop"]},
	"munitions": {"name": "Munitions", "color": Color(0.80, 0.36, 0.28), "of": ["chem_plant", "munitions"]},
	"arms": {"name": "Small Arms", "color": Color(0.52, 0.62, 0.36), "of": ["small_arms"]},
	"artillery": {"name": "Artillery", "color": Color(0.62, 0.50, 0.70), "of": ["artillery_plant"]},
	"armour": {"name": "Armour", "color": Color(0.36, 0.56, 0.64), "of": ["vehicle_assembly", "engine_works"]},
	"logistics": {"name": "Logistics", "color": Color(0.84, 0.76, 0.36), "of": ["warehouse", "truck_depot", "rail_station", "rail_warehouse", "rail_crane", "loco_shed"]},
	"services": {"name": "Services", "color": Color(0.60, 0.62, 0.62), "of": ["power_plant", "hq", "housing", "canteen", "design_bureau", "boiler_house", "substation", "repair_shop", "motor_pool", "open_store", "water_tower", "parking"]},
}

## What a section is called after the building that opens it.
const TITLES := {"foundry": "Casting", "machine_shop": "Machining", "engine_works": "Engines", "warehouse": "Stores", "truck_depot": "Dispatch", "rail_station": "Rail Yard"}

var list := {}              ## id -> {id, kind, name}
var _ref: WeakRef


func _init(s: RefCounted) -> void:
	_ref = weakref(s)


static func kind_of(def_id: String) -> String:
	def_id = Company.role_of(str(Defs.BUILDINGS[def_id].get("module_of", def_id)) if Defs.BUILDINGS.has(def_id) else def_id)
	for k: String in KINDS:
		if def_id in KINDS[k].of:
			return k
	return ""


static func color_of(sec: Dictionary) -> Color:
	return KINDS[sec.kind].color


func of(b: Building) -> Dictionary:
	return list.get(b.section, {})


func members(id: int) -> Array[Building]:
	var out: Array[Building] = []
	for b: Building in (_ref.get_ref() as Sim).buildings.values():
		if b.section == id:
			out.append(b)
	return out


static func gap(a: Building, b: Building) -> float:
	return a.edge(b.pos).distance_to(b.edge(a.pos))


## Finds the section a building belongs to by what it does and where it stands.
func enter(b: Building) -> void:
	var kind := kind_of(b.def_id)
	if kind == "":
		return
	var best := 0
	var low := NEAR
	for o: Building in (_ref.get_ref() as Sim).buildings.values():
		if o == b or not list.has(o.section):
			continue
		# a yard of raw materials belongs to the facility it stands beside
		if (list[o.section].kind == kind or (b.role == "raw_yard" and not list[o.section].kind in ["services", "logistics"])) and gap(b, o) < low:
			low = gap(b, o)
			best = o.section
	b.section = best if best else _open(kind, b.def_id)
	if best == 0 and not kind in ["services", "logistics"] and b.role != "raw_yard":
		for o: Building in (_ref.get_ref() as Sim).buildings.values():
			if o != b and o.role == "raw_yard" and list.has(o.section) and gap(b, o) < NEAR and members(o.section).all(func(x: Building) -> bool: return x.role == "raw_yard"):
				var was := o.section
				o.section = b.section
				_sweep(was)
	changed.emit()


func _open(kind: String, def_id := "") -> int:
	var id: int = (_ref.get_ref() as Sim)._new_id()
	var plain: String = TITLES.get(Company.role_of(def_id) if def_id != "" else "", KINDS[kind].name)
	var title := plain
	var n := 1
	while list.values().any(func(s: Dictionary) -> bool: return s.name == title):
		n += 1
		title = "%s %d" % [plain, n]
	list[id] = {"id": id, "kind": kind, "name": title}
	return id


## to: a section, or 0 for a new one.
func move(b: Building, to: int) -> void:
	var was := b.section
	b.section = to if list.has(to) else _open(kind_of(b.def_id), b.def_id)
	_sweep(was)
	changed.emit()


func rename(id: int, title: String) -> void:
	title = title.strip_edges().left(24)
	if title != "" and list.has(id):
		list[id].name = title
		changed.emit()


## A building is gone.
func leave(b: Building) -> void:
	_sweep(b.section)
	changed.emit()


func _sweep(id: int) -> void:
	if list.has(id) and members(id).is_empty():
		list.erase(id)


## Every building without a section gets one, after loading an old game.
func fill() -> void:
	for b: Building in (_ref.get_ref() as Sim).buildings.values():
		if not list.has(b.section):
			enter(b)


## The grounds of a section: one outline for every group of buildings that stand together.
func grounds(id: int) -> Array[PackedVector2Array]:
	var left := members(id)
	var out: Array[PackedVector2Array] = []
	while not left.is_empty():
		var group: Array[Building] = [left.pop_back()]
		var i := 0
		while i < group.size():
			for o: Building in left.duplicate():
				if gap(group[i], o) < NEAR:
					group.append(o)
					left.erase(o)
			i += 1
		var pts := PackedVector2Array()
		for b in group:
			pts.append_array(b.poly(7.0))
		out.append(Geometry2D.convex_hull(pts))
	return out
