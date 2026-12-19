extends SceneTree
## The ready-made factory gets the Site Office and the Log House at its entrance, beside the road in from the gate
## (user, 2026-12-19). godot --headless --path . -s tests/entrance.gd -- FROM TO


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var s := Sim.new()
	s.from_dict(FileAccess.open(a[0], FileAccess.READ).get_var())
	var road: PackedVector2Array = Sim.start_road()
	var office := s.first_of("site_office")
	if office == null:
		office = put(s, "site_office", road, Geo.length(road) - 14.0, null)
	print("site_office at ", office.pos.round())
	var house := s.first_of("log_house")
	if house == null:
		house = put(s, "log_house", road, Geo.length(road) - 40.0, office)
	print("log_house at ", house.pos.round() if house else "nowhere")
	FileAccess.open(a[1], FileAccess.WRITE).store_var(s.to_dict())
	quit()


## Beside the road, as near the given distance along it as there is room; across the road from the office if there is one.
func put(s: Sim, id: String, road: PackedVector2Array, u: float, near: Building) -> Building:
	var sides := [1.0, -1.0]
	if near:
		var t := Way.dir(road, u)
		var side := signf(t.cross(near.pos - Way.at(road, u)))
		sides = [-side, side] if side != 0.0 else sides
	var deep: float = Defs.BUILDINGS[id].size.y * 0.5 + 8.0
	for off: float in [0.0, -6.0, 6.0, -12.0, 12.0, -18.0, 18.0, -26.0, 26.0, -34.0, -44.0, -54.0]:
		for sd: float in sides:
			var q := clampf(u + off, 6.0, Geo.length(road) - 4.0)
			var t := Way.dir(road, q)
			var spot := s.beside_road(id, Way.at(road, q) + Vector2(-t.y, t.x) * sd * deep)
			if spot.size() and s.check_place(id, spot[0], spot[1]) == "":
				return s.build(id, spot[0], spot[1])
	print("no place for ", id)
	return null
