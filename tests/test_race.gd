extends "res://tests/suite.gd"

const Car = preload("res://game/car.gd")
const Hud = preload("res://ui/hud.gd")


func open() -> Node:
	var race: Node = load("res://race/race.tscn").instantiate()
	tree.root.add_child(race)
	race.set_process(false)
	return race


func run(race: Node, seconds: float, input := Car.Controls.new()) -> void:
	for i in roundi(seconds * 60):
		race.tick(input, 1.0 / 60)


func finish_lap(race: Node) -> void:
	var me = race.state.player
	me.laps.next = 0
	me.car = Car.new(Vector2(890, 750), 0, 0)
	race.tick(Car.Controls.new(false, false, false, 0), 1.0 / 60)


func test_the_board_lists_every_driver_in_order() -> Variant:
	var race := open()
	run(race, 24, Car.Controls.new(false, false, false, 0))
	var rows: Array = race.hud.tower.rows
	check(rows.size() == 5, "five rows")
	check(rows[-1].code == "YOU" and rows[-1].player and rows[-1].position == 5,
		"parked player last: %s" % [rows[-1]])
	check(rows[0].gap == "LEADER", rows[0].gap)
	check(rows[1].gap.begins_with("+"), rows[1].gap)
	check(race.hud.tower.heading == "LAP 1/3", race.hud.tower.heading)
	race.free()
	return true


func test_speed_gear_and_revs_read_like_a_race_car() -> Variant:
	var still := Hud.telemetry_for(0.0)
	check(still.kmh == 0 and still.gear == 1 and still.revs == 0, "stopped")
	var top := Hud.telemetry_for(1.0)
	check(top.kmh == 320 and top.gear == 8, "flat out %s" % [top])
	var last := 1
	for step in 101:
		var now := Hud.telemetry_for(step / 100.0)
		check(now.gear >= last and now.gear <= 8, "gears only go up")
		check(now.revs >= 0 and now.revs <= 1, "revs %f" % now.revs)
		last = now.gear
	var race := open()
	run(race, 6)
	check(race.hud.telemetry.kmh > 0 and race.hud.telemetry.throttle == 1.0,
		"live")
	race.free()
	return true


func test_lap_times_show_current_last_and_best() -> Variant:
	var race := open()
	run(race, 6)
	check(race.hud.current.text.begins_with("0:0"), race.hud.current.text)
	check(race.hud.last.text.ends_with("—"), "no lap yet")
	finish_lap(race)
	check(race.hud.last.text.contains("0:01") and race.hud.best.text.contains("0:01"),
		race.hud.last.text + " / " + race.hud.best.text)
	check(race.hud.tower.heading == "LAP 2/3", race.hud.tower.heading)
	race.free()
	return true


func test_the_flag_shows_the_finishing_place() -> Variant:
	var race := open()
	run(race, 5)
	for lap in 3:
		finish_lap(race)
	check(race.state.player.finish_time > 0, "finished")
	race.restart()
	check(race.state.player.laps.lap == 0 and race.state.countdown > 4,
		"fresh race")
	race.free()
	return true


func test_the_start_lights_follow_the_countdown() -> Variant:
	var race := open()
	run(race, 2.2)
	check(race.circuit.lights_shown() == race.state.lights()
		and race.circuit.lights_shown() == 3, "gantry")
	check(race.hud.lamps.lit == 3 and race.hud.lamps.visible, "on screen")
	run(race, 3)
	check(race.hud.lamps.lit == 0 and not race.hud.lamps.visible, "gone")
	race.free()
	return true


func test_low_graphics_drops_shadows_and_pixels() -> Variant:
	var race := open()
	check(race.sun.shadow_enabled, "shadows to start")
	race.hud.graphics.pressed.emit()
	check(not race.sun.shadow_enabled, "no shadows")
	check(race.get_viewport().scaling_3d_scale < 0.9, "fewer pixels")
	check(race.hud.graphics.text.contains("LOW"), race.hud.graphics.text)
	race.hud.graphics.pressed.emit()
	check(race.sun.shadow_enabled and race.get_viewport().scaling_3d_scale == 1.0,
		"back")
	race.free()
	return true


func test_the_camera_button_changes_view() -> Variant:
	var race := open()
	for view in ["ONBOARD", "HIGH", "MAP", "CHASE"]:
		race.hud.view.pressed.emit()
		check(race.camera.view_name() == view, race.camera.view_name())
		check(race.hud.view.text.contains(view), race.hud.view.text)
		check(race.hud.map.visible == (view != "MAP"), "small map %s" % view)
		check(race.hud.telemetry.visible == (view != "MAP"), "dials %s" % view)
		check(race.world.environment.fog_enabled == (view != "MAP"),
			"haze %s" % view)
	race.free()
	return true


func test_a_new_race_starts_with_the_lever_down() -> Variant:
	var race := open()
	race.touch.press(1, race.touch.lever_area.get_center())
	race.restart()
	near(race.touch.read().throttle, 0, 0.001, "lever")
	race.free()
	return true


func test_the_display_fits_and_keeps_clear_of_the_controls() -> Variant:
	var race := open()
	var was: Vector2i = tree.root.content_scale_size
	for width in [1280, 1560, 1700]:
		tree.root.content_scale_size = Vector2i(width, 720)
		tree.root.size = Vector2i(width, 720)
		# Containers settle on the frames after their contents change.
		for frame in 3:
			await tree.process_frame
		run(race, 1)
		for frame in 2:
			await tree.process_frame
		var screen: Rect2 = race.get_viewport().get_visible_rect()
		check(race.touch.size == screen.size, "controls cover %s" % race.touch.size)
		var panels: Array = race.hud.panels()
		var controls := [race.touch.left_area, race.touch.right_area,
			race.touch.brake_area, race.touch.lever_area]
		for i in panels.size():
			var panel: Rect2 = panels[i].get_global_rect()
			check(screen.encloses(panel), "%s off a %s screen: %s"
				% [panels[i].name, screen.size, panel])
			for control: Rect2 in controls:
				check(not panel.intersects(control), "%s over a control at %d"
					% [panels[i].name, width])
			for j in range(i + 1, panels.size()):
				check(not panel.intersects(panels[j].get_global_rect()),
					"%s over %s at %d" % [panels[i].name, panels[j].name, width])
	tree.root.content_scale_size = was
	race.free()
	return true


func test_you_start_at_the_back_with_a_clear_view() -> Variant:
	var race := open()
	var me = race.state.player
	for entry in race.state.entries:
		check(entry == me or entry.car.pos.x > me.car.pos.x, "%s ahead" % entry.code)
	race.free()
	return true


func test_a_car_in_front_of_the_camera_is_not_drawn_over_the_view() -> Variant:
	var race := open()
	run(race, 5)
	var me = race.state.player
	var rival = race.state.entries[1]
	var still := Car.Controls.new(false, false, false, 0)
	rival.driver = null
	for case in [[-60.0, false], [-250.0, true], [60.0, true]]:
		me.car = Car.new(Vector2(900, 750), 0, 0)
		rival.car = Car.new(me.car.pos + Vector2(case[0], 0), 0, 0)
		race.camera.restart()
		race.tick(still, 0.0)
		check(race.models[rival.code].visible == case[1],
			"rival at %f visible: %s" % [case[0], case[1]])
		check(race.models.YOU.visible, "own car always drawn")
	race.free()
	return true
