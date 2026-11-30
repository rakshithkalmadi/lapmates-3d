extends RefCounted
## Full state in one datagram, so a lost one never needs resending. A guest sends
## its own car; the host sends every car. Anything malformed is dropped.

const Track = preload("res://game/track.gd")
const Rules = preload("res://game/rules.gd")
const Car = preload("res://game/car.gd")
const Profile = preload("res://game/profile.gd")

## Differs from every version of the 2D app, so the two are never mixed.
const VERSION := 101
const MAX_PLAYERS := 5
const MAX_BYTES := 1400  # stays within one network frame
## The seat a host names to someone there is no room for.
const FULL := -1
enum { LOBBY, COUNTDOWN, RACING }

## A car in a packet: seat, x, y, angle, speed, progress, finish (ms, -1 while
## racing), paint, design, broken, boosting.
const CAR_FIELDS := 11


static func make(race: int, seq: int, phase: int, countdown: int, you: int,
		track: String, laps: int, cars: Array) -> Dictionary:
	return {"v": VERSION, "race": race, "seq": seq, "phase": phase,
		"countdown": countdown, "you": you, "track": track, "laps": laps,
		"cars": cars}


static func encode(packet: Dictionary) -> PackedByteArray:
	return JSON.stringify(packet).to_utf8_buffer()


## True for a packet of this game from a different version of it.
static func other_version(bytes: PackedByteArray) -> bool:
	var data := _object(bytes)
	return _whole(data.get("v"), 0, 100000) and int(data.v) != VERSION


## Empty unless `bytes` is a valid packet of this version.
static func decode(bytes: PackedByteArray) -> Dictionary:
	var data := _object(bytes)
	if not (_whole(data.get("v"), VERSION, VERSION)
			and _whole(data.get("race"), 0, 1000000)
			and _whole(data.get("seq"), 0, 2000000000)
			and _whole(data.get("phase"), LOBBY, RACING)
			and _whole(data.get("countdown"), 0, 10000)
			and _whole(data.get("you"), FULL, MAX_PLAYERS - 1)
			and data.get("track") is String and data.track in Track.NAMES
			and _whole(data.get("laps"), 1, 10)
			and int(data.laps) in Rules.LAP_CHOICES
			and data.get("cars") is Array and data.cars.size() <= MAX_PLAYERS):
		return {}
	var seats := {}
	var cars := []
	for car: Variant in data.cars:
		if not car is Array or car.size() != CAR_FIELDS:
			return {}
		if not (_whole(car[0], 0, MAX_PLAYERS - 1) and _within(car[1], 20000)
				and _within(car[2], 20000) and _within(car[3], 1000000)
				and _number(car[4]) and car[4] >= 0 and car[4] <= Car.FASTEST
				and _whole(car[5], 0, 1000) and _whole(car[6], -1, 100000000)
				and _whole(car[7], 0, Profile.PAINTS.size() - 1)
				and _whole(car[8], 0, Profile.DESIGNS.size() - 1)
				and car[9] is bool and car[10] is bool) or seats.has(int(car[0])):
			return {}
		seats[int(car[0])] = true
		cars.append([int(car[0]), float(car[1]), float(car[2]), float(car[3]),
			float(car[4]), int(car[5]), int(car[6]), int(car[7]), int(car[8]),
			car[9], car[10]])
	return make(int(data.race), int(data.seq), int(data.phase),
		int(data.countdown), int(data.you), data.track, int(data.laps), cars)


static func _object(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return {}
	var reader := JSON.new()
	if reader.parse(bytes.get_string_from_utf8()) != OK:
		return {}
	return reader.data if reader.data is Dictionary else {}


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value)


static func _within(value: Variant, reach: float) -> bool:
	return _number(value) and absf(value) <= reach


static func _whole(value: Variant, low: int, high: int) -> bool:
	return _number(value) and value == floor(value) and value >= low \
		and value <= high
