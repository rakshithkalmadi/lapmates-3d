extends Control
## The front page: your car and coins on the left, setting up a race on the right.

const Track = preload("res://game/track.gd")
const Rules = preload("res://game/rules.gd")
const Style = preload("res://ui/style.gd")
const Kit = preload("res://ui/kit.gd")
const Hud = preload("res://ui/hud.gd")
const CarStage = preload("res://ui/car_stage.gd")
const Dialogs = preload("res://ui/dialogs.gd")

const LEVELS := [["EASY", Color(0.1, 0.5, 0.2)], ["MEDIUM", Color(0.75, 0.5, 0.0)],
	["HARD", Color(0.75, 0.05, 0.05)]]

var app: Node
var _setup_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.09, 0.1, 0.13)
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	var halves := Kit.row(margin, 22)
	var home := Kit.column(halves, 10)
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.size_flags_stretch_ratio = 0.8
	var title := Kit.row(home, 14)
	Kit.label(title, "LAPMATES", 56)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(space)
	Kit.label(title, "%d COINS" % app.profile.coins, 28, Color(1, 0.78, 0.15))
	Kit.button(title, "GET COINS", func(): app.show_shop(app.show_menu), Style.PANEL,
		20)
	var stage := CarStage.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	home.add_child(stage)
	var p = app.profile
	stage.show_car(p.paint, p.design, p.engine, p.tyres)
	var tools := Kit.row(home)
	for item in [["GARAGE" if p.health == 100 else "GARAGE  %d%%" % p.health,
			app.show_garage],
			["SETTINGS", func(): Dialogs.settings(self, app.profile)],
			["HOW TO PLAY", func(): Dialogs.help(self)]]:
		var made := Kit.button(tools, item[0], item[1])
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var race := Kit.panel(halves)
	race.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_setup_box = Kit.column(race, 12)
	_build_setup()


func _build_setup() -> void:
	for old in _setup_box.get_children():
		_setup_box.remove_child(old)
		old.queue_free()
	var setup: Dictionary = app.setup
	Kit.label(_setup_box, "RACE THE COMPUTER", 30)
	var tracks := Kit.row(_setup_box, 8)
	for title: String in Track.NAMES:
		_pick(tracks, title, "track", title)
	var laps := Kit.row(_setup_box, 8)
	for count: int in Rules.LAP_CHOICES:
		_pick(laps, "%d LAP%s" % [count, "" if count == 1 else "S"], "laps", count)
	var rivals := Kit.row(_setup_box, 8)
	for count in range(1, 5):
		_pick(rivals, "%d RIVAL%s" % [count, "" if count == 1 else "S"], "rivals",
			count)
	var best_race: int = app.profile.best_race_for(setup.track, setup.laps)
	var best_lap: int = app.profile.best_lap_for(setup.track)
	var times := "NO BEST TIME YET" if best_lap < 0 \
		else "BEST LAP %s" % Hud.clock(best_lap / 1000.0)
	if best_race >= 0:
		times += "   RACE %s" % Hud.clock(best_race / 1000.0)
	Kit.label(_setup_box, times, 20, Style.MUTED)
	var levels := Kit.row(_setup_box, 10)
	for i in LEVELS.size():
		var pay: float = Rules.PAYOUT[i]
		var shown := str(int(pay)) if pay == floor(pay) else str(pay)
		var made := Kit.button(levels, "%s\n%s× COINS" % [LEVELS[i][0], shown],
			app.start_race.bind(i), LEVELS[i][1], 24)
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.custom_minimum_size.y = 96
	Kit.label(_setup_box, "RACE WITH FRIENDS  ·  UP TO 5 ON ONE WI-FI", 22)
	var friends := Kit.row(_setup_box, 10)
	for item in [["HOST A RACE", app.host_race], ["JOIN A RACE", app.show_join]]:
		var made := Kit.button(friends, item[0], item[1])
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _pick(parent: Node, text: String, key: String, value: Variant) -> void:
	var made := Kit.choice(parent, text, app.setup[key] == value, func():
		app.setup[key] = value
		_build_setup(), 19)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
