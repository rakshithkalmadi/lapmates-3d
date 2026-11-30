extends RefCounted
## Everything remembered between launches. It never leaves the phone.

const PAINT_PRICE := 100
const DESIGN_PRICE := 200
## Cost of engine and tyre levels 1, 2 and 3.
const UPGRADE_PRICES := [150, 300, 500]
## The health a broken car gets back for nothing, so no one is locked out.
const PATCH_HEALTH := 25
## Camera views, in the order the race button goes round them.
const VIEWS := ["chase", "onboard", "high", "map"]
## What the 2D app called its views.
const OLD_VIEWS := {"behind": "chase", "follow": "high", "whole": "map"}
## Colours offered; the first is the car's own.
const PAINTS := [["Classic", Color(0.78, 0.02, 0.03)],
	["Crimson", Color(0.55, 0.0, 0.01)], ["Midnight", Color(0.05, 0.08, 0.38)],
	["Lime", Color(0.45, 0.75, 0.02)], ["Pink", Color(0.95, 0.05, 0.4)],
	["Tangerine", Color(0.95, 0.35, 0.0)], ["Snow", Color(0.9, 0.91, 0.93)],
	["Carbon", Color(0.08, 0.1, 0.12)]]
const DESIGNS := ["Stripe", "Twin stripes", "Flames", "Chequered", "Star"]

## Where it is saved; empty keeps it in memory only.
var path := ""
var sound := true
var music := true
var vibration := true
var view := "chase"
var seen_help := false
var coins := 0
## The car's condition, 0 to 100, as the last computer race left it.
var health := 100
var engine := 0
var tyres := 0
## Purchase tokens already paid out, so none pays twice.
var bought: Array = []
var paint := 0
var design := 0
var paints: Array = [0]
var designs: Array = [0]
## Fastest times in milliseconds. Keys starting "3d " belong to this game.
var best_race := {}
var best_lap := {}


## The saved profile, or on the very first start the 2D app's, read by `legacy`.
static func load_or_import(at: String, legacy := Callable()) -> RefCounted:
	var script := load("res://game/profile.gd") as GDScript
	var profile: RefCounted
	if FileAccess.file_exists(at):
		profile = script.from_json(FileAccess.get_file_as_string(at))
		profile.path = at
		return profile
	var old: String = legacy.call() if legacy.is_valid() else read_2d_app()
	profile = script.from_json(old)
	profile.path = at
	if old != "":
		profile.save()
	return profile


## What the 2D app stored on this phone, which an update leaves in place. Empty
## anywhere else. The old data is only read, never changed.
static func read_2d_app() -> String:
	if not Engine.has_singleton("AndroidRuntime"):
		return ""
	var activity: Variant = Engine.get_singleton("AndroidRuntime").getActivity()
	if activity == null:
		return ""
	var stored: Variant = activity.getSharedPreferences("lapmates", 0)
	if stored == null:
		return ""
	var text: Variant = stored.getString("profile", "")
	return str(text) if text != null else ""


## Anything unreadable is replaced by its default.
static func from_json(text: String) -> RefCounted:
	var p: RefCounted = (load("res://game/profile.gd") as GDScript).new()
	var reader := JSON.new()
	if text == "" or reader.parse(text) != OK or not reader.data is Dictionary:
		return p
	var data: Dictionary = reader.data
	for key in [["sound", "sound"], ["music", "music"],
			["vibration", "vibration"], ["seenHelp", "seen_help"]]:
		if data.get(key[0]) is bool:
			p.set(key[1], data[key[0]])
	var wanted: Variant = data.get("view")
	if wanted is String:
		wanted = OLD_VIEWS.get(wanted, wanted)
		if wanted in VIEWS:
			p.view = wanted
	p.coins = _whole(data.get("coins"), 0, 1000000000, 0)
	p.health = _whole(data.get("health"), 0, 100, 100)
	p.engine = _whole(data.get("engine"), 0, UPGRADE_PRICES.size(), 0)
	p.tyres = _whole(data.get("tyres"), 0, UPGRADE_PRICES.size(), 0)
	if data.get("bought") is Array:
		p.bought = data.bought.filter(func(token): return token is String)
	for owned in [["paints", PAINTS.size()], ["designs", DESIGNS.size()]]:
		if data.get(owned[0]) is Array:
			var list: Array = p.get(owned[0])
			for item: Variant in data[owned[0]]:
				var index := _whole(item, 0, owned[1] - 1, -1)
				if index >= 0 and not index in list:
					list.append(index)
			list.sort()
	var chosen := _whole(data.get("paint"), 0, PAINTS.size() - 1, 0)
	if chosen in p.paints:
		p.paint = chosen
	chosen = _whole(data.get("design"), 0, DESIGNS.size() - 1, 0)
	if chosen in p.designs:
		p.design = chosen
	for times in [["bestRace", "best_race"], ["bestLap", "best_lap"]]:
		if data.get(times[0]) is Dictionary:
			for key: Variant in data[times[0]]:
				var ms := _whole(data[times[0]][key], 1, 1000000000, -1)
				if ms > 0:
					p.get(times[1])[str(key)] = ms
	return p


