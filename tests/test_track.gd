extends "res://tests/suite.gd"

const Track = preload("res://game/track.gd")
const LapCounter = preload("res://game/lap_counter.gd")


func oval() -> Track:
	return Track.from_file("res://data/tracks/oval.tscn")


func test_the_oval_loads() -> Variant:
	var track := oval()
	check(track.title == "Oval", "title " + track.title)
	check(track.waypoints.size() == 8, "waypoints")
	check(track.checkpoints.size() == 4, "gates")
	return true


func test_road_and_outside() -> Variant:
	var track := oval()
	check(track.on_road(Vector2(800, 750)), "start straight is road")
	check(not track.on_road(Vector2(800, 0)), "infield is not")
	check(track.on_road(Vector2(800, 750 + 63), 16), "inside the wall")
	check(not track.on_road(Vector2(800, 750 + 65), 16), "touching the wall")
	return true


func test_bends_are_smooth_curves() -> Variant:
	var line := oval().centre
	check(line.size() > 32, "enough points")
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var c := line[(i + 2) % line.size()]
		check(a.distance_to(b) > 0.5, "doubled point at %s" % a)
		check(absf(angle_difference((b - a).angle(), (c - b).angle())) < 0.2,
			"sharp turn at %s" % b)
	return true


func test_laps_need_the_gates_in_order() -> Variant:
	var track := oval()
	var laps := LapCounter.new(track, 3)
	laps.update(track.checkpoints[0].get_center())
	laps.update(track.checkpoints[2].get_center())
	check(laps.lap == 0 and laps.next == 1, "nothing counted out of order")
	for gate in [1, 2, 3, 0]:
		laps.update(track.checkpoints[gate].get_center())
	check(laps.lap == 1, "one lap")
	return true


func test_the_race_ends_after_its_laps() -> Variant:
	var track := oval()
	var laps := LapCounter.new(track, 2)
	for lap in 3:
		for gate in [1, 2, 3, 0]:
			laps.update(track.checkpoints[gate].get_center())
	check(laps.lap == 2, "no lap after the last")
	check(laps.finished(), "finished")
	return true
