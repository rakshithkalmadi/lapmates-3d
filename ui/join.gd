extends Control
## Lists the races found nearby, or takes a host's address.

const Finder = preload("res://net/finder.gd")
const Packet = preload("res://net/packet.gd")
const Style = preload("res://ui/style.gd")
const Kit = preload("res://ui/kit.gd")

var app: Node
var finder: Finder
var address: LineEdit
var _found: VBoxContainer
var _wrong: Label
var _shown: Variant


func _ready() -> void:
	finder = Finder.new(app.port)
	var box := Kit.page(self)
	Kit.label(box, "JOIN A RACE", 44)
	var halves := Kit.row(box, 22)
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := Kit.panel(halves)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_found = Kit.column(left, 10)
	var right := Kit.panel(halves)
	var typed := Kit.column(right, 10)
	Kit.label(typed, "Not listed? Type the host's address:", 21, Style.MUTED)
	address = LineEdit.new()
	address.placeholder_text = "192.168.43.1"
	address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
	address.custom_minimum_size = Vector2(420, 64)
	address.add_theme_font_size_override("font_size", 28)
	address.text_submitted.connect(func(_text): _connect())
	typed.add_child(address)
	Kit.button(typed, "CONNECT", _connect, Style.RED)
	_wrong = Kit.label(typed, "", 19, Color(1, 0.5, 0.4))
	Kit.button(box, "BACK", app.show_menu)
	_list()


func _exit_tree() -> void:
	finder.close()


func _process(delta: float) -> void:
	finder.step(delta)
	if finder.races != _shown:
		_list()


func _list() -> void:
	_shown = finder.races.duplicate(true)
	for old in _found.get_children():
		_found.remove_child(old)
		old.queue_free()
	if finder.races.is_empty():
		var note := Kit.label(_found, "Looking for races…\nThe host chooses Host a"
			+ " Race on the same Wi-Fi or hotspot.", 24, Style.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for race: Dictionary in finder.races.slice(0, 4):
		var full: bool = race.players >= Packet.MAX_PLAYERS
		var count := "FULL" if full \
			else "%d of %d players" % [race.players, Packet.MAX_PLAYERS]
		var made := Kit.button(_found, "RACE AT %s   %s" % [race.address, count],
			app.join_race.bind(race.address))
		made.disabled = full


func _connect() -> void:
	if Finder.is_address(address.text):
		app.join_race(address.text.strip_edges())
	else:
		_wrong.text = "Enter the address on the host phone, like 192.168.43.1"
