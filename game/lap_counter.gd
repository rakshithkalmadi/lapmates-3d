extends RefCounted
## Counts laps by the gates passed in order.

const Track = preload("res://game/track.gd")

var track: Track
## Laps in this race.
var total: int
## Completed laps.
var lap := 0
## Index of the gate to reach next.
var next := 1


func _init(on: Track, laps: int) -> void:
	track = on
	total = laps


## Gates passed since the start; larger is further round.
func progress() -> int:
	return lap * track.checkpoints.size() + posmod(next - 1, track.checkpoints.size())


func finished() -> bool:
	return lap >= total


func update(p: Vector2) -> void:
	if finished() or not track.checkpoints[next].has_point(p):
		return
	if next == 0:
		lap += 1
	next = (next + 1) % track.checkpoints.size()
