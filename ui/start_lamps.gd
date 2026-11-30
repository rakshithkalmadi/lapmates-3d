extends Control
## The five start lights on screen; the race starts when they all go out.

const SIZE := Vector2(390, 120)

var lit := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func light(count: int, counting: bool) -> void:
	lit = count
	visible = counting
	queue_redraw()


func _draw() -> void:
	for column in 5:
		var x := 6.0 + column * 78
		draw_rect(Rect2(x, 0, 66, SIZE.y), Color(0.02, 0.02, 0.025, 0.94))
		for row in 2:
			var at := Vector2(x + 33, 33 + row * 54)
			draw_circle(at, 23, Color(1.0, 0.05, 0.02) if column < lit
				else Color(0.17, 0.03, 0.03))
