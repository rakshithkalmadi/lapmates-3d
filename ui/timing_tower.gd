extends Control
## The running order: place, team colour, driver and gap to the leader.

const Style = preload("res://ui/style.gd")
const WIDTH := 280.0
const HEAD := 46.0
const ROW := 42.0

var heading := ""
## Each: position, code, colour, gap (text) and player (true for this car).
var rows: Array = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(WIDTH, HEAD + 5 * ROW)


func show_order(lap_text: String, order: Array) -> void:
	heading = lap_text
	rows = order
	size.y = HEAD + order.size() * ROW
	queue_redraw()


func _draw() -> void:
	var font := Style.bold()
	draw_rect(Rect2(0, 0, WIDTH, HEAD), Style.PANEL)
	draw_rect(Rect2(0, 0, WIDTH, 5), Style.RED)
	draw_string(font, Vector2(0, 35), heading, HORIZONTAL_ALIGNMENT_CENTER,
		WIDTH, 28)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var top := HEAD + i * ROW
		var mine: bool = row.player
		draw_rect(Rect2(0, top + 1, WIDTH, ROW - 2),
			Color(0.93, 0.93, 0.95, 0.95) if mine else Style.PANEL)
		draw_rect(Rect2(6, top + 7, 34, ROW - 14), Color.WHITE
			if not mine else Style.PANEL)
		draw_string(font, Vector2(6, top + 29), str(row.position),
			HORIZONTAL_ALIGNMENT_CENTER, 34, 22,
			Color.BLACK if not mine else Color.WHITE)
		draw_rect(Rect2(50, top + 9, 6, ROW - 18), row.colour)
		var ink := Color.BLACK if mine else Color.WHITE
		draw_string(font, Vector2(66, top + 29), row.code,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 24, ink)
		draw_string(font, Vector2(140, top + 29), row.gap,
			HORIZONTAL_ALIGNMENT_RIGHT, WIDTH - 152, 21,
			Color.BLACK if mine else Style.MUTED)
