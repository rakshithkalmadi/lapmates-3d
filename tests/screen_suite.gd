extends "res://tests/suite.gd"
## What tests of whole screens share.

const Profile = preload("res://game/profile.gd")
const Car = preload("res://game/car.gd")

const PATH := "user://test_screens.json"


func open_app(set_up := Callable()) -> Node:
	var app: Node = load("res://ui/app.tscn").instantiate()
	var profile := Profile.new()
	profile.path = PATH
	profile.seen_help = true
	if set_up.is_valid():
		set_up.call(profile)
	app.profile = profile
	tree.root.add_child(app)
	return app


## The visible button whose text starts with `text`, anywhere under `node`.
func button(node: Node, text: String) -> Button:
	for found in node.find_children("*", "Button", true, false):
		if found.is_visible_in_tree() and found.text.begins_with(text):
			return found
	failures.append("no button %s" % text)
	return Button.new()


func press(node: Node, text: String) -> void:
	var found := button(node, text)
	found.pressed.emit()


func shows(node: Node, text: String) -> bool:
	return node.find_children("*", "Label", true, false).any(
		func(label): return label.is_visible_in_tree() and label.text.contains(text))
