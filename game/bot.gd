extends RefCounted
## A computer driver, steering by the track's corner points. Same behaviour as
## the 2D game.

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const Rules = preload("res://game/rules.gd")

enum Level { EASY, MEDIUM, HARD }

## Share of top speed each level allows itself.
const PACE := [0.72, 0.88, 1.0]
## How far towards the infield each seat likes to drive, so cars spread out.
const LINES := [0.0, -14.0, 14.0, -7.0, 7.0]

var track: Track
var level: Level
## Seat number from 1; later seats are a little slower and take their own line.
var id: int
var spec: Car.Spec
var _target := 0


func _init(on: Track, how: Level, seat: int) -> void:
	track = on
	level = how
	id = seat
	spec = Car.Spec.new(Rules.RIVAL_ENGINE[how])
	# Start by looking just ahead of the grid, not at the first point of all.
	var slot := Track.FINISH
	for i in track.path.size():
		if track.path[i].distance_squared_to(slot) 				< track.path[_target].distance_squared_to(slot):
			_target = i


## `charge` is the nitro in the tank and `boosting` whether it is burning.
func drive(car: Car, charge := 0.0, boosting := false) -> Car.Controls:
	# Chase a point on the road a little way ahead, further when faster.
	var reach := 80.0 + car.speed * 0.15
	for step in track.path.size():
		if car.pos.distance_to(_aim()) >= reach:
			break
		_target = (_target + 1) % track.path.size()
	var turn := angle_difference(car.angle, (_aim() - car.pos).angle())
	var limit: float = spec.top_speed() * (PACE[level] - (id - 1) * 0.025)
	# Medium waits for a full tank; Hard goes from half.
	var keen := (level == Level.MEDIUM and charge >= 1) \
		or (level == Level.HARD and charge >= 0.5)
	# Above its own limit only where there is straight road left to slow down.
	var straight := _straight_ahead()
	var nitro := keen and absf(turn) < 0.06 and straight > 800
	var fast := (boosting or nitro) and absf(turn) < 0.1 and straight > 520
	return Car.Controls.new(turn < -0.04, turn > 0.04,
		car.speed > (limit * Car.BOOST_FACTOR if fast else limit), 1.0, nitro)


## How far the road runs on without bending, from the point aimed at.
func _straight_ahead() -> float:
	var count := track.path.size()
	var heading := (track.path[(_target + 1) % count] - track.path[_target]).angle()
	var length := 0.0
	for step in range(1, 40):
		var from := track.path[(_target + step) % count]
		var to := track.path[(_target + step + 1) % count]
		if absf(angle_difference(heading, (to - from).angle())) > 0.15:
			break
		length += from.distance_to(to)
	return length


## The point aimed at, moved sideways onto this driver's own line.
func _aim() -> Vector2:
	var count := track.path.size()
	var ahead := (track.path[(_target + 1) % count]
		- track.path[(_target + count - 1) % count]).normalized()
	return track.path[_target] + Vector2(-ahead.y, ahead.x) * LINES[id]
