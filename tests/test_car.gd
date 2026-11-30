extends "res://tests/suite.gd"

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const LapCounter = preload("res://game/lap_counter.gd")

var track: Track = Track.from_file("res://data/tracks/oval.tscn")


func controls(throttle := 1.0, brake := false, left := false,
		right := false) -> Car.Controls:
	return Car.Controls.new(left, right, brake, throttle)


func drive(car: Car, input: Car.Controls, seconds: float, step := 0.1) -> void:
	for i in roundi(seconds / step):
		car.step(input, step, track)


func test_settles_at_the_speed_the_lever_asks_for() -> Variant:
	var car := Car.new(Vector2(300, 750), 0, 0)
	drive(car, controls(0.0), 0.3)
	check(car.speed == 0 and car.pos == Vector2(300, 750), "rests at zero")
	drive(car, controls(0.5), 1.0)
	near(car.speed, 210, 0.01, "half speed")
	drive(car, controls(0.25), 0.1)
	check(car.speed < 210 and car.speed > 105, "coasts down: %f" % car.speed)
	var coasting := car.speed
	drive(car, controls(0.25, true), 0.1)
	check(car.speed < coasting - 40, "brake is stronger")
	return true


func test_only_steering_turns_the_car() -> Variant:
	for turn in [[true, false, -1.0], [false, true, 1.0], [true, true, 0.0]]:
		var car := Car.new(Vector2(500, 750), 0, 100)
		drive(car, controls(1.0, false, turn[0], turn[1]), 0.1)
		near(car.angle, turn[2] * 0.28, 0.001, "angle")
	return true


func test_a_head_on_wall_stops_the_car() -> Variant:
	var car := Car.new(Vector2(800, 800), PI / 2, Car.MAX_SPEED)
	var hit := false
	for i in 15:
		hit = car.step(controls(), 1.0 / 60, track).hit_head_on or hit
	check(hit, "reported")
	check(track.on_road(car.pos, Car.HALF_WIDTH), "still on the road")
	check(car.speed < 20, "stopped: %f" % car.speed)
	return true


func test_a_shallow_hit_slides_slowly_and_never_steers() -> Variant:
	var car := Car.new(Vector2(500, 805), 0.3, Car.MAX_SPEED)
	var touched := false
	for i in 30:
		var result := car.step(controls(), 1.0 / 60, track)
		touched = touched or result.touching
		check(not result.hit_head_on, "not head on")
	check(touched, "touched")
	check(car.pos.x > 560, "still moving along")
	near(car.speed, Car.MAX_SPEED * 0.4, 1, "much slower")
	check(car.angle == 0.3, "angle unchanged")
	return true


func test_a_stalled_frame_moves_a_quarter_second_at_most() -> Variant:
	var car := Car.new(Vector2(500, 750), 0, Car.MAX_SPEED)
	car.step(controls(), 5.0, track)
	check(car.pos.x - 500 <= Car.MAX_SPEED * 0.25 + 0.01, "x %f" % car.pos.x)
	return true


func test_a_long_frame_cannot_skip_a_checkpoint() -> Variant:
	# Just short of the gate half way up the right-hand side.
	var gate := track.checkpoints[1]
	var from := track.nearest(Vector2(gate.get_center().x, gate.end.y + 60))
	var car := Car.new(from + Vector2(0, 0), -PI / 2, Car.MAX_SPEED)
	car.pos.y = gate.end.y + 40
	var laps := LapCounter.new(track, 3)
	car.step(controls(), 0.25, track, laps.update)
	check(laps.next == 2, "next gate %d" % laps.next)
	return true
