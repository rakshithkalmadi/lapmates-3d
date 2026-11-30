extends "res://tests/screen_suite.gd"


func test_the_menu_sets_up_the_race_that_is_run() -> Variant:
	var app := open_app()
	check(shows(app, "LAPMATES"), "title")
	press(app, "Valley")
	press(app, "5 LAPS")
	press(app, "2 RIVALS")
	press(app, "HARD")
	var race: Node = app.race
	check(race != null, "racing")
	check(race.state.track.title == "Valley" and race.state.total_laps == 5, "setup")
	check(race.state.entries.size() == 3 and race.state.level == 2, "rivals")
	app.free()
	return true


func test_a_broken_car_is_patched_up_before_it_races() -> Variant:
	var app := open_app(func(p): p.health = 0)
	press(app, "EASY")
	check(app.race == null and shows(app, "Your car is broken"), "offered")
	press(app, "FREE PATCH-UP")
	check(app.profile.health == 25 and app.race != null, "patched and racing")
	app.free()
	return true


func test_laps_pay_damage_stays_and_leaving_keeps_both() -> Variant:
	var app := open_app(func(p): p.health = 80)
	press(app, "EASY")
	var race: Node = app.race
	race.set_process(false)
	check(race.state.player.health == 80, "takes the garage car")
	race.state.countdown = 0
	race.state.player.car = Car.new(Vector2(800, 800), PI / 2, Car.MAX_SPEED)
	for i in 30:
		race.tick(Car.Controls.new(), 1.0 / 60)
	check(app.profile.health == 77, "damage saved: %d" % app.profile.health)
	race.state.player.laps.next = 0
	race.state.player.car = Car.new(Vector2(890, 750), 0, 0)
	race.tick(Car.Controls.new(false, false, false, 0), 1.0 / 60)
	check(app.profile.coins == 15, "paid %d" % app.profile.coins)
	check(shows(race, "+15 COINS"), "said so")
	press(race, "PAUSE")
	press(race, "LEAVE RACE")
	check(app.race == null, "back at the menu")
	var saved := Profile.load_or_import(PATH)
	check(saved.coins == 15 and saved.health == 77, "kept on disk")
	app.free()
	DirAccess.remove_absolute(PATH)
	return true


func test_pause_stops_the_race() -> Variant:
	var app := open_app()
	press(app, "EASY")
	var race: Node = app.race
	race.set_process(false)
	for i in 400:
		race.tick(Car.Controls.new(), 1.0 / 60)
	press(race, "PAUSE")
	var time: float = race.state.time
	race._process(1.0)
	check(race.state.time == time, "held")
	press(race, "RESUME")
	race._process(0.1)
	check(race.state.time > time, "running again")
	app.free()
	return true


func test_the_results_offer_a_rematch_and_note_the_record() -> Variant:
	var app := open_app()
	press(app, "1 LAP")
	press(app, "EASY")
	var race: Node = app.race
	race.set_process(false)
	race.state.countdown = 0
	race.tick(Car.Controls.new(), 0.1)
	race.state.player.laps.next = 0
	race.state.player.car = Car.new(Vector2(890, 750), 0, 0)
	race.tick(Car.Controls.new(false, false, false, 0), 1.0 / 60)
	check(shows(race, "You win!"), "winner")
	check(shows(race, "New record"), "record")
	check(app.profile.best_race_for("Oval", 1) > 0, "stored")
	press(race, "REMATCH")
	check(race.state.countdown > 4 and race.state.player.laps.lap == 0, "again")
	app.free()
	return true


func test_a_breakdown_ends_in_a_repair_offer() -> Variant:
	var app := open_app(func(p): p.health = 1)
	press(app, "EASY")
	var race: Node = app.race
	race.set_process(false)
	race.state.countdown = 0
	race.state.player.car = Car.new(Vector2(800, 800), PI / 2, Car.MAX_SPEED)
	for i in 30:
		race.tick(Car.Controls.new(), 1.0 / 60)
	check(shows(race, "Your car broke down"), "told")
	press(race, "REPAIR CAR")
	press(race, "FREE PATCH-UP")
	check(app.profile.health == 25, "patched")
	race.tick(Car.Controls.new(), 1.0 / 60)
	check(app.profile.health == 25, "not written over by the old race")
	press(race, "REMATCH")
	check(race.state.player.health == 25, "races the patched car")
	app.free()
	return true


func test_the_garage_shows_a_look_and_spends_only_on_buy() -> Variant:
	var app := open_app(func(p): p.coins = 150)
	press(app, "GARAGE")
	var garage: Node = app.screen
	press(garage, "Crimson")
	check(app.profile.coins == 150 and app.profile.paint == 0, "only shown")
	check(garage.preview_look().paint == 1, "on the car")
	press(garage, "Star")
	press(garage, "BUY Crimson")
	check(app.profile.coins == 50 and app.profile.paint == 1, "bought")
	press(garage, "BUY Star")
	check(app.profile.coins == 50 and shows(garage, "You need 150 more coins"),
		"short")
	press(garage, "UPGRADE ENGINE")
	check(app.profile.engine == 0, "cannot afford")
	app.profile.coins = 200
	press(garage, "UPGRADE ENGINE")
	check(app.profile.engine == 1 and app.profile.coins == 50, "upgraded")
	press(garage, "BACK")
	check(shows(app, "LAPMATES"), "menu again")
	app.free()
	DirAccess.remove_absolute(PATH)
	return true


func test_settings_and_help_open_from_the_menu() -> Variant:
	var app := open_app()
	press(app, "SETTINGS")
	press(app, "SOUND")
	check(not app.profile.sound, "switched off")
	press(app, "CAMERA")
	check(app.profile.view == "onboard", app.profile.view)
	press(app, "DONE")
	press(app, "HOW TO PLAY")
	check(shows(app, "NITRO"), "tips")
	press(app, "GOT IT")
	app.free()
	DirAccess.remove_absolute(PATH)
	return true


func test_every_screen_fits_a_phone() -> Variant:
	var was: Vector2i = tree.root.content_scale_size
	for width in [1280, 1700]:
		tree.root.content_scale_size = Vector2i(width, 720)
		tree.root.size = Vector2i(width, 720)
		var app := open_app()
		app.port = 53000 + randi() % 500
		for step in ["menu", "GARAGE", "GET COINS", "CLOSE", "BACK", "SETTINGS",
				"DONE", "GET COINS", "CLOSE", "HOST A RACE", "LEAVE", "JOIN A RACE",
				"BACK", "HOW TO PLAY"]:
			if step != "menu":
				press(app, step)
			for frame in 3:
				await tree.process_frame
			var screen: Rect2 = app.get_viewport().get_visible_rect()
			for found in app.find_children("*", "Button", true, false):
				if found.is_visible_in_tree() and not found.has_meta("scrolls"):
					check(screen.encloses(found.get_global_rect()),
						"%s %d: %s at %s" % [step, width, found.text,
						found.get_global_rect()])
		app.free()
	tree.root.content_scale_size = was
	return true
