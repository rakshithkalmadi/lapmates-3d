extends RefCounted
## A race with friends as one phone sees it: the lobby, the start, everyone
## else's cars and the rematch. All time comes from `step`.

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const Bot = preload("res://game/bot.gd")
const RaceState = preload("res://game/race_state.gd")
const Packet = preload("res://net/packet.gd")
const Link = preload("res://net/link.gd")

## A new race has begun: `state` holds it.
signal race_started
## A lap was completed and this much earned.
signal lap_paid(amount: int)

const SEND_EVERY := 0.05
const LOST_AFTER := 3.0
const HOLD_AFTER := 0.5
## A phone drawing a track for the first time says nothing for several seconds,
## so silence is forgiven for this long after a race begins.
const LOADING := 12.0
const JOIN_TIMEOUT := 5.0
const REMATCH_AFTER := 15.0
const LONGEST_GAP := 1.0  # a stalled phone must not look like everyone leaving
const SNAP := 750.0  # further than this and a car is placed, not slid

var link: Link
var is_host: bool
## This phone's seat; -1 for a guest until the host answers.
var seat := -1
## What is being raced next, chosen by the host.
var setup := {"track": "Oval", "laps": 3}
var look := {"paint": 0, "design": 0}
## The race now running or just run; null in the lobby.
var state: RaceState
var race_number := 0
## Why this phone cannot go on, if it cannot.
var problem := ""
## Guest: a race is running that this phone arrived too late for.
var mid_race := false

var _reports := {}  # seat -> the latest car heard from it
var _ages := {}  # seat -> seconds since that car was heard
var _silence := {}  # host: seat -> seconds of silence
var _host_silence := 0.0
var _elapsed := 0.0
var _since_send := 0.0
var _since_over := 0.0
var _since_begin := 0.0
var _seq := 0


func _init(over: Link, hosting: bool, wearing := {"paint": 0, "design": 0}) -> void:
	link = over
	is_host = hosting
	look = wearing
	if is_host:
		seat = 0
	if not link.ok:
		problem = "Could not open the connection. Is another game already hosting?"


func close() -> void:
	link.close()


## Everyone in the lobby or the race, this phone included.
func players() -> int:
	return 1 + _reports.keys().filter(func(id): return id != seat).size()


## Everyone here as [seat, paint], in seat order.
func roster() -> Array:
	var all := [[seat, look.paint]]
	for id: int in _reports:
		if id != seat:
			all.append([id, _reports[id][7] if _reports[id].size() else 0])
	all.sort()
	return all


func can_start() -> bool:
	if not is_host or players() < 2:
		return false
	if state == null:
		return true
	var all_over := state.entries.all(func(entry): return entry.over())
	return state.player.over() and (all_over or _since_over >= REMATCH_AFTER)


## Host only. False if it is not yet time.
func start() -> bool:
	if not can_start():
		return false
	race_number += 1
	var seats := [seat]
	for id: int in _reports:
		seats.append(id)
	seats.sort()
	_begin(seats)
	# Said before this phone stops to load, and more than once in case of loss.
	for i in 3:
		_tell()
	race_started.emit()
	return true


func _begin(seats: Array) -> void:
	state = RaceState.new(Track.named(setup.track), setup.laps, 0,
		Bot.Level.MEDIUM)
	state.entries.clear()
	for i in seats.size():
		var id: int = seats[i]
		var mine := id == seat
		# The front of the grid goes round, one place with every race.
		var slot := posmod(i - race_number + 1, seats.size())
		var entry := state.add_entry("YOU" if mine else "P%d" % (id + 1),
			RaceState.GRID[slot], null, Car.Spec.new())
		entry.remote = not mine
		entry.seat = id
		if mine:
			state.player = entry
			entry.paint = look.paint
			entry.design = look.design
		elif _reports.get(id, []).size() > 0:
			entry.paint = _reports[id][7]
			entry.design = _reports[id][8]
	for id: int in _reports:
		_reports[id] = []  # last race's cars say nothing about this one
	_since_over = 0.0
	_since_begin = 0.0
	# Not a lambda: one would keep this session and its race alive for ever.
	state.lap_paid.connect(lap_paid.emit)


## Hears the others, moves this phone's race on, and tells the others.
func step(input: Car.Controls, delta: float) -> void:
	if problem != "":
		return
	_elapsed += delta
	var gap := minf(delta, LONGEST_GAP)
	for heard in link.receive():
		_hear(heard[0], heard[1])
	if link.mismatch:
		problem = "Every phone needs the same app version"
		return
	var patience := LOST_AFTER
	if state != null:
		_since_begin += gap
		if _since_begin < LOADING:
			patience = LOADING
	if is_host:
		for id: int in _silence.keys():
			_silence[id] += gap
			if _silence[id] > patience:
				_drop(id)
		if state != null and players() < 2:
			problem = "Everyone left the race"
	elif seat >= 0:
		_host_silence += gap
		if _host_silence > patience:
			problem = "Connection lost"
	elif _elapsed >= JOIN_TIMEOUT:
		problem = "No reply from host"
	if state != null:
		# A guest's lights wait while the host is busy, so nobody starts early.
		if is_host or state.countdown <= 0 or _host_silence < HOLD_AFTER:
			state.tick(input, delta)
		_move_others(delta)
		if state.player.over():
			_since_over += delta
	_since_send += delta
	if _since_send >= SEND_EVERY:
		_since_send = fmod(_since_send, SEND_EVERY)
		_tell()


