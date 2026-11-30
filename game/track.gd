extends RefCounted
## A closed road on the flat ground plane, in rule units (1 unit is 0.1 m).

const WIDTH := 160.0
const WORLD := Vector2(1600, 900)
## The tracks, in the order they are offered.
const NAMES := ["Oval", "Valley", "Corner", "Notch", "Sprint"]
## The middle of the finish line, which stays put when a track is stretched.
const FINISH := Vector2(800, 750)
## How far along each side of a corner its curve begins, and its smoothness.
const BEND_REACH := 150.0
const BEND_STEPS := 16
const PATH_STEP := 40.0

var title: String
## The route's corners in driving order.
var waypoints: PackedVector2Array
var checkpoints: Array[Rect2]
## One curve for each waypoint.
var bends: Array[PackedVector2Array] = []
## The centre line as evenly spaced points, for computer drivers to follow.
var path := PackedVector2Array()
## The ground the road covers.
var bounds := Rect2()
## Centre line of the road: the waypoints with every corner rounded.
var centre := PackedVector2Array()


static func from_file(path: String) -> RefCounted:
	var data: Node = load(path).instantiate()
	var stretch: float = data.stretch
	var route := PackedVector2Array()
	for point: Vector2 in data.waypoints():
		route.append(FINISH + (point - FINISH) * stretch)
	var gates: Array[Rect2] = []
	for gate: Rect2 in data.checkpoints:
		gates.append(Rect2(FINISH + (gate.position - FINISH) * stretch,
			gate.size * stretch))
	var track: RefCounted = (load("res://game/track.gd") as GDScript).new(
		data.title, route, gates, BEND_REACH * stretch)
	data.free()
	return track


## The track called `title`, one of NAMES.
static func named(name: String) -> RefCounted:
	return (load("res://game/track.gd") as GDScript).from_file(
		"res://data/tracks/%s.tscn" % name.to_lower())


func _init(new_title: String, route: PackedVector2Array,
		gates: Array[Rect2], reach := BEND_REACH) -> void:
	title = new_title
	waypoints = route
	checkpoints = gates
	var count := route.size()
	for i in count:
		bends.append(_bend(route[(i + count - 1) % count], route[i],
			route[(i + 1) % count], reach))
	for bend in bends:
		for point in bend:
			# Neighbouring bends can meet in one point.
			if centre.is_empty() or point.distance_to(centre[-1]) > 1:
				centre.append(point)
	if centre[0].distance_to(centre[-1]) <= 1:
		centre.remove_at(centre.size() - 1)
	bounds = Rect2(centre[0], Vector2.ZERO)
	for point in centre:
		bounds = bounds.expand(point)
	bounds = bounds.grow(WIDTH / 2)
	for i in centre.size():
		var from := centre[i]
		var to := centre[(i + 1) % centre.size()]
		var pieces := ceili(from.distance_to(to) / PATH_STEP)
		for piece in pieces:
			path.append(from.lerp(to, float(piece) / pieces))


## The curve that rounds the corner at `corner`.
static func _bend(before: Vector2, corner: Vector2,
		after: Vector2, reach: float) -> PackedVector2Array:
	var from := corner.move_toward(before,
		minf(reach, corner.distance_to(before) / 2))
	var to := corner.move_toward(after,
		minf(reach, corner.distance_to(after) / 2))
	var points := PackedVector2Array()
	for step in BEND_STEPS + 1:
		var t := float(step) / BEND_STEPS
		points.append(from.lerp(corner, t).lerp(corner.lerp(to, t), t))
	return points


## The closest point of the centre line to `p`.
func nearest(p: Vector2) -> Vector2:
	var best := centre[0]
	var best_distance := p.distance_squared_to(best)
	for i in centre.size():
		var point := Geometry2D.get_closest_point_to_segment(
			p, centre[i], centre[(i + 1) % centre.size()])
		var distance := p.distance_squared_to(point)
		if distance < best_distance:
			best = point
			best_distance = distance
	return best


## Whether `p` is at least `margin` inside the road's edge.
func on_road(p: Vector2, margin := 0.0) -> bool:
	return p.distance_to(nearest(p)) <= WIDTH / 2 - margin
