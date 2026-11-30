extends RefCounted
## One race: every car, the start, damage, nitro, coins and the order. No visuals.

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const LapCounter = preload("res://game/lap_counter.gd")
const Bot = preload("res://game/bot.gd")
const Rules = preload("res://game/rules.gd")

## Five lights come on, one every LIGHT_EVERY seconds, hold, then go out.
const COUNTDOWN := 4.5
const LIGHT_EVERY := 0.7
## Staggered grid slots behind the line, pole first.
const GRID := [Vector2(720, 720), Vector2(680, 780), Vector2(640, 720),
	Vector2(600, 780), Vector2(540, 720)]
## The player starts last, with everyone to overtake and nothing behind.
const PLAYER_SLOT := 4
## Invented drivers: no real person or team.
const RIVALS := ["KAI", "REN", "OTO", "ZED"]

## This player completed a lap and earned this much.
signal lap_paid(amount: int)


class Entry:
	var code: String
	var car: Car
	var spec: Car.Spec
	## The seat and chosen look of a car in a race with friends.
	var seat := -1
	var paint := 0
	var design := 0
	var laps: LapCounter
	## Null for the player and for cars driven from another phone.
	var driver: Bot
	## Driven on another phone: this one only draws it.
	var remote := false
	var finish_time := -1.0
	var last_lap := -1.0
	var best_lap := -1.0
	var lap_start := 0.0
	var health := 100
	## Out of the race with no health left.
	var broken := false
	## Nitro in the tank, 0 to 1.
	var nitro := 0.0
	var burning := false
	var nitro_down := false  # so a held button fires only once
	## Earned from laps in this race.
	var coins := 0
	## Counts of hits that did damage, for sound and vibration.
	var crashes := 0
	var scrapes := 0
	## Whether it is against a wall, and whether it ever has been.
	var touching := false
	var touched := false
	## Steers the car after the flag.
	var cooling: Bot
	## Race time at which each timing point was passed.
	var splits := {}

	func progress() -> int:
		return laps.progress()

	## Its race is run, one way or the other.
	func over() -> bool:
		return finish_time >= 0 or broken


var entries: Array[Entry] = []
var player: Entry
var countdown := COUNTDOWN
var time := 0.0
var total_laps: int
var level: Bot.Level
var track: Track


## `engine`, `tyres` and `health` are the player's own car.
func _init(on: Track, laps: int, rivals: int, how: Bot.Level, engine := 0,
		tyres := 0, health := 100) -> void:
	track = on
	total_laps = laps
	level = how
	var slots := range(GRID.size()).filter(func(s): return s != PLAYER_SLOT)
	player = add_entry("YOU", GRID[PLAYER_SLOT], null, Car.Spec.new(engine, tyres))
	player.health = health
	for i in mini(rivals, RIVALS.size()):
		var driver := Bot.new(track, how, i + 1)
		add_entry(RIVALS[i], GRID[slots[i]], driver, driver.spec)


func add_entry(code: String, at: Vector2, driver: Bot, spec: Car.Spec) -> Entry:
	var entry := Entry.new()
	entry.code = code
	entry.car = Car.new(at, 0, 0)
	entry.spec = spec
	entry.laps = LapCounter.new(track, total_laps)
	entry.driver = driver
	entries.append(entry)
	return entry


## How many of the five start lights are on.
func lights() -> int:
	if countdown <= 0:
		return 0
	return clampi(int((COUNTDOWN - countdown + 0.001) / LIGHT_EVERY), 0, 5)


## Moves the race on; `input` drives the player's car.
func tick(input: Car.Controls, delta: float) -> void:
	var dt := minf(delta, 0.25)  # a stalled frame must not skip the race along
	var driving := dt
	if countdown > 0:
		countdown -= dt
		driving = -countdown  # time left over once it reaches zero
	if countdown > 0 or driving <= 0:
		return
	time += driving
	for entry in entries:
		if entry.remote:
			continue
		var asked := input
		if entry.driver != null:
			asked = entry.driver.drive(entry.car, entry.nitro, entry.burning)
		_drive(entry, asked, driving)


