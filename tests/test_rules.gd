extends "res://tests/suite.gd"

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const Bot = preload("res://game/bot.gd")
const RaceState = preload("res://game/race_state.gd")
const Rules = preload("res://game/rules.gd")

var track: Track = Track.named("Oval")
var still := Car.Controls.new(false, false, false, 0)


## A race already under way, with only the player.
func racing(level := Bot.Level.MEDIUM, health := 100, laps := 3,
		rivals := 0) -> RaceState:
	var race := RaceState.new(track, laps, rivals, level, 0, 0, health)
	race.countdown = 0
	return race


func place(race: RaceState, at: Vector2, angle := 0.0, speed := 0.0) -> void:
	race.player.car = Car.new(at, angle, speed)


func run(race: RaceState, seconds: float, input := Car.Controls.new()) -> void:
	for i in roundi(seconds * 60):
		race.tick(input, 1.0 / 60)


## Keeps the player on the start straight while time passes.
func hold(race: RaceState, seconds: float, input := Car.Controls.new()) -> void:
	for i in roundi(seconds * 60):
		race.tick(input, 1.0 / 60)
		race.player.car.pos = Vector2(500, 750)


func test_hits_cost_more_on_harder_levels() -> Variant:
	var head_on := []
	var side := []
	for level in [Bot.Level.EASY, Bot.Level.MEDIUM, Bot.Level.HARD]:
		var race := racing(level)
		place(race, Vector2(800, 800), PI / 2, Car.MAX_SPEED)
		run(race, 0.5)
		head_on.append(race.player.health)
		race = racing(level)
		place(race, Vector2(500, 805), 0.3, Car.MAX_SPEED)
		run(race, 0.5)
		side.append(race.player.health)
	check(head_on == [97, 94, 90], "head on %s" % [head_on])
	check(side == [99, 99, 98], "side %s" % [side])
	return true


func test_a_car_with_no_health_breaks_down() -> Variant:
	var race := racing(Bot.Level.MEDIUM, 3, 3, 1)
	place(race, Vector2(800, 800), PI / 2, Car.MAX_SPEED)
	run(race, 0.5)
	var me := race.player
	check(me.broken and me.finish_time < 0 and me.car.speed == 0, "stopped")
	check(me.over(), "its race is over")
	var stopped := me.car.pos
	run(race, 0.5)
	check(me.car.pos == stopped, "stays")
	check(race.standings()[-1] == me, "listed last")
	return true


func test_a_line_crossed_with_the_last_hit_still_counts() -> Variant:
	var race := racing(Bot.Level.MEDIUM, 3, 1)
	race.player.laps.next = 0
	place(race, Vector2(850, 812), PI / 2, Car.MAX_SPEED)
	run(race, 1.0 / 60)
	var me := race.player
	check(me.health == 0 and not me.broken and me.finish_time >= 0, "finished")
	return true


func test_damage_and_upgrades_change_the_top_speed() -> Variant:
	near(Car.top_speed_at(100), Car.MAX_SPEED, 0.001, "whole")
	near(Car.top_speed_at(0), Car.MAX_SPEED * 0.8, 0.001, "wrecked")
	var best := Car.Spec.new(3, 3)
	near(best.top_speed(), 483, 0.001, "engine")
	near(best.acceleration(), 390, 0.001, "acceleration")
	near(best.turn_rate(), 3.472, 0.001, "turning")
	near(best.wall_pace(), 0.7, 0.001, "wall grip")
	var race := RaceState.new(track, 3, 0, Bot.Level.MEDIUM, 3, 0, 50)
	race.countdown = 0
	place(race, Vector2(0, 750))
	hold(race, 3)
	near(race.player.car.speed, 483 * 0.9, 0.5, "damaged upgraded car")
	return true


