extends Control
## The race display, laid out like a television broadcast: the order down the
## left, lap times top right, the car's instruments at the bottom.

signal pause_asked
signal graphics_asked
signal view_asked

const Tower = preload("res://ui/timing_tower.gd")
const Telemetry = preload("res://ui/telemetry.gd")
const Lamps = preload("res://ui/start_lamps.gd")
const TrackMap = preload("res://ui/track_map.gd")
const Style = preload("res://ui/style.gd")

## The speed shown at the rules' top speed. For show: it changes no driving.
const SHOWN_TOP := 320.0
## Where each gear ends, as a share of top speed.
const GEARS := [0.0, 0.14, 0.26, 0.38, 0.50, 0.62, 0.74, 0.86, 1.0]

var tower: Tower
var telemetry: Telemetry
var lamps: Lamps
var map: TrackMap
var current: Label
var last: Label
var best: Label
var health: Label
var banner: Label
var hint: Label
var _banner_left := 0.0
var view: Button
var graphics: Button
var pause_button: Button
var _times: PanelContainer
var _buttons: HBoxContainer


## What the instruments read at `share` of top speed.
static func telemetry_for(share: float) -> Dictionary:
	var at := clampf(share, 0, 1)
	var gear := 1
	while gear < 8 and at >= GEARS[gear]:
		gear += 1
	return {"kmh": roundi(at * SHOWN_TOP), "gear": gear,
		"revs": clampf(inverse_lerp(GEARS[gear - 1], GEARS[gear], at), 0, 1)}


## 62.345 -> "1:02.345"
static func clock(seconds: float) -> String:
	var ms := roundi(seconds * 1000)
	return "%d:%06.3f" % [ms / 60000, (ms % 60000) / 1000.0]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tower = Tower.new()
	tower.name = "Tower"
	tower.position = Vector2(24, 20)
	add_child(tower)
	map = TrackMap.new()
	map.name = "Map"
	map.position = Vector2(24, 296)
	add_child(map)
	_times = PanelContainer.new()
	_times.name = "Times"
	_times.add_theme_stylebox_override("panel", Style.panel())
	add_child(_times)
	_pin_right(_times, 20)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.custom_minimum_size.x = 270
	_times.add_child(column)
	current = _label(column, 44, Color.WHITE)
	last = _label(column, 25, Style.MUTED)
	best = _label(column, 25, Style.PURPLE)
	health = _label(column, 22, Style.GREEN)
	for label: Label in [current, last, best, health]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_buttons = HBoxContainer.new()
	_buttons.name = "Buttons"
	_buttons.add_theme_constant_override("separation", 8)
	add_child(_buttons)
	_buttons.anchor_left = 0.5
	_buttons.anchor_right = 0.5
	_buttons.offset_top = 20
	_buttons.grow_horizontal = Control.GROW_DIRECTION_BOTH
	view = _button("CAM: CHASE", view_asked)
	graphics = _button("GFX: HIGH", graphics_asked)
	pause_button = _button("PAUSE", pause_asked)
	lamps = Lamps.new()
	lamps.name = "Lamps"
	add_child(lamps)
	_centre(lamps, 108, Lamps.SIZE)
	telemetry = Telemetry.new()
	telemetry.name = "Telemetry"
	add_child(telemetry)
	telemetry.anchor_left = 0.5
	telemetry.anchor_right = 0.5
	telemetry.anchor_top = 1
	telemetry.anchor_bottom = 1
	telemetry.offset_left = -Telemetry.SIZE.x / 2
	telemetry.offset_right = Telemetry.SIZE.x / 2
	telemetry.offset_top = -Telemetry.SIZE.y - 18
	telemetry.offset_bottom = -18
	banner = _headline(190, 56, Color(1, 0.82, 0.15))
	hint = _headline(250, 34, Color.WHITE)
	hint.text = "SLIDE THE LEVER UP TO GO"
	hint.visible = false


func _headline(top: float, size_px: int, colour: Color) -> Label:
	var label := _label(self, size_px, colour)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 12)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.offset_bottom = top + size_px * 1.5
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


## Shows `text` across the screen for a moment.
func announce(text: String) -> void:
	banner.text = text
	banner.visible = true
	_banner_left = 2.0


func update(dt: float) -> void:
	_banner_left -= dt
	if _banner_left <= 0:
		banner.visible = false


func show_health(value: int) -> void:
	health.text = "CAR %d%%" % value
	health.add_theme_color_override("font_color",
		Style.RED if value <= 40 else Style.GREEN)


## The boxes that must stay on screen, apart from each other and the controls.
func panels() -> Array[Control]:
	return [tower, map, _times, _buttons, telemetry]


func _pin_right(box: Control, top: float) -> void:
	box.anchor_left = 1
	box.anchor_right = 1
	box.offset_left = -24
	box.offset_right = -24
	box.offset_top = top
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN


func _centre(box: Control, top: float, of: Vector2) -> void:
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.offset_left = -of.x / 2
	box.offset_right = of.x / 2
	box.offset_top = top
	box.offset_bottom = top + of.y


func _label(parent: Node, size_px: int, colour: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", Style.bold())
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label


func _button(text: String, asks: Signal) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 64)
	button.add_theme_font_override("font", Style.bold())
	button.add_theme_font_size_override("font_size", 21)
	var box := Style.panel()
	box.content_margin_left = 16
	box.content_margin_right = 16
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, box)
	button.pressed.connect(func(): asks.emit())
	_buttons.add_child(button)
	return button
