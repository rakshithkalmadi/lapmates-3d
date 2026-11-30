extends "res://tests/suite.gd"

const Profile = preload("res://game/profile.gd")

## A profile exactly as the 2D app saved it.
const FROM_2D := '{"sound":false,"music":true,"vibration":false,"view":"behind",' \
	+ '"seenHelp":true,"coins":640,"health":55,"engine":2,"tyres":1,' \
	+ '"bought":["token-a"],"paint":2,"design":1,"paints":[0,2],"designs":[0,1],' \
	+ '"bestRace":{"Oval":30000},"bestLap":{"Oval":9000}}'


func test_a_profile_from_the_2d_app_keeps_everything() -> Variant:
	var p := Profile.from_json(FROM_2D)
	check([p.coins, p.health, p.engine, p.tyres] == [640, 55, 2, 1], "numbers")
	check(p.bought == ["token-a"], "purchases %s" % [p.bought])
	check(p.paint == 2 and p.design == 1 and p.paints == [0, 2], "looks")
	check(not p.sound and p.music and not p.vibration and p.seen_help, "switches")
	check(p.view == "chase", "behind becomes chase: " + p.view)
	check(p.best_race.get("Oval") == 30000, "old records stay stored")
	for pair in [["follow", "high"], ["whole", "map"], ["onboard", "onboard"],
			["sideways", "chase"]]:
		check(Profile.from_json('{"view":"%s"}' % pair[0]).view == pair[1], pair[0])
	return true


func test_the_first_start_imports_the_old_app_once() -> Variant:
	var path := "user://test_import.json"
	DirAccess.remove_absolute(path)
	var p := Profile.load_or_import(path, func(): return FROM_2D)
	check(p.coins == 640, "imported")
	check(FileAccess.file_exists(path), "saved as its own")
	p.coins = 700
	p.save()
	var again := Profile.load_or_import(path, func(): return FROM_2D)
	check(again.coins == 700, "not imported twice: %d" % again.coins)
	DirAccess.remove_absolute(path)
	return true


func test_what_is_saved_comes_back_and_nonsense_is_replaced() -> Variant:
	var p := Profile.from_json(FROM_2D)
	check(Profile.from_json(p.to_json()).to_json() == p.to_json(), "round trip")
	var fresh := Profile.new().to_json()
	for bad in ["", "nope", "[1]", '{"coins":"many"}', '{"coins":-5}',
			'{"health":101}', '{"engine":4}', '{"paint":99,"paints":[99,-1]}',
			'{"bestRace":{"Oval":"fast"}}', '{"bought":[1]}']:
		check(Profile.from_json(bad).to_json() == fresh, "replaced: " + bad)
	return true


func test_repairs_upgrades_and_looks_cost_coins() -> Variant:
	var p := Profile.new()
	p.coins = 60
	p.health = 95
	check(p.repair_cost() == 3, "one coin for two points")
	p.health = 0
	check(p.repair() and p.health == 100 and p.coins == 10, "repaired")
	p.health = 20
	check(not p.repair() and p.health == 20, "too few coins")
	p.patch_up()
	check(p.health == 20, "patch only a dead car")
	p.health = 0
	p.patch_up()
	check(p.health == 25 and p.coins == 10, "free patch")
	p.coins = 1000
	check(p.upgrade(true) and p.upgrade(true) and p.upgrade(true), "engine")
	check(p.engine == 3 and p.coins == 50 and not p.upgrade(true), "cap")
	check(not p.upgrade(false) and p.tyres == 0, "cannot afford tyres")
	p.coins = 150
	check(not p.buy_design(2), "design costs 200")
	check(p.buy_paint(1) and p.coins == 50 and p.paint == 1, "paint costs 100")
	check(p.buy_paint(0) and p.buy_paint(1) and p.coins == 50, "owned is free")
	return true


func test_records_are_kept_per_track_and_laps() -> Variant:
	var p := Profile.new()
	check(p.record("Oval", 70.0, 22.0, 3) == {"race": true, "lap": true}, "first")
	check(p.record("Oval", 75.0, 21.0, 3) == {"race": false, "lap": true}, "lap")
	check(p.record("Oval", 20.0, 23.0, 1) == {"race": true, "lap": false}, "laps")
	check(p.record("Oval", 80.0, -1.0, 3) == {"race": false, "lap": false}, "none")
	check(p.best_race_for("Oval", 3) == 70000 and p.best_race_for("Oval", 1) == 20000
		and p.best_lap_for("Oval") == 21000, "stored in milliseconds")
	check(not p.best_race.has("Oval"), "2D records are left alone")
	return true
