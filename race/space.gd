extends RefCounted
## How the flat rules become the 3D world: their x and y lie on the ground.

const SCALE := 0.1  # metres per rule unit
const MIDDLE := Vector2(800, 450)


static func to_3d(p: Vector2, height := 0.0) -> Vector3:
	return Vector3((p.x - MIDDLE.x) * SCALE, height, (p.y - MIDDLE.y) * SCALE)


## Turns a model whose nose points along +x to the rules' heading.
static func yaw(angle: float) -> float:
	return -angle
