extends "res://tests/screen_suite.gd"
## Friend races as two players see them.

var _next_port := 52000


## Runs every app, its lobby or its race for `seconds`.
func run(apps: Array, seconds: float) -> void:
	for i in roundi(seconds * 60):
		for app in apps:
			app._process(1.0 / 60)
			if app.race != null:
				app.race.set_process(false)
				app.race.tick(app.race.touch.read(), 1.0 / 60)
			elif app.screen != null and app.screen.has_method("_process"):
				app.screen.set_process(false)
				app.screen._process(1.0 / 60)
		OS.delay_usec(200)


func pair() -> Array:
	_next_port += 1 + randi() % 50
	var host := open_app()
	var guest := open_app(func(p):
		p.path = "user://test_guest.json"
		p.paint = 3
		p.paints = [0, 3] as Array[int]
		p.health = 40)
	for app in [host, guest]:
		app.set_process(false)
		app.port = _next_port
	return [host, guest]


func finish(app: Node) -> void:
	var me = app.race.state.player
	me.laps.lap = app.race.state.total_laps - 1
	me.laps.next = 0
	me.car = Car.new(Vector2(890, 750), 0, 0)


func test_the_menu_offers_hosting_and_leaving_goes_back() -> Variant:
	var apps := pair()
	var host: Node = apps[0]
	press(host, "HOST A RACE")
	run([host], 0.1)
	check(host.session != null and shows(host, "PLAYERS 1/5"), "lobby")
	check(button(host, "START RACE").disabled, "nobody to race yet")
	press(host, "LEAVE")
	check(host.session == null and button(host, "HOST A RACE") != null, "menu")
	for app in apps:
		app.free()
	return true


func test_two_phones_race_from_the_lobby_and_again() -> Variant:
	var apps := pair()
	var host: Node = apps[0]
	var guest: Node = apps[1]
	press(host, "1 LAP")
	press(host, "HOST A RACE")
	guest.join_race("127.0.0.1")
	run(apps, 0.4)
	check(shows(host, "PLAYERS 2/5") and shows(guest, "PLAYERS 2/5"), "both in")
	check(shows(guest, "OVAL · 1 LAP"), "guest sees the choice")
	press(host, "START RACE")
	run(apps, 0.3)
	await tree.process_frame
	run(apps, 0.3)
	check(host.race != null and guest.race != null, "both racing")
	check(guest.race.state.player.health == 100, "friends start with whole cars")
	check(host.race.models.size() == 2, "two cars drawn")
	guest.race.state.countdown = 0
	host.race.state.countdown = 0
	guest.race.state.player.health = 55
	run(apps, 0.1)
	check(guest.profile.health == 40, "damage with friends is not kept")
	press(guest, "PAUSE")
	var before: float = guest.race.state.time
	run(apps, 0.2)
	check(guest.race.state.time > before, "friends cannot be paused")
	press(guest, "RESUME")
	finish(guest)
	run(apps, 0.3)
	check(guest.profile.coins == 23 and guest.profile.best_lap_for("Oval") > 0,
		"coins and records are kept: %d" % guest.profile.coins)
	check(shows(guest, "Waiting for the host"), "guest waits")
	finish(host)
	run(apps, 0.5)
	press(host, "TRACK: OVAL")
	press(host, "REMATCH")
	run(apps, 0.5)
	for app in apps:
		check(app.race.state.track.title == "Valley" and app.race.track.title == "Valley",
			"new track drawn")
		check(app.race.state.countdown > 0 and app.race._results == null, "fresh")
	press(guest, "PAUSE")
	press(guest, "LEAVE RACE")
	check(guest.race == null and guest.session == null, "guest left")
	run([host], 12.5)
	check(host.session == null and host.race == null
		and shows(host, "Everyone left the race"), "host told")
	for app in apps:
		app.free()
	DirAccess.remove_absolute("user://test_guest.json")
	DirAccess.remove_absolute(PATH)
	return true


func test_joining_finds_or_takes_an_address() -> Variant:
	var apps := pair()
	var host: Node = apps[0]
	var guest: Node = apps[1]
	press(host, "HOST A RACE")
	press(guest, "JOIN A RACE")
	guest.screen.finder = load("res://net/finder.gd").new(host.port, ["127.0.0.1"])
	run(apps, 1.5)
	press(guest, "RACE AT 127.0.0.1")
	run(apps, 0.3)
	check(shows(guest, "PLAYERS 2/5"), "joined from the list")
	press(guest, "LEAVE")
	press(guest, "JOIN A RACE")
	var typed: LineEdit = guest.screen.address
	typed.text = "nonsense"
	press(guest, "CONNECT")
	check(guest.session == null and shows(guest, "like 192.168.43.1"), "refused")
	typed.text = " 127.0.0.1 "
	press(guest, "CONNECT")
	check(guest.session != null, "connecting")
	for app in apps:
		app.free()
	return true


func test_going_to_the_background_ends_a_joined_race() -> Variant:
	var apps := pair()
	var host: Node = apps[0]
	var guest: Node = apps[1]
	press(host, "HOST A RACE")
	host.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(host.session != null, "a host still alone may visit settings")
	guest.join_race("127.0.0.1")
	run(apps, 0.4)
	guest.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(guest.session == null and shows(guest, "app went to background"), "ended")
	for app in apps:
		app.free()
	return true
