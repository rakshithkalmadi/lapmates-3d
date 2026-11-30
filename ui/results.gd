extends RefCounted
## The classification shown when this player's race is over.

const RaceState = preload("res://game/race_state.gd")
const Style = preload("res://ui/style.gd")
const Kit = preload("res://ui/kit.gd")
const Hud = preload("res://ui/hud.gd")


static func ordinal(place: int) -> String:
	return str(place) + (["st", "nd", "rd"][place - 1] if place <= 3 else "th")


static func result(entry: RaceState.Entry) -> String:
	if entry.finish_time >= 0:
		return Hud.clock(entry.finish_time)
	return "BROKEN DOWN" if entry.broken else "RACING…"


## `choices` are [text, what it does] pairs for the buttons. Returns the dialog,
## and in meta "rows" the labels to keep up to date as others finish.
static func open(over: Node, state: RaceState, records: Dictionary,
		choices: Array) -> VBoxContainer:
	var me := state.player
	var place := state.standings().find(me) + 1
	var title := "Your car broke down" if me.broken \
		else "You win!" if place == 1 else "You finished %s" % ordinal(place)
	var box := Kit.dialog(over, title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 40)
	box.add_child(grid)
	var rows: Array = []
	for i in state.entries.size():
		var where := Kit.label(grid, ordinal(i + 1), 24, Style.MUTED)
		var who := Kit.label(grid, "", 24)
		var how := Kit.label(grid, "", 24)
		how.custom_minimum_size.x = 190
		how.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rows.append([where, who, how])
	box.set_meta("rows", rows)
	update(box, state)
	var earned := "+%d COINS" % me.coins
	if records.get("race", false) and records.get("lap", false):
		earned += "    New record: race and lap!"
	elif records.get("race", false):
		earned += "    New record: best race!"
	elif records.get("lap", false):
		earned += "    New record: best lap!"
	Kit.label(box, earned, 24, Color(1, 0.78, 0.15)).horizontal_alignment = \
		HORIZONTAL_ALIGNMENT_CENTER
	var line := Kit.row(box, 10)
	for choice in choices:
		var made := Kit.button(line, choice[0], choice[1],
			Style.RED if choice == choices[0] else Style.PANEL)
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return box


static func update(box: VBoxContainer, state: RaceState) -> void:
	var order := state.standings()
	var rows: Array = box.get_meta("rows")
	for i in rows.size():
		var there := i < order.size()  # a friend may have left since
		rows[i][0].visible = there
		rows[i][1].text = order[i].code if there else ""
		rows[i][2].text = result(order[i]) if there else ""
