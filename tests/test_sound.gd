extends "res://tests/suite.gd"

const Car = preload("res://game/car.gd")
const Profile = preload("res://game/profile.gd")

var still := Car.Controls.new(false, false, false, 0)


func open(set_up := Callable()) -> Node:
	var race: Node = load("res://race/race.tscn").instantiate()
	var profile := Profile.new()
	if set_up.is_valid():
		set_up.call(profile)
	race.profile = profile
	tree.root.add_child(race)
	race.set_process(false)
	return race


func run(race: Node, seconds: float, input := Car.Controls.new()) -> void:
	for i in roundi(seconds * 60):
		race.tick(input, 1.0 / 60)


func test_each_light_beeps_and_the_start_sounds() -> Variant:
	var race := open()
	run(race, 5, still)
	var played: Array = race.audio.played
	check(played.count("beep") == 5 and played.count("go") == 1, "%s" % [played])
	race.free()
	return true


func test_the_engine_follows_the_speed_and_music_plays() -> Variant:
	var race := open()
	run(race, 5, still)
	var idle: float = race.audio.engine.pitch_scale
	check(race.audio.engine.playing and race.audio.tune.playing, "running")
	run(race, 1)
	var fast: float = race.audio.engine.pitch_scale
	check(fast > idle and fast <= 2.0 and idle >= 0.5, "%f %f" % [idle, fast])
	race.pause()
	race.audio_update()
	check(not race.audio.engine.playing and not race.audio.tune.playing, "paused")
	race.resume()
	run(race, 0.1)
	check(race.audio.engine.playing, "back")
	race.free()
	return true


func test_hits_laps_nitro_and_the_flag_are_heard_and_felt() -> Variant:
	var race := open()
	race.state.countdown = 0
	var me = race.state.player
	me.car = Car.new(Vector2(800, 800), PI / 2, Car.MAX_SPEED)
	run(race, 0.5, still)
	check("crash" in race.audio.played and 150 in race.audio.buzzes, "crash")
	me.nitro = 1
	me.car = Car.new(Vector2(500, 750), 0, 100)
	run(race, 0.1, Car.Controls.new(false, false, false, 1, true))
	check(race.audio.played.count("nitro") == 1, "nitro once")
	me.laps.next = 0
	me.car = Car.new(Vector2(890, 750), 0, 0)
	run(race, 0.05, still)
	check("lap" in race.audio.played, "lap")
	me.laps.lap = 2
	me.laps.next = 0
	me.car = Car.new(Vector2(890, 750), 0, 0)
	run(race, 0.05, still)
	check(race.audio.played.count("finish") == 1 and 250 in race.audio.buzzes, "flag")
	check(not race.audio.engine.playing, "engine off at the end")
	race.free()
	return true


func test_switched_off_means_silent_and_still() -> Variant:
	var race := open(func(p):
		p.sound = false
		p.music = false
		p.vibration = false)
	run(race, 6)
	check(race.audio.played.is_empty() and race.audio.buzzes.is_empty(), "nothing")
	check(not race.audio.engine.playing and not race.audio.tune.playing, "quiet")
	race.free()
	return true
