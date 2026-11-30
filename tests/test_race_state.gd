extends "res://tests/suite.gd"

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const Bot = preload("res://game/bot.gd")
const RaceState = preload("res://game/race_state.gd")

var track: Track = Track.from_file("res://data/tracks/oval.tscn")


func state(rivals := 4) -> RaceState:
	return RaceState.new(track, 3, rivals, Bot.Level.MEDIUM)


func run(race: RaceState, seconds: float, input := Car.Controls.new()) -> void:
	for i in roundi(seconds * 60):
		race.tick(input, 1.0 / 60)


func test_the_grid_is_staggered_and_on_the_road() -> Variant:
	var race := state()
	check(race.entries.size() == 5, "five cars")
	var codes := {}
	for entry in race.entries:
		check(track.on_road(entry.car.pos, Car.HALF_WIDTH), "%s on road" % entry.code)
		check(entry.car.pos.x <= 720, "behind the line")
		codes[entry.code] = true
	check(codes.size() == 5 and race.player.code == "YOU", "codes %s" % [codes.keys()])
	for i in 5:
		for j in range(i + 1, 5):
			check(race.entries[i].car.pos.distance_to(race.entries[j].car.pos)
				> 2 * Car.HALF_WIDTH, "cars apart")
	return true


func test_five_lights_come_on_then_all_go_out() -> Variant:
	var race := state()
	var seen := [race.lights()]
	for i in 6 * 60:
		race.tick(Car.Controls.new(), 1.0 / 60)
		if race.lights() != seen[-1]:
			seen.append(race.lights())
		if race.countdown > 0:
			check(race.player.car.speed == 0, "held on the grid")
	check(seen == [0, 1, 2, 3, 4, 5, 0], "lights %s" % [seen])
	return true


func test_rivals_race_cleanly_to_the_flag() -> Variant:
	var race := state()
	run(race, 150, Car.Controls.new(false, false, false, 0))
	for entry in race.entries:
		if entry == race.player:
			continue
		check(entry.finish_time > 15, "%s finished: %f" % [entry.code, entry.finish_time])
		check(not entry.touched, "%s met a wall" % entry.code)
		check(entry.best_lap > 5 and entry.last_lap > 5, "%s lap times" % entry.code)
	return true


func test_harder_rivals_are_faster() -> Variant:
	var times := []
	for level in [Bot.Level.EASY, Bot.Level.MEDIUM, Bot.Level.HARD]:
		var race := RaceState.new(track, 3, 1, level)
		run(race, 150, Car.Controls.new(false, false, false, 0))
		times.append(race.entries.filter(func(e): return e != race.player)[0].finish_time)
	check(times[0] > times[1] + 2 and times[1] > times[2] + 1 and times[2] > 0,
		"times %s" % [times])
	return true


func test_the_order_and_gaps_follow_the_timing_points() -> Variant:
	var race := state()
	run(race, 24, Car.Controls.new(false, false, false, 0))
	var order := race.standings()
	check(order[-1] == race.player, "a parked car is last")
	check(race.gap(order[0]) == 0, "the leader has no gap")
	check(race.gap(order[1]) >= 0, "second has a gap: %f" % race.gap(order[1]))
	check(race.gap(race.player) < 0, "no time until a timing point is passed")
	for i in range(1, 4):
		check(order[i].progress() <= order[i - 1].progress(), "order")
	return true


func test_finishers_rank_by_time() -> Variant:
	var race := state()
	run(race, 150, Car.Controls.new(false, false, false, 0))
	var order := race.standings()
	for i in range(1, 4):
		check(order[i].finish_time >= order[i - 1].finish_time, "by time")
	check(order[-1] == race.player, "unfinished last")
	return true


func test_a_long_gap_moves_a_quarter_second_at_most() -> Variant:
	var race := state(0)
	run(race, 6)
	var from := race.player.car.pos
	var time := race.time
	race.tick(Car.Controls.new(), 5.0)
	check(race.player.car.pos.distance_to(from) <= Car.MAX_SPEED * 0.25 + 0.1, "car")
	check(race.time - time <= 0.251, "clock")
	return true
