extends Control
## Steering arrows, brake, nitro and speed lever, for several fingers at once. Arrow
## keys work too, on a PC.

const Car = preload("res://game/car.gd")

const BUTTON := 150.0
const EDGE := 30.0
const GAP := 40.0
const LEVER := Vector2(112, 390)
const KNOB := 44.0

var left_area := Rect2()
var right_area := Rect2()
var brake_area := Rect2()
var lever_area := Rect2()
var nitro_area := Rect2()
## The nitro tank, 0 to 1, and whether it holds enough to fire.
var charge := 0.0
var ready_to_boost := false

## For each finger on the arrows, whether it is on the right one.
var _steering := {}
var _braking := {}
var _boosting := {}
var _lever_finger := -1
var _throttle := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(func(): layout(size))
	layout(size)


func layout(screen: Vector2) -> void:
	var low := screen.y - EDGE - BUTTON
	left_area = Rect2(EDGE, low, BUTTON, BUTTON)
	right_area = Rect2(EDGE + BUTTON + GAP, low, BUTTON, BUTTON)
	lever_area = Rect2(screen - Vector2(EDGE, EDGE) - LEVER, LEVER)
	brake_area = Rect2(lever_area.position.x - GAP - BUTTON, low, BUTTON, BUTTON)
	nitro_area = Rect2(brake_area.position + Vector2(15, -140), Vector2(120, 120))
	queue_redraw()


func press(finger: int, at: Vector2) -> void:
	if left_area.merge(right_area).grow(EDGE).has_point(at):
		_steering[finger] = _on_the_right(at)
	elif nitro_area.grow(8).has_point(at):
		_boosting[finger] = true
	elif brake_area.grow(8).has_point(at):
		_braking[finger] = true
	elif lever_area.grow(GAP / 2).has_point(at):
		_lever_finger = finger
		_set_lever(at)
	queue_redraw()


func drag(finger: int, at: Vector2) -> void:
	# A thumb can slide from one arrow to the other, or off the lever's side.
	if _steering.has(finger):
		_steering[finger] = _on_the_right(at)
	elif finger == _lever_finger:
		_set_lever(at)
	queue_redraw()


func release(finger: int) -> void:
	_steering.erase(finger)
	_braking.erase(finger)
	_boosting.erase(finger)
	if finger == _lever_finger:
		_lever_finger = -1
	queue_redraw()


## Every finger lifted; the lever stays where it was left.
func release_all() -> void:
	_steering.clear()
	_braking.clear()
	_boosting.clear()
	_lever_finger = -1
	queue_redraw()


## For a new race.
func reset() -> void:
	release_all()
	_throttle = 0.0


func read() -> Car.Controls:
	var throttle := _throttle
	if Input.is_key_pressed(KEY_UP):
		throttle = 1.0
	return Car.Controls.new(
		_steering.values().has(false) or Input.is_key_pressed(KEY_LEFT),
		_steering.values().has(true) or Input.is_key_pressed(KEY_RIGHT),
		not _braking.is_empty() or Input.is_key_pressed(KEY_DOWN),
		throttle, not _boosting.is_empty() or Input.is_key_pressed(KEY_SPACE))


func _on_the_right(at: Vector2) -> bool:
	return at.x > (left_area.end.x + right_area.position.x) / 2


func _set_lever(at: Vector2) -> void:
	var travel := lever_area.size.y - 2 * KNOB
	_throttle = clampf((lever_area.end.y - KNOB - at.y) / travel, 0, 1)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			press(event.index, event.position)
		else:
			release(event.index)
	elif event is InputEventScreenDrag:
		drag(event.index, event.position)


func _notification(what: int) -> void:
	# A finger lifted while the app is away is never reported.
	if what == NOTIFICATION_APPLICATION_PAUSED \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()


func _draw() -> void:
	var asked := read()
	_button(left_area, asked.left, [Vector2(30, 0), Vector2(-26, -34),
		Vector2(-26, 34)], true)
	_button(right_area, asked.right, [Vector2(30, 0), Vector2(-26, -34),
		Vector2(-26, 34)], false)
	_button(brake_area, asked.brake, [Vector2(-28, -28), Vector2(28, -28),
		Vector2(28, 28), Vector2(-28, 28)], false)
	# Nitro: a bolt inside a ring that fills as the tank does.
	var heart := nitro_area.get_center()
	var shade := 1.0 if ready_to_boost else 0.45
	draw_circle(heart, 58, Color(0.05, 0.055, 0.07, 0.8 if asked.nitro else 0.45))
	draw_arc(heart, 54, 0, TAU, 48, Color(1, 1, 1, 0.2), 8, true)
	if charge > 0:
		draw_arc(heart, 54, -PI / 2, -PI / 2 + TAU * charge, 48,
			Color(0.2, 0.75, 1.0, shade), 8, true)
	var bolt := PackedVector2Array()
	for p: Vector2 in [Vector2(6, -34), Vector2(-18, 6), Vector2(-2, 6),
			Vector2(-8, 34), Vector2(18, -8), Vector2(2, -8)]:
		bolt.append(heart + p)
	draw_colored_polygon(bolt, Color(1, 1, 1, shade))
	# The lever: a track, filled up to the speed asked for, and its knob.
	var middle := lever_area.get_center().x
	var bottom := lever_area.end.y - KNOB
	var top := lever_area.position.y + KNOB
	var knob := Vector2(middle, lerpf(bottom, top, _throttle))
	draw_style_box(_frame(Color(0.05, 0.055, 0.07, 0.55), Color(1, 1, 1, 0.45), 56),
		lever_area)
	draw_line(Vector2(middle, bottom), Vector2(middle, top),
		Color(1, 1, 1, 0.18), 18)
	draw_line(Vector2(middle, bottom), knob, Color(0.15, 0.85, 0.35), 18)
	draw_circle(knob, KNOB - 8, Color.WHITE)


func _button(area: Rect2, held: bool, shape: Array, mirrored: bool) -> void:
	var edge := Color(0.88, 0.05, 0.05) if held else Color(1, 1, 1, 0.45)
	draw_style_box(_frame(Color(0.05, 0.055, 0.07, 0.8 if held else 0.45), edge,
		75), area)
	var points := PackedVector2Array()
	for p: Vector2 in shape:
		points.append(area.get_center() + (Vector2(-p.x, p.y) if mirrored else p))
	draw_colored_polygon(points, Color.WHITE)


func _frame(fill: Color, edge: Color, corner: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(4)
	box.set_corner_radius_all(corner)
	return box
