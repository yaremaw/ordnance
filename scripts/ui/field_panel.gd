class_name FieldPanel
extends SidePanel
## Choose who you are on the ground, where you start and what stands ready.

static var start := "soldier"
static var place := ""
static var along := ["tank"]


func _init() -> void:
	title = "Field test"


func _open(v: String) -> bool:
	return v == "soldier" or v == "truck" or sim.unlock(v)


func _build() -> void:
	if place == "" or sim.zones.is_empty():
		place = "range" if not sim.zones.is_empty() else "gate"
	if not _open(start):
		start = "soldier"
	body.add_child(UiKit.para("Try your products yourself. The factory keeps working meanwhile."))
	body.add_child(UiKit.label("Play as", 14, UiKit.INK2))
	var list := UiKit.col([], 6)
	list.add_child(_choice("soldier", "Rifleman", "Rifle and hand grenades", "trooper"))
	for v: String in FieldMode.VEHICLES:
		list.add_child(_choice(v, Rover.TYPES[v].name, Rover.TYPES[v].gun.get("name", "Unarmed"), v))
	body.add_child(list)
	body.add_child(UiKit.label("Start at", 14, UiKit.INK2))
	var spots := UiKit.segmented([["Proving ground"], ["Headquarters"]], 0 if place == "range" else 1, func(i: int) -> void:
		if i == 0 and sim.zones.is_empty():
			hud.toast("Mark out a proving ground first")
		else:
			place = "range" if i == 0 else "gate"
		rebuild())
	body.add_child(spots)
	if start == "soldier":
		body.add_child(UiKit.label("Waiting nearby", 14, UiKit.INK2))
		var any := UiKit.col([], 0)
		for v: String in FieldMode.VEHICLES:
			if _open(v):
				any.add_child(UiKit.toggle(Rover.TYPES[v].name, v in along, func(on: bool) -> void:
					along.erase(v)
					if on:
						along.append(v)))
		body.add_child(any)
	body.add_child(UiKit.button("Go to the field", func() -> void:
		hud.start_field(start, place, along.filter(_open) if start == "soldier" else []), "Primary", "soldier"))
	if not sim.sandbox:
		body.add_child(UiKit.para("Hits on targets bring a little research, up to %d points a day." % int(FieldMode.DAILY_RESEARCH), 14))


func _choice(id: String, name_: String, what: String, pic: String) -> Control:
	var open := _open(id)
	var t := UiKit.col([UiKit.label(name_, 16, UiKit.INK if open else UiKit.INK3, false, 600), UiKit.label(what if open else "Not unlocked yet", 13, UiKit.INK2)], 0)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r := UiKit.row([UiKit.image(Defs.thumb(pic), 44, Color.WHITE if open else Color(0.2, 0.25, 0.3, 0.35)), t], 10)
	if start == id:
		r.add_child(UiKit.icon("check", 20, UiKit.ACCENT))
	var c := UiKit.card(r, func() -> void:
		start = id
		rebuild(), "", 8)
	c.get_meta("btn").disabled = not open
	return c
