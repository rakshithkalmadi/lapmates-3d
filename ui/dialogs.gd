extends RefCounted
## The boxes that open over a screen: settings, help and a broken car.

const Profile = preload("res://game/profile.gd")
const Style = preload("res://ui/style.gd")
const Kit = preload("res://ui/kit.gd")

const VIEW_NAMES := {"chase": "CHASE", "onboard": "ONBOARD", "high": "HIGH",
	"map": "MAP"}
const TIPS := [
	["STEER", "Hold an arrow. Slide your thumb to change direction."],
	["SPEED", "Slide the lever up to go faster. It stays where you leave it."],
	["BRAKE", "Slow down before tight bends."],
	["NITRO", "It charges as you drive. From 15%, tap to burn what you have."],
	["WALLS", "Hits damage your car; at 0% it breaks down. Repair it in the Garage."],
	["WIN", "Finish first. Every lap pays coins, more the higher you cross the line."],
	["GARAGE", "Coins buy engine and tyre upgrades, and new looks."],
	["CAMERA", "The CAM button goes round chase, onboard, high and map views."],
]


## Sound, music, vibration and the camera, saved as they change. `changed` runs
## after each change.
static func settings(over: Node, profile: Profile,
		changed := Callable()) -> void:
	var box := Kit.dialog(over, "SETTINGS")
	settings_rows(box, profile, changed)
	var last := Kit.row(box, 10)
	var done := Kit.button(last, "DONE", Kit.close.bind(box), Style.RED)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL


static func settings_rows(box: VBoxContainer, profile: Profile,
		changed := Callable()) -> void:
	var rows := Kit.column(box, 8)
	var fill := func(again: Callable):
		for old in rows.get_children():
			rows.remove_child(old)
			old.queue_free()
		var after := func():
			profile.save()
			if changed.is_valid():
				changed.call()
			again.call(again)
		var switches := Kit.row(rows, 8)
		for key in ["sound", "music", "vibration"]:
			var on: bool = profile.get(key)
			var made := Kit.choice(switches,
				"%s: %s" % [key.to_upper(), "ON" if on else "OFF"], on, func():
					profile.set(key, not on)
					after.call(), 20)
			made.custom_minimum_size.x = 200
		Kit.button(rows, "CAMERA: %s" % VIEW_NAMES[profile.view], func():
			var views := Profile.VIEWS
			profile.view = views[(views.find(profile.view) + 1) % views.size()]
			after.call(), Style.PANEL, 20)
	fill.call(fill)


static func help(over: Node) -> void:
	var box := Kit.dialog(over, "HOW TO PLAY")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for tip in TIPS:
		var cell := Kit.column(grid, 0)
		Kit.label(cell, tip[0], 20, Color(1, 0.35, 0.3))
		var text := Kit.label(cell, tip[1], 19, Style.MUTED)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 520
	Kit.button(box, "GOT IT", Kit.close.bind(box), Style.RED)


## Offers to get a broken car going again, then runs `fixed`.
static func broken_car(over: Node, profile: Profile, fixed: Callable) -> void:
	var box := Kit.dialog(over, "Your car is broken")
	Kit.label(box, "Patch it up for free, or repair it fully for coins. You have %d."
		% profile.coins, 22, Style.MUTED)
	var choices := Kit.row(box, 10)
	var apply := func(how: Callable):
		how.call()
		profile.save()
		Kit.close(box)
		fixed.call()
	Kit.button(choices, "NOT NOW", Kit.close.bind(box))
	var repair := Kit.button(choices, "REPAIR · %d" % profile.repair_cost(),
		func(): apply.call(profile.repair))
	repair.disabled = profile.coins < profile.repair_cost()
	Kit.button(choices, "FREE PATCH-UP TO %d%%" % Profile.PATCH_HEALTH,
		func(): apply.call(profile.patch_up), Style.RED)
