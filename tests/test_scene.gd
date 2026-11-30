extends "res://tests/suite.gd"

const Track = preload("res://game/track.gd")
const Space = preload("res://race/space.gd")
const Circuit = preload("res://race/circuit.gd")
const ChaseCamera = preload("res://race/chase_camera.gd")

var track: Track = Track.from_file("res://data/tracks/oval.tscn")


func test_the_rules_plane_becomes_the_ground() -> Variant:
	check(Space.to_3d(Vector2(800, 450)) == Vector3.ZERO, "centre")
	check(Space.to_3d(Vector2(900, 550), 2).is_equal_approx(Vector3(10, 2, 10)),
		"ten units to the metre")
	for angle in [0.0, 0.7, PI / 2, -2.5]:
		var nose := Basis(Vector3.UP, Space.yaw(angle)) * Vector3.RIGHT
		check(nose.is_equal_approx(Vector3(cos(angle), 0, sin(angle))),
			"heading %f gives %s" % [angle, nose])
	return true


func test_the_road_is_sixteen_metres_wide_all_the_way_round() -> Variant:
	var mesh := Circuit.ribbon(track.centre, -80, 80, 0, 0)
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(points.size() == (track.centre.size() + 1) * 2, "one pair per point")
	for i in range(0, points.size(), 2):
		near(points[i].distance_to(points[i + 1]), 16, 0.05, "width")
		var middle := (points[i] + points[i + 1]) / 2
		check(middle.distance_to(Space.to_3d(
			track.centre[(i / 2) % track.centre.size()])) < 0.05, "centred")
	return true


func test_an_open_strip_does_not_close_the_loop() -> Variant:
	var line := PackedVector2Array([Vector2(0, 0), Vector2(100, 0), Vector2(200, 0)])
	var mesh := Circuit.ribbon(line, -10, 10, 0, 0, false)
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(points.size() == 6, "three pairs: %d" % points.size())
	return true


func clear_of_road(p: Vector2, by: float) -> bool:
	return p.distance_to(track.nearest(p)) >= Track.WIDTH / 2 + by


func test_trees_and_tyre_stacks_stay_off_the_road() -> Variant:
	var trees := Circuit.trees(track)
	check(trees.size() > 80, "woods: %d" % trees.size())
	for tree_at in trees:
		check(clear_of_road(tree_at, 60), "tree %s" % tree_at)
		for area in Circuit.buildings(track):
			check(not area.grow(15).has_point(tree_at), "tree in %s" % area)
	var stacks := Circuit.tyre_stacks(track)
	check(stacks.size() > 40, "barriers: %d" % stacks.size())
	for stack in stacks:
		check(clear_of_road(stack, 6), "tyres %s" % stack)
	return true


func test_the_gantry_has_five_lights_that_light_in_turn() -> Variant:
	var circuit := Circuit.new()
	circuit.build(track)
	for count in [0, 3, 5]:
		circuit.show_lights(count)
		check(circuit.lights_shown() == count, "%d lamps lit" % count)
	circuit.free()
	return true


func test_the_chase_camera_rides_behind_and_above() -> Variant:
	for eighth in 8:
		var angle := eighth * PI / 4
		var camera := ChaseCamera.new()
		var car := Vector3(5, 0, -3)
		var forward := Vector3(cos(angle), 0, sin(angle))
		camera.follow(car, angle, 0.5, 1.0 / 60)
		var back := camera.transform.origin - car
		check(back.dot(forward) < -7, "behind %d" % eighth)
		check(back.y > 2.4, "above %d" % eighth)
		var view := -camera.transform.basis.z
		check(view.dot(forward) > 0.85, "looking ahead %d" % eighth)
		check(view.dot((car - camera.transform.origin).normalized()) > 0.85,
			"car in view %d" % eighth)
		camera.free()
	return true


func test_the_onboard_camera_sits_above_the_driver() -> Variant:
	var camera := ChaseCamera.new()
	camera.next_view()
	check(camera.view_name() == "ONBOARD", camera.view_name())
	camera.follow(Vector3.ZERO, 0, 0.5, 1.0 / 60)
	var eye := camera.transform.origin
	check(eye.x < 0 and eye.x > -2 and eye.y > 1.4 and eye.y < 2.4, "eye %s" % eye)
	check((-camera.transform.basis.z).x > 0.9, "looking ahead")
	camera.next_view()
	check(camera.view_name() == "HIGH", "next")
	camera.follow(Vector3(5, 0, 5), 1.0, 0.5, 1.0 / 60)
	check(camera.transform.origin.y > 25, "high above")
	camera.next_view()
	camera.frame_track(Rect2(-1000, -1000, 3000, 1600))
	camera.follow(Vector3.ZERO, 0, 0, 1.0 / 60)
	check(camera.transform.origin.y > 150, "the whole track")
	camera.next_view()
	check(camera.view_name() == "CHASE", "and back")
	camera.free()
	return true


func test_the_camera_swings_round_smoothly() -> Variant:
	var camera := ChaseCamera.new()
	camera.follow(Vector3.ZERO, 0, 0, 1.0 / 60)
	camera.follow(Vector3.ZERO, PI / 2, 0, 1.0 / 60)
	var view := -camera.transform.basis.z
	check(view.x > 0.8 and view.z > 0.02, "only part of the way: %s" % view)
	camera.free()
	return true


func test_the_race_scene_builds_and_runs() -> Variant:
	var race: Node = load("res://race/race.tscn").instantiate()
	tree.root.add_child(race)
	race._process(1.0 / 60)
	check(race.models.size() == 5 and race.camera != null, "cars and camera")
	race.free()
	return true


func test_a_car_is_cheap_to_draw() -> Variant:
	var model: Node = load("res://race/car_model.gd").new()
	model.build(Color.RED, Color.WHITE)
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	check(meshes.size() <= 26, "%d separate meshes" % meshes.size())
	var box := AABB()
	for node in meshes:
		if not node.get_parent().visible:
			continue  # the nitro flames, out only while boosting
		var at: Transform3D = node.transform
		var parent: Node = node.get_parent()
		while parent != model:
			at = parent.transform * at
			parent = parent.get_parent()
		var part: AABB = at * node.mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	check(box.size.x > 5.4 and box.size.x < 6.4, "length %f" % box.size.x)
	check(box.size.z > 3.0 and box.size.z <= 3.35, "width %f" % box.size.z)
	model.free()
	return true


func test_less_motion_is_respected_when_the_phone_asks_for_it() -> Variant:
	var camera := ChaseCamera.new()
	camera.calm = true
	camera.follow(Vector3.ZERO, 0, 1.0, 1.0 / 60)
	check(camera.fov == 60.0, "the view does not widen: %f" % camera.fov)
	camera.free()
	var stage: Node = load("res://ui/car_stage.gd").new()
	stage.calm = true
	var before: float = stage._stand.rotation.y
	stage._process(1.0)
	check(stage._stand.rotation.y == before, "the car stays still")
	stage.calm = false
	stage._process(1.0)
	check(stage._stand.rotation.y != before, "and turns otherwise")
	stage.free()
	return true
