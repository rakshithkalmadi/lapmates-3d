extends Control
## Waiting for friends: who is in, and what the host has chosen.

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const Rules = preload("res://game/rules.gd")
const Profile = preload("res://game/profile.gd")
const Finder = preload("res://net/finder.gd")
const Packet = preload("res://net/packet.gd")
const Style = preload("res://ui/style.gd")
const Kit = preload("res://ui/kit.gd")

var app: Node
var _box: VBoxContainer
var _shown := []


func _ready() -> void:
	_box = Kit.page(self)
	_build()


func _process(delta: float) -> void:
	var session = app.session
	if session == null:
		return
	session.step(Car.Controls.new(false, false, false, 0), delta)
	if _state() != _shown:
		_build()


## Everything on show, so the page is rebuilt only when it changes.
func _state() -> Array:
	var session = app.session
	return [session.seat, session.roster(), session.setup.duplicate(),
		session.mid_race, session.can_start()]


func _build() -> void:
	var session = app.session
	_shown = _state()
	for old in _box.get_children():
		_box.remove_child(old)
		old.queue_free()
	Kit.label(_box, "HOST A RACE" if session.is_host else "JOIN A RACE", 44)
	var halves := Kit.row(_box, 22)
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := _half(halves)
	if session.seat >= 0:
		var roster: Array = session.roster()
		Kit.label(left, "PLAYERS %d/%d" % [roster.size(), Packet.MAX_PLAYERS], 28)
		for player: Array in roster:
			var line := Kit.row(left, 12)
			var dot := ColorRect.new()
			dot.color = Profile.PAINTS[player[1]][1]
			dot.custom_minimum_size = Vector2(28, 28)
			line.add_child(dot)
			var who := "P%d" % (player[0] + 1)
			if player[0] == session.seat:
				who = "YOU"
			Kit.label(line, who + ("  (HOST)" if player[0] == 0 else ""), 24)
	var right := _half(halves)
	if session.is_host:
		_host_side(right)
	else:
		var status := "Connecting…"
		if session.mid_race:
			status = "Race in progress. You will join the next one."
		elif session.seat >= 0:
			status = "Waiting for the host to start"
			var laps: int = session.setup.laps
			Kit.label(right, "%s · %d LAP%s" % [session.setup.track.to_upper(), laps,
				"" if laps == 1 else "S"], 32)
		Kit.label(right, status, 24, Style.MUTED)
	var bottom := Kit.row(_box, 12)
	Kit.button(bottom, "LEAVE", app.end_session)
	if session.is_host:
		var start := Kit.button(bottom, "START RACE", func(): session.start(),
			Style.RED, 30)
		start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		start.disabled = not session.can_start()


func _half(parent: Node) -> VBoxContainer:
	var panel := Kit.panel(parent)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return Kit.column(panel, 10)


func _host_side(box: VBoxContainer) -> void:
	var tracks := Kit.row(box, 8)
	for title: String in Track.NAMES:
		_pick(tracks, title, "track", title)
	var laps := Kit.row(box, 8)
	for count: int in Rules.LAP_CHOICES:
		_pick(laps, "%d LAP%s" % [count, "" if count == 1 else "S"], "laps", count)
	var note := Kit.label(box, "Friends on the same Wi-Fi or your hotspot choose"
		+ " Join a Race. If yours is not listed, they type:", 21, Style.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var found := Array(IP.get_local_addresses()).filter(Finder.is_private)
	var shown := "No Wi-Fi or hotspot address found"
	if not found.is_empty():
		shown = "   ".join(found)
	var addresses := Kit.label(box, shown, 28)
	addresses.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Kit.button(box, "REFRESH ADDRESS", _build, Style.PANEL, 20)
	if not app.session.can_start():
		Kit.label(box, "Waiting for players", 22, Style.MUTED)


func _pick(parent: Node, text: String, key: String, value: Variant) -> void:
	var made := Kit.choice(parent, text, app.session.setup[key] == value, func():
		app.session.setup[key] = value
		app.setup[key] = value, 19)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
