@tool
extends Path2D
## One track. Open its scene in the editor and drag the curve's points to
## reshape it; the corners are rounded automatically.

@export var title := ""
## How many times longer than the drawn curve the track is raced, stretched
## around the finish line. The road keeps its width.
@export var stretch := 2.5
## Gates across the road, passed in order; the first is the finish.
@export var checkpoints: Array[Rect2] = []


func waypoints() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in curve.point_count:
		points.append(curve.get_point_position(i))
	return points
