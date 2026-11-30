extends Camera3D
## The views: chasing the car, onboard above the driver, high above, or the
## whole track.

## Metres behind, metres high, point looked at (metres ahead and high), how fast
## it turns with the car, and the field of view from standing to flat out.
const VIEWS := [
	{"name": "CHASE", "back": 9.0, "high": 3.5, "ahead": 7.0, "aim": -0.2,
		"turn": 6.0, "wide": [60.0, 74.0]},
	{"name": "ONBOARD", "back": 1.0, "high": 2.0, "ahead": 12.0, "aim": 0.1,
		"turn": 22.0, "wide": [72.0, 86.0]},
	{"name": "HIGH"},
	{"name": "MAP"},
]
## Where the high view sits from the car.
const ABOVE := Vector3(0, 36, 24)
const Motion = preload("res://ui/motion.gd")

## The phone asks for less movement, so speed does not widen the view.
var calm := Motion.reduced()

var _view := 0
var _middle := Vector3.ZERO
var _size := Vector2(300, 150)
var _heading := 0.0
var _placed := false


## The ground the track covers, in rule units, for the map view.
func frame_track(bounds: Rect2) -> void:
	_middle = (load("res://race/space.gd") as GDScript).to_3d(bounds.get_center())
	_size = bounds.size * 0.1


func set_view(name: String) -> void:
	for i in VIEWS.size():
		if VIEWS[i].name == name.to_upper():
			_view = i
	_placed = false


func view_name() -> String:
	return VIEWS[_view].name


func next_view() -> void:
	_view = (_view + 1) % VIEWS.size()
	_placed = false


## The next `follow` jumps straight into place.
func restart() -> void:
	_placed = false


## `heading` is the car's angle in the rules; `speed_share` of top speed widens
## the view, which makes speed felt.
func follow(car: Vector3, heading: float, speed_share: float, dt: float) -> void:
	var view: Dictionary = VIEWS[_view]
	near = 0.1
	far = 1400
	if view.name == "HIGH":
		# North stays up, so the view never spins.
		transform = Transform3D(Basis.looking_at(-ABOVE, Vector3.UP), car + ABOVE)
		fov = 45
		return
	if view.name == "MAP":
		fov = 45
		var height := maxf(_size.y / 0.62, _size.x / 1.45) + 20
		transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3.FORWARD),
			_middle + Vector3.UP * height)
		return
	if not _placed:
		_heading = heading
		_placed = true
	# Eased, so a turn of the wheel does not jerk the picture.
	_heading = lerp_angle(_heading, heading, 1 - exp(-view.turn * dt))
	var forward := Vector3(cos(_heading), 0, sin(_heading))
	var eye: Vector3 = car - forward * view.back + Vector3.UP * view.high
	var target: Vector3 = car + forward * view.ahead + Vector3.UP * view.aim
	transform = Transform3D(Basis.looking_at(target - eye, Vector3.UP), eye)
	fov = lerpf(view.wide[0], view.wide[1],
		0.0 if calm else clampf(speed_share, 0, 1))