## `value` as a whole number from `low` to `high`, else `otherwise`.
static func _whole(value: Variant, low: int, high: int, otherwise: int) -> int:
	if not (value is float or value is int) or value != floor(value) \
			or value < low or value > high:
		return otherwise
	return int(value)


func to_json() -> String:
	return JSON.stringify({"sound": sound, "music": music, "vibration": vibration,
		"view": view, "seenHelp": seen_help, "coins": coins, "health": health,
		"engine": engine, "tyres": tyres, "bought": bought, "paint": paint,
		"design": design, "paints": paints, "designs": designs,
		"bestRace": best_race, "bestLap": best_lap})


## False if the phone could not store it. Written beside the old file first, so
## a failure half way cannot lose what was there.
func save() -> bool:
	if path == "":
		return true
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(to_json())
	var failed := file.get_error() != OK
	file.close()
	return not failed and DirAccess.rename_absolute(path + ".new", path) == OK


## 1 coin for every 2 points of damage, rounded up.
func repair_cost() -> int:
	return (101 - health) / 2


## False if there are too few coins.
func repair() -> bool:
	if coins < repair_cost():
		return false
	coins -= repair_cost()
	health = 100
	return true


func patch_up() -> void:
	if health == 0:
		health = PATCH_HEALTH


## Buys the next engine or tyre level. False if too few coins or none left.
func upgrade(of_engine: bool) -> bool:
	var level := engine if of_engine else tyres
	if level >= UPGRADE_PRICES.size() or coins < UPGRADE_PRICES[level]:
		return false
	coins -= UPGRADE_PRICES[level]
	if of_engine:
		engine += 1
	else:
		tyres += 1
	return true


## Chooses a paint, buying it first if needed. False if there are too few coins.
func buy_paint(index: int) -> bool:
	if not _own(paints, index, PAINT_PRICE):
		return false
	paint = index
	return true


func buy_design(index: int) -> bool:
	if not _own(designs, index, DESIGN_PRICE):
		return false
	design = index
	return true


func _own(owned: Array, index: int, price: int) -> bool:
	if index in owned:
		return true
	if coins < price:
		return false
	coins -= price
	owned.append(index)
	owned.sort()
	return true


static func race_key(track: String, laps: int) -> String:
	return "3d %s x%d" % [track, laps]


func best_race_for(track: String, laps: int) -> int:
	return best_race.get(race_key(track, laps), -1)


func best_lap_for(track: String) -> int:
	return best_lap.get("3d " + track, -1)


## Keeps whichever times, in seconds, are new bests, and says which were.
func record(track: String, race: float, lap: float, laps: int) -> Dictionary:
	return {"race": _keep(best_race, race_key(track, laps), race),
		"lap": _keep(best_lap, "3d " + track, lap)}


func _keep(best: Dictionary, key: String, seconds: float) -> bool:
	var ms := roundi(seconds * 1000)
	if ms <= 0 or (best.has(key) and ms >= best[key]):
		return false
	best[key] = ms
	return true
