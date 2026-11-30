extends Control
## Repairs, upgrades, and car colours and designs, paid for with coins.

const Car = preload("res://game/car.gd")
const Profile = preload("res://game/profile.gd")
const Style = preload("res://ui/style.gd")
const Kit = preload("res://ui/kit.gd")
const CarStage = preload("res://ui/car_stage.gd")

var app: Node
## Looks being tried on the car but not yet paid for; -1 for none.
var _try_paint := -1
var _try_design := -1
var _stage: CarStage
var _offers: VBoxContainer
var _side: VBoxContainer
var _coins: Label
var _note := ""


func preview_look() -> Dictionary:
	return {"paint": _try_paint if _try_paint >= 0 else app.profile.paint,
		"design": _try_design if _try_design >= 0 else app.profile.design}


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
		margin.add_theme_constant_override("margin_" + side, 18)
	var halves := Kit.row(margin, 18)
	var left := Kit.column(halves)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.75
	var top := Kit.row(left, 16)
	Kit.button(top, "BACK", app.show_menu)
	Kit.label(top, "GARAGE", 40)
	_coins = Kit.label(top, "", 28, Color(1, 0.78, 0.15))
	Kit.button(top, "GET COINS", func(): app.show_shop(_refresh), Style.PANEL, 20)
	_stage = CarStage.new()
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_stage)
	_offers = Kit.column(left, 8)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	halves.add_child(scroll)
	_side = Kit.column(scroll, 10)
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_refresh()


func _refresh() -> void:
	var p: Profile = app.profile
	_coins.text = "%d COINS" % p.coins
	var look := preview_look()
	_stage.show_car(look.paint, look.design, p.engine, p.tyres)
	for box: Node in [_offers, _side]:
		for old in box.get_children():
			box.remove_child(old)
			old.queue_free()
	if _note != "":
		Kit.label(_offers, _note, 24, Color(1, 0.6, 0.3))
	if _try_paint >= 0:
		Kit.button(_offers, "BUY %s · %d" % [Profile.PAINTS[_try_paint][0],
			Profile.PAINT_PRICE], _buy.bind(true), Style.RED)
	if _try_design >= 0:
		Kit.button(_offers, "BUY %s · %d" % [Profile.DESIGNS[_try_design],
			Profile.DESIGN_PRICE], _buy.bind(false), Style.RED)
	# Condition first, then what coins buy.
	var health := Kit.row(_side, 12)
	Kit.label(health, "CAR HEALTH %d%%" % p.health, 26,
		Style.RED if p.health <= 40 else Style.GREEN)
	if p.health == 0:
		_scrolls(Kit.button(health, "FREE PATCH-UP", func():
			p.patch_up()
			_saved()))
	var repair := _scrolls(Kit.button(health, "NO DAMAGE" if p.health == 100
		else "REPAIR · %d" % p.repair_cost(), _repair))
	repair.disabled = p.health == 100
	Kit.label(_side, "UPGRADES  ·  used against the computer only", 22, Style.MUTED)
	_part("ENGINE", p.engine, true)
	_part("TYRES", p.tyres, false)
	var best := Car.Spec.new(3, 3)
	var now := Car.Spec.new(p.engine, p.tyres)
	for stat in [["SPEED", now.top_speed(), best.top_speed()],
			["ACCELERATION", now.acceleration(), best.acceleration()],
			["TURNING", now.turn_rate(), best.turn_rate()],
			["WALL GRIP", now.wall_pace(), best.wall_pace()]]:
		_stat(stat[0], stat[1] / stat[2])
	Kit.label(_side, "COLOUR", 22, Style.MUTED)
	_looks(Profile.PAINTS.map(func(item): return item[0]), p.paints, look.paint,
		Profile.PAINT_PRICE, true)
	Kit.label(_side, "DESIGN", 22, Style.MUTED)
	_looks(Profile.DESIGNS, p.designs, look.design, Profile.DESIGN_PRICE, false)


## Buttons inside the scrolling side may start below the screen's edge.
func _scrolls(button: Button) -> Button:
	button.set_meta("scrolls", true)
	return button


func _part(title: String, level: int, of_engine: bool) -> void:
	var line := Kit.row(_side, 12)
	var label := Kit.label(line, "%s %d/3" % [title, level], 26)
	label.custom_minimum_size.x = 190
	var full := level >= Profile.UPGRADE_PRICES.size()
	var made := _scrolls(Kit.button(line, "MAX LEVEL" if full
		else "UPGRADE %s · %d" % [title, Profile.UPGRADE_PRICES[level]],
		_upgrade.bind(of_engine)))
	made.disabled = full


func _stat(title: String, share: float) -> void:
	var line := Kit.row(_side, 12)
	var label := Kit.label(line, title, 20, Style.MUTED)
	label.custom_minimum_size.x = 190
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.value = share * 100
	bar.custom_minimum_size = Vector2(260, 18)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = Style.GREEN
	bar.add_theme_stylebox_override("fill", fill)
	line.add_child(bar)


func _looks(names: Array, owned: Array, chosen: int, price: int,
		paint: bool) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	_side.add_child(flow)
	for i in names.size():
		var text: String = names[i] if i in owned else "%s · %d" % [names[i], price]
		_scrolls(Kit.choice(flow, text, i == chosen, _pick.bind(i, paint), 19))


## An owned look goes on at once; another is only shown.
func _pick(index: int, paint: bool) -> void:
	var p: Profile = app.profile
	var owned := index in (p.paints if paint else p.designs)
	if paint:
		_try_paint = -1 if owned else index
		if owned:
			p.buy_paint(index)
	else:
		_try_design = -1 if owned else index
		if owned:
			p.buy_design(index)
	_note = ""
	_saved()


func _buy(paint: bool) -> void:
	var p: Profile = app.profile
	var price := Profile.PAINT_PRICE if paint else Profile.DESIGN_PRICE
	var index := _try_paint if paint else _try_design
	if p.coins < price:
		_short(price)
		return
	if paint:
		p.buy_paint(index)
		_try_paint = -1
	else:
		p.buy_design(index)
		_try_design = -1
	_note = ""
	_saved()


func _upgrade(of_engine: bool) -> void:
	var p: Profile = app.profile
	var price: int = Profile.UPGRADE_PRICES[p.engine if of_engine else p.tyres]
	if not p.upgrade(of_engine):
		_short(price)
		return
	_note = ""
	_saved()


func _repair() -> void:
	var p: Profile = app.profile
	if not p.repair():
		_short(p.repair_cost())
		return
	_note = ""
	_saved()


func _short(price: int) -> void:
	_note = "You need %d more coins" % (price - app.profile.coins)
	_refresh()


func _saved() -> void:
	app.profile.save()
	_refresh()
