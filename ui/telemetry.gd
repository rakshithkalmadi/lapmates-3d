extends Control
## The car's instruments: shift lights, gear, speed, throttle and brake.

const Style = preload("res://ui/style.gd")
const SIZE := Vector2(400, 120)
const SHIFT_LIGHTS := 15

var kmh := 0
var gear := 1
var revs := 0.0
var throttle := 0.0
var brake := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE


func read(values: Dictionary, pedal: float, braking: bool) -> void:
	kmh = values.kmh
	gear = values.gear
	revs = values.revs
	throttle = pedal
	brake = braking
	queue_redraw()


func _draw() -> void:
	var font := Style.bold()
	draw_style_box(Style.panel(), Rect2(Vector2.ZERO, SIZE))
	# Shift lights fill green, then red, then blue as the revs climb.
	for i in SHIFT_LIGHTS:
		var lit := revs * SHIFT_LIGHTS > i
		var colour := Style.GREEN if i < 5 			else Style.RED if i < 10 else Color(0.2, 0.5, 1.0)
		draw_circle(Vector2(46 + i * 22.0, 21), 7,
			colour if lit else Color(1, 1, 1, 0.12))
	draw_string(font, Vector2(135, 103), str(gear),
		HORIZONTAL_ALIGNMENT_CENTER, 130, 74)
	draw_string(font, Vector2(14, 82), str(kmh),
		HORIZONTAL_ALIGNMENT_RIGHT, 120, 48)
	draw_string(font, Vector2(14, 105), "KM/H",
		HORIZONTAL_ALIGNMENT_RIGHT, 120, 18, Style.MUTED)
	# Pedals: throttle and brake as upright bars.
	for bar in [[294.0, throttle, Style.GREEN, "THR"],
			[344.0, 1.0 if brake else 0.0, Style.RED, "BRK"]]:
		draw_rect(Rect2(bar[0], 36, 30, 60), Color(1, 1, 1, 0.1))
		var high: float = 60 * bar[1]
		draw_rect(Rect2(bar[0], 96 - high, 30, high), bar[2])
		draw_string(font, Vector2(bar[0] - 10, 113), bar[3],
			HORIZONTAL_ALIGNMENT_CENTER, 50, 15, Style.MUTED)
