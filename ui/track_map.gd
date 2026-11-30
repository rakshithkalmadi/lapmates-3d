extends Control
## The circuit in small, with a dot for every car.

const Style = preload("res://ui/style.gd")
const SIZE := Vector2(280, 164)
const MARGIN := 12.0

var _line := PackedVector2Array()
## Where rule units land on the map: scaled, then moved.
var _scale := 1.0
var _origin := Vector2.ZERO
var _dots: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE


## `dots`: each a place in rule units, a colour and whether it is this player.
func show_cars(centre: PackedVector2Array, dots: Array) -> void:
	var area := Rect2(centre[0], Vector2.ZERO)
	for p in centre:
		area = area.expand(p)
	var room := SIZE - Vector2.ONE * 2 * MARGIN
	_scale = minf(room.x / area.size.x, room.y / area.size.y)
	_origin = SIZE / 2 - area.get_center() * _scale
	_line = PackedVector2Array()
	for p in centre:
		_line.append(_origin + p * _scale)
	if not _line.is_empty():
		_line.append(_line[0])
	_dots = dots
	queue_redraw()


func _draw() -> void:
	if _line.size() < 2:
		return
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(Style.PANEL, 0.55))
	draw_polyline(_line, Color.WHITE, 5, true)
	for dot in _dots:
		var at: Vector2 = _origin + dot.at * _scale
		if dot.player:
			draw_circle(at, 9, Color.BLACK)
		draw_circle(at, 6.5, dot.colour)
