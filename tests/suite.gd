extends RefCounted
## What every test file builds on.

var tree: SceneTree
var failures: Array[String] = []


func check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)


func near(actual: float, wanted: float, tolerance: float, what: String) -> void:
	check(absf(actual - wanted) <= tolerance,
		"%s: %f is not within %f of %f" % [what, actual, tolerance, wanted])