func test_nitro_charges_fires_from_the_minimum_and_burns_what_it_has() -> Variant:
	var press := Car.Controls.new(false, false, false, 1, true)
	var race := racing()
	check(race.player.nitro == 0, "empty at the start")
	hold(race, Rules.RECHARGE_SECONDS / 2)
	near(race.player.nitro, 0.5, 0.01, "half charged")
	hold(race, Rules.RECHARGE_SECONDS)
	check(race.player.nitro == 1, "full, no more")
	race.player.nitro = Rules.NITRO_MINIMUM - 0.05
	hold(race, 1.0 / 60, press)
	check(not race.player.burning, "too little")
	for charge in [0.2, 1.0]:
		race = racing()
		race.player.nitro = charge
		hold(race, 1.0 / 60, press)
		var seconds := 1.0 / 60
		while race.player.burning and seconds < 10:
			hold(race, 1.0 / 60)
			seconds += 1.0 / 60
		near(seconds, charge * Rules.BOOST_SECONDS, 0.1, "burn %f" % charge)
	race = racing()
	race.player.nitro = 1
	hold(race, 1.5, press)
	near(race.player.car.speed, Car.MAX_SPEED * Car.BOOST_FACTOR, 0.5, "faster")
	return true


func test_braking_keeps_the_rest_and_a_held_button_fires_once() -> Variant:
	var press := Car.Controls.new(false, false, false, 1, true)
	var race := racing()
	race.player.nitro = 1
	hold(race, 1, press)
	hold(race, 1.0 / 60, Car.Controls.new(false, false, true))
	check(not race.player.burning and race.player.nitro > 0.6, "kept")
	race = racing()
	race.player.nitro = 0.2
	hold(race, 0.2 * Rules.BOOST_SECONDS + Rules.RECHARGE_SECONDS / 2, press)
	check(not race.player.burning and race.player.nitro > 0.3, "no repeat")
	hold(race, 1.0 / 60)
	hold(race, 1.0 / 60, press)
	check(race.player.burning, "a new press fires")
	return true


func test_laps_pay_by_the_order_of_crossing() -> Variant:
	var paid := []
	for level in [Bot.Level.EASY, Bot.Level.MEDIUM, Bot.Level.HARD]:
		paid.append(range(1, 6).map(func(place): return Rules.lap_coins(place, level)))
	check(paid == [[15, 10, 7, 5, 5], [23, 15, 11, 8, 8], [30, 20, 14, 10, 10]],
		"table %s" % [paid])
	var race := racing(Bot.Level.EASY, 100, 3, 2)
	var got := []
	race.lap_paid.connect(func(amount): got.append(amount))
	# One rival is already a lap ahead.
	for entry in race.entries:
		if entry != race.player:
			entry.driver = null
	race.entries[1].laps.lap = 1
	race.player.laps.next = 0
	place(race, Vector2(890, 750))
	race.tick(still, 1.0 / 60)
	check(got == [10] and race.player.coins == 10, "second across: %s" % [got])
	return true


func test_the_chosen_laps_and_rivals_are_raced() -> Variant:
	var race := RaceState.new(track, 7, 2, Bot.Level.HARD)
	check(race.entries.size() == 3 and race.player.laps.total == 7, "setup")
	check(race.entries[1].spec.engine == 2 and race.player.spec.engine == 0,
		"only Hard rivals have better engines")
	return true


func test_past_the_flag_the_car_slows_down_on_the_road_unharmed() -> Variant:
	var race := racing(Bot.Level.HARD, 100, 1)
	var me := race.player
	me.nitro = 1
	me.laps.next = 0
	# Crossing the line flat out, boosting, pointed a little towards the wall.
	place(race, Vector2(890, 750), 0.12, Car.MAX_SPEED)
	run(race, 1.0 / 60, Car.Controls.new(false, false, false, 1, true))
	check(me.finish_time >= 0, "over the line")
	run(race, 4, Car.Controls.new(false, false, false, 1, true))
	check(not me.burning and me.car.speed == 0, "stopped: %f" % me.car.speed)
	check(me.health == 100 and not me.broken, "unharmed: %d" % me.health)
	check(track.on_road(me.car.pos, Car.HALF_WIDTH), "on the road")
	check(not me.touched, "never met a wall")
	return true