func _drive(entry: Entry, asked: Car.Controls, seconds: float) -> void:
	if entry.broken:
		return
	if entry.finish_time >= 0:
		_cool_down(entry, seconds)
		return
	elif entry.health == 0:
		_break_down(entry)
		return
	if asked.brake:
		entry.burning = false  # what is left stays in the tank
	elif asked.nitro and not entry.nitro_down and entry.nitro >= Rules.NITRO_MINIMUM:
		entry.burning = true
	entry.nitro_down = asked.nitro
	var was_touching := entry.touching
	var hits := {"touched": false}
	var before := entry.progress()
	var lap := entry.laps.lap
	var result := entry.car.step(asked, seconds, track, entry.laps.update,
		entry.spec, Car.top_speed_at(entry.health, entry.spec.top_speed()),
		entry.burning, func(head_on: bool, impact: float):
			if head_on:
				if impact > Rules.CRASH_IMPACT:
					entry.crashes += 1
					entry.health = maxi(0, entry.health - Rules.CRASH[level])
			elif impact > Rules.SCRAPE_IMPACT and not was_touching \
					and not hits.touched:
				entry.scrapes += 1
				entry.health = maxi(0, entry.health - Rules.SCRAPE[level])
			hits.touched = true)
	entry.touching = result.touching
	entry.touched = entry.touched or result.touching
	if entry.burning:
		entry.nitro = maxf(0, entry.nitro - seconds / Rules.BOOST_SECONDS)
		entry.burning = entry.nitro > 0
	else:
		entry.nitro = minf(1, entry.nitro + seconds / Rules.RECHARGE_SECONDS)
	if entry.progress() > before:
		entry.splits[entry.progress()] = time
	if entry.laps.lap > lap:
		_completed_lap(entry)
	if entry.health == 0 and entry.finish_time < 0:
		_break_down(entry)


## Past the flag the car steers itself round while it slows to a stop. Nothing
## done now costs health or pays coins.
func _cool_down(entry: Entry, seconds: float) -> void:
	entry.burning = false
	if entry.cooling == null:
		entry.cooling = entry.driver if entry.driver != null 			else Bot.new(track, Bot.Level.EASY, 0)
	var steer := entry.cooling.drive(entry.car)
	var gentle := Car.Controls.new(steer.left, steer.right,
		entry.car.speed > Car.MAX_SPEED * 0.4, 0)
	entry.touched = entry.car.step(gentle, seconds, track, Callable(),
		entry.spec).touching or entry.touched


func _completed_lap(entry: Entry) -> void:
	entry.last_lap = time - entry.lap_start
	if entry.best_lap < 0 or entry.last_lap < entry.best_lap:
		entry.best_lap = entry.last_lap
	entry.lap_start = time
	if entry.laps.finished():
		entry.finish_time = time
	if entry == player:
		# shortcut: judged from the positions this phone knows, so two phones
		# can disagree in a photo finish; a server would have to decide.
		var line := entry.laps.lap * track.checkpoints.size()
		var ahead := 0
		for other in entries:
			if other != entry and other.progress() >= line:
				ahead += 1
		var amount := Rules.lap_coins(ahead + 1, level)
		entry.coins += amount
		lap_paid.emit(amount)


func _break_down(entry: Entry) -> void:
	entry.broken = true
	entry.burning = false
	entry.car.speed = 0


## Finishers by time, then those still going by how far round they are, then
## broken cars.
func standings() -> Array[Entry]:
	var order := entries.duplicate()
	order.sort_custom(_ahead)
	return order


func _ahead(a: Entry, b: Entry) -> bool:
	if a.finish_time >= 0 or b.finish_time >= 0:
		if a.finish_time < 0 or b.finish_time < 0:
			return a.finish_time >= 0
		return a.finish_time < b.finish_time
	if a.broken != b.broken:
		return b.broken
	if a.progress() != b.progress():
		return a.progress() > b.progress()
	var gate := track.checkpoints[a.laps.next].get_center()
	return a.car.pos.distance_squared_to(gate) < b.car.pos.distance_squared_to(gate)


## Seconds behind the leader at the last timing point this car passed; below
## zero while there is none.
func gap(entry: Entry) -> float:
	var leader := standings()[0]
	if entry == leader:
		return 0.0
	var point := entry.progress()
	if not entry.splits.has(point) or not leader.splits.has(point):
		return -1.0
	# A car may have passed the point first and been overtaken since.
	return maxf(0.0, entry.splits[point] - leader.splits[point])