func _drop(id: int) -> void:
	_silence.erase(id)
	_reports.erase(id)
	_ages.erase(id)
	link.forget(id)
	if state != null:
		var gone := func(entry): return entry.seat == id and entry != state.player
		for entry in state.entries.filter(gone):
			state.entries.erase(entry)


func _hear(from: int, packet: Dictionary) -> void:
	if is_host:
		_silence[from] = 0.0
		if not _reports.has(from):
			_reports[from] = []
		if packet.cars.size() != 1:
			return
		var car: Array = packet.cars[0]
		car[0] = from  # a guest speaks only for its own seat
		if state != null and packet.race == race_number:
			_take(car)
		elif state == null or not _racing(from):
			_reports[from] = car  # waiting: only its colours matter
		return
	if packet.you == Packet.FULL:
		problem = "That race is full"
		return
	_host_silence = 0.0
	seat = packet.you
	var listed: Array = packet.cars.map(func(car): return car[0])
	for id: int in _reports.keys():
		if not id in listed:
			_drop(id)
	for car: Array in packet.cars:
		if car[0] != seat and not _reports.has(car[0]):
			_reports[car[0]] = []
	if packet.race > race_number and packet.phase != Packet.LOBBY:
		if seat in listed:
			race_number = packet.race
			setup = {"track": packet.track, "laps": packet.laps}
			for car: Array in packet.cars:
				if car[0] != seat:
					_reports[car[0]] = car
			_begin(listed)
			state.countdown = packet.countdown / 1000.0
			race_started.emit()
	elif packet.race == race_number and state != null and state.countdown > 0:
		# The host's lights are the ones everyone starts on.
		state.countdown = packet.countdown / 1000.0
	mid_race = packet.race > race_number
	if state == null:
		setup = {"track": packet.track, "laps": packet.laps}
	for car: Array in packet.cars:
		if car[0] == seat:
			continue
		if packet.race == race_number and state != null:
			_take(car)
		else:
			_reports[car[0]] = car


## Takes in another phone's car.
func _take(car: Array) -> void:
	var id: int = car[0]
	_reports[id] = car
	_ages[id] = 0.0
	if state == null:
		return
	for entry in state.entries:
		if entry.seat != id or entry == state.player:
			continue
		var before := entry.progress()
		var gates := state.track.checkpoints.size()
		entry.laps.lap = car[5] / gates
		entry.laps.next = (car[5] % gates + 1) % gates
		if entry.progress() > before:
			entry.splits[entry.progress()] = state.time
		if car[6] >= 0:
			entry.finish_time = car[6] / 1000.0
		entry.broken = entry.broken or car[9]
		entry.burning = car[10]
		entry.paint = car[7]
		entry.design = car[8]


## Slides the other cars towards where they should be by now.
func _move_others(delta: float) -> void:
	for entry in state.entries:
		if entry == state.player or not _reports.get(entry.seat, []).size():
			continue
		var car: Array = _reports[entry.seat]
		if not _ages.has(entry.seat):
			continue
		_ages[entry.seat] += delta
		var angle: float = car[3]
		var target: Vector2 = Vector2(car[1], car[2]) + Vector2.from_angle(angle) \
			* car[4] * minf(_ages[entry.seat], 0.2)
		if target.distance_to(entry.car.pos) > SNAP:
			entry.car.pos = target
			entry.car.angle = angle
		else:
			var share := 1 - exp(-12 * delta)
			entry.car.pos = entry.car.pos.lerp(target, share)
			entry.car.angle = lerp_angle(entry.car.angle, angle, share)
		entry.car.speed = car[4]


func _car_of(entry: RaceState.Entry) -> Array:
	var finish := -1 if entry.finish_time < 0 else maxi(1,
		roundi(entry.finish_time * 1000))
	return [seat, snappedf(entry.car.pos.x, 0.01), snappedf(entry.car.pos.y, 0.01),
		snappedf(entry.car.angle, 0.001),
		# A stopped car must not be carried forward on other phones.
		0.0 if state.countdown > 0 else snappedf(entry.car.speed, 0.01),
		entry.progress(), finish, look.paint, look.design, entry.broken,
		entry.burning]


## The car of seat `id` in this race, or null.
func _entry(id: int) -> RaceState.Entry:
	for entry in state.entries:
		if entry.seat == id:
			return entry
	return null


func _racing(id: int) -> bool:
	return _entry(id) != null


func _tell() -> void:
	var mine := [maxi(seat, 0), 720.0, 750.0, 0.0, 0.0, 0, -1, look.paint,
		look.design, false, false]
	if state != null:
		mine = _car_of(state.player)
	var phase := Packet.LOBBY
	var countdown := 0
	if state != null:
		phase = Packet.COUNTDOWN if state.countdown > 0 else Packet.RACING
		countdown = ceili(maxf(state.countdown, 0) * 1000)
	_seq += 1
	if not is_host:
		link.send(Packet.make(race_number, _seq, phase, countdown, 0, setup.track,
			setup.laps, [mine]), 0)
		return
	var cars := [mine]
	for id: int in _reports:
		var car: Array = _reports[id]
		if state != null and not _racing(id):
			continue
		if car.is_empty():
			# Not heard from since the start, so still on the grid.
			var waiting := _entry(id)
			var at: Vector2 = waiting.car.pos if waiting else RaceState.GRID[id]
			var paint := waiting.paint if waiting else 0
			var design := waiting.design if waiting else 0
			car = [id, at.x, at.y, 0.0, 0.0, 0, -1, paint, design, false, false]
		cars.append(car)
	for id: int in _reports:
		link.send(Packet.make(race_number, _seq, phase, countdown, id, setup.track,
			setup.laps, cars), id)
