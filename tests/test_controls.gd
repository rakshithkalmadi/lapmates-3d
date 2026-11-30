extends "res://tests/suite.gd"

const TouchControls = preload("res://ui/touch_controls.gd")

## A 780x330 phone and a 2400x1080 one, in the game's 720-high canvas.
const SCREENS := [Vector2(1702, 720), Vector2(1600, 720), Vector2(1280, 720)]


func pad(screen := Vector2(1600, 720)) -> TouchControls:
	var controls := TouchControls.new()
	controls.layout(screen)
	return controls


func test_controls_stay_on_screen_and_apart() -> Variant:
	for screen in SCREENS:
		var controls := pad(screen)
		var areas := [controls.left_area, controls.right_area,
			controls.brake_area, controls.lever_area, controls.nitro_area]
		for i in areas.size():
			check(Rect2(Vector2.ZERO, screen).encloses(areas[i]),
				"%s off a %s screen" % [areas[i], screen])
			check(minf(areas[i].size.x, areas[i].size.y) >= 105,
				"too small for a thumb")
			for j in range(i + 1, areas.size()):
				check(not areas[i].grow(8).intersects(areas[j]),
					"%d and %d crowd each other" % [i, j])
		controls.free()
	return true


func test_one_thumb_steers_while_the_other_sets_speed() -> Variant:
	var controls := pad()
	controls.press(1, controls.right_area.get_center())
	controls.press(2, Vector2(controls.lever_area.get_center().x,
		controls.lever_area.position.y + 1))
	var asked := controls.read()
	check(asked.right and not asked.left, "steering right")
	near(asked.throttle, 1, 0.001, "lever up")
	controls.drag(1, controls.left_area.get_center())
	asked = controls.read()
	check(asked.left and not asked.right, "slid to the left arrow")
	controls.release(1)
	asked = controls.read()
	check(not asked.left and not asked.right, "let go")
	near(asked.throttle, 1, 0.001, "the lever stays")
	controls.free()
	return true


func test_the_lever_holds_between_stop_and_full() -> Variant:
	var controls := pad()
	var area: Rect2 = controls.lever_area
	controls.press(1, area.get_center())
	near(controls.read().throttle, 0.5, 0.01, "half way")
	controls.drag(1, area.get_center() + Vector2(0, 999))
	near(controls.read().throttle, 0, 0.001, "never below stop")
	controls.drag(1, area.get_center() - Vector2(300, 999))
	near(controls.read().throttle, 1, 0.001, "never above full")
	controls.free()
	return true


func test_pausing_releases_fingers_but_not_the_lever() -> Variant:
	var controls := pad()
	controls.press(1, controls.left_area.get_center())
	controls.press(2, controls.brake_area.get_center())
	controls.press(3, controls.lever_area.get_center())
	check(controls.read().brake, "braking")
	controls.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var asked := controls.read()
	check(not asked.left and not asked.brake, "all released")
	near(asked.throttle, 0.5, 0.01, "speed kept")
	controls.reset()
	near(controls.read().throttle, 0, 0.001, "a new race starts still")
	controls.free()
	return true
