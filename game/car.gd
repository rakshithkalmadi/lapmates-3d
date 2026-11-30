extends RefCounted
## A car's place and speed, and how it moves. Same numbers as the 2D game.

const Track = preload("res://game/track.gd")

const MAX_SPEED := 420.0
const HALF_WIDTH := 16.0
const ACCELERATION := 300.0
const BRAKING := 600.0
const COASTING := 250.0  # slowing to a lower throttle
const TURN_RATE := 2.8  # radians per second
## A hit counts as head-on above this share of the heading pointing into the wall.
const HEAD_ON := 0.75
const WALL_PACE := 0.4  # share of top speed left when sliding along a wall
const WALL_BRAKING := 1200.0
## Nitro: this much faster than top speed, and harder acceleration.
const BOOST_FACTOR := 1.35
const BOOST_ACCELERATION := 900.0
## No car, however upgraded and boosted, goes faster.
const FASTEST := MAX_SPEED * 1.6


class Controls:
	var left: bool
	var right: bool
	var brake: bool
	## The share of top speed asked for, 0 to 1.
	var throttle: float
	## The nitro button is down.
	var nitro: bool

	func _init(steer_left := false, steer_right := false, braking := false,
			speed := 1.0, boost := false) -> void:
		left = steer_left
		right = steer_right
		brake = braking
		throttle = speed
		nitro = boost


## How a car performs with its upgrades; with none it is the standard car.
class Spec:
	## Upgrade levels, 0 to 3.
	var engine: int
	var tyres: int

	func _init(engine_level := 0, tyre_level := 0) -> void:
		engine = engine_level
		tyres = tyre_level

	func top_speed() -> float:
		return MAX_SPEED * (1 + 0.05 * engine)

	func acceleration() -> float:
		return ACCELERATION * (1 + 0.10 * engine)

	func turn_rate() -> float:
		return TURN_RATE * (1 + 0.08 * tyres)

	## Share of top speed left to a car sliding along a wall.
	func wall_pace() -> float:
		return WALL_PACE + 0.10 * tyres


var pos: Vector2
## Radians; 0 points along x, positive turns towards y.
var angle: float
var speed: float


func _init(start := Vector2.ZERO, heading := 0.0, initial := 0.0) -> void:
	pos = start
	angle = heading
	speed = initial


## A damaged car is slower: 80% of top speed with no health left.
static func top_speed_at(health: int, full := MAX_SPEED) -> float:
	return full * (0.8 + 0.2 * health / 100.0)


## Moves the car on by `dt` seconds. `on_move` sees every sub-step position, so
## nothing is skipped in a long frame. `on_wall` hears each sub-step that meets a
## wall: whether head-on, and the speed into it. Says whether a wall was met.
func step(input: Controls, dt: float, track: Track, on_move := Callable(),
		spec: Spec = null, top := -1.0, boosting := false,
		on_wall := Callable()) -> Dictionary:
	if spec == null:
		spec = Spec.new()
	if top < 0:
		top = spec.top_speed()
	var result := {"touching": false, "hit_head_on": false}
	var remaining := minf(dt, 0.25)  # a stalled frame must not fling the car
	while remaining > 0.000001:
		var slice := minf(remaining, 1.0 / 60)
		remaining -= slice
		var wanted := top * (BOOST_FACTOR if boosting else input.throttle)
		if input.brake:
			speed = maxf(0, speed - BRAKING * slice)
		elif speed < wanted:
			var push := BOOST_ACCELERATION if boosting else spec.acceleration()
			speed = minf(wanted, speed + push * slice)
		else:
			speed = maxf(wanted, speed - COASTING * slice)
		angle += (int(input.right) - int(input.left)) * spec.turn_rate() * slice
		var next := pos + Vector2.from_angle(angle) * speed * slice
		if track.on_road(next, HALF_WIDTH):
			pos = next
		else:
			var near: Vector2 = track.nearest(next)
			var out := (next - near).normalized()
			var into := Vector2.from_angle(angle).dot(out)
			result.touching = true
			if on_wall.is_valid():
				on_wall.call(into > HEAD_ON, speed * into)
			if into > HEAD_ON:
				result.hit_head_on = true
				speed = 0  # turning still works, so no car gets stuck
			else:
				# Slide: stay just inside the wall, slowly. The wall never steers
				# the car, so riding it cannot replace steering.
				pos = near + out * (Track.WIDTH / 2 - HALF_WIDTH - 0.01)
				speed = minf(speed, maxf(spec.top_speed() * spec.wall_pace(),
					speed - WALL_BRAKING * slice))
		if on_move.is_valid():
			on_move.call(pos)
	return result
