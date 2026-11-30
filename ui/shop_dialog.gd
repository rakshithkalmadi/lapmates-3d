extends VBoxContainer
## The coin packs on sale, kept up to date as Google Play answers.

const Shop = preload("res://game/shop.gd")
const Style = preload("res://ui/style.gd")
const Kit = preload("res://ui/kit.gd")

const GOLD := Color(1, 0.78, 0.15)

var shop: Shop
var closed: Callable


## `done` runs after the box is closed, so coin counts behind it can catch up.
static func open(over: Node, what: Shop, done: Callable) -> void:
	var box := Kit.dialog(over, "GET COINS")
	var list: VBoxContainer = load("res://ui/shop_dialog.gd").new()
	list.shop = what
	list.closed = func():
		Kit.close(box)
		done.call()
	box.add_child(list)


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size.x = 620
	shop.changed.connect(_build)
	shop.load_packs()
	_build()


func _build() -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	_line("You have %d coins" % shop.profile.coins, 24, GOLD)
	if shop.products == null:
		_line("Asking Google Play…", 22, Style.MUTED)
	elif shop.products.is_empty():
		_line("The shop is not available. It works when the game is installed from"
			+ " Google Play and the phone is online.", 22, Style.MUTED)
	else:
		for pack: Dictionary in shop.products:
			var row := Kit.row(self, 14)
			var name := Kit.label(row, "%d COINS" % pack.coins, 28)
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			Kit.button(row, pack.price, shop.buy.bind(pack.id), Style.RED) \
				.custom_minimum_size.x = 220
	if shop.message != "":
		_line(shop.message, 24, Color.WHITE)
	_line("Coins are kept on this phone. Uninstalling the game removes them.", 18,
		Style.MUTED)
	Kit.button(self, "CLOSE", func(): closed.call())


func _line(text: String, size: int, colour: Color) -> void:
	var made := Kit.label(self, text, size, colour)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
