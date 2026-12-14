class_name PeoplePanel
extends SidePanel
## Workers: one number to hire, one wage, one overtime switch, and a clear list of what morale depends on.


func _init() -> void:
	title = "Workers"


func _build() -> void:
	var big := UiKit.label("", 34, UiKit.INK, true, 600)
	var sub := UiKit.para("", 14)
	var minus := UiKit.button("5", func() -> void: sim.fire(5), "", "minus", "Let 5 workers go")
	var plus := UiKit.button("5", func() -> void: _hire(5), "", "plus", "Hire 5 workers, %s each" % Defs.money(Defs.HIRE_COST))
	var fill := UiKit.button("", func() -> void: _hire(sim.jobs() - sim.workforce), "Primary", "workers")
	add(UiKit.row([big, UiKit.spacer(), minus, plus]))
	add(sub)
	add(fill)
	live.append(func() -> void:
		var need := sim.jobs() - sim.workforce
		big.text = "%d workers" % sim.workforce
		var homes := "%d beds" % sim.beds()
		if need > 0:
			sub.text = "%d more needed to fill every job. %s." % [need, homes]
		elif need < 0:
			sub.text = "%d have no job to do. %s." % [-need, homes]
		else:
			sub.text = "Every job is filled. %s." % homes
		sub.add_theme_color_override("font_color", UiKit.WARN if need > 0 else UiKit.INK2)
		var can := mini(need, sim.beds() - sim.workforce)
		fill.visible = need > 0
		fill.disabled = can <= 0 or sim.money < Defs.HIRE_COST
		fill.text = "Hire %d for %s" % [can, Defs.money(can * Defs.HIRE_COST)] if can > 0 else "No beds left. Build Worker Housing"
		plus.disabled = sim.beds() <= sim.workforce
		minus.disabled = sim.workforce <= 0)
	section("Pay")
	var opts := []
	for w: Array in Defs.WAGES:
		opts.append([w[0], "", "$%d a day for each worker" % w[1]])
	add(UiKit.segmented(opts, sim.wage, func(i: int) -> void: sim.wage = i))
	add(UiKit.toggle("Overtime: 20% more output, 30% more pay", sim.overtime, func(v: bool) -> void: sim.overtime = v))
	stat("Wages per day", func() -> String:
		return Defs.money(sim.workforce * float(Defs.WAGES[sim.wage][1]) * (1.3 if sim.overtime else 1.0)), "money")
	section("Morale")
	var bar := UiKit.bar(0, 10)
	add(bar)
	stat("Now", func() -> String: return "%d%%" % roundi(sim.morale), "morale")
	var parts := UiKit.col([], 4)
	add(UiKit.panel(parts, "Well"))
	live.append(func() -> void:
		bar.value = sim.morale / 100.0
		UiKit.bar_color(bar, UiKit.GOOD if sim.morale >= 55 else (Color("c98a12") if sim.morale >= 35 else UiKit.BAD))
		UiKit.clear(parts)
		for p: Array in sim.morale_parts():
			var v := roundi(p[1])
			if v != 0 or p[0] == "Canteen":
				parts.add_child(UiKit.stat_row(p[0], "%+d" % v if p[0] != "Base" else str(v), UiKit.INK if v >= 0 else UiKit.BAD))
		parts.add_child(UiKit.stat_row("Moving towards", "%d%%" % roundi(sim.morale_target()), UiKit.ACCENT)))
	stat("Effect on output", func() -> String: return "%d%%" % roundi(sim.productivity() * 100))
	section("Who comes first")
	add(UiKit.para("When there are not enough people, high priority buildings are staffed first. Set the priority on each building.", 14))


func _hire(n: int) -> void:
	if sim.hire(n) > 0:
		Sfx.play("place", 0.4)
	else:
		Sfx.play("error", 0.5)
