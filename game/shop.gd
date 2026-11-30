extends RefCounted
## Coins bought through Google Play.
##
## shortcut: with no server, purchases are trusted as the phone reports them;
## verify them on a server before selling anything worth faking.

## The packs, the message or the coins changed.
signal changed

const Profile = preload("res://game/profile.gd")

## Coin packs by Google Play product ID. Prices are set in Play Console.
const PACKS := {"coins_250": 250, "coins_700": 700, "coins_1500": 1500}
# The Play Billing plugin's numbers.
const IN_APP := 0
const OK_CODE := 0
const CANCELLED := 1
const ALREADY_OWNED := 7
const PURCHASED := 1
const PENDING := 2
const CONNECTING := 1

var profile: Profile
## Null until Google Play answers; empty if nothing can be sold. Each is
## {id, coins, price}.
var products: Variant = null
## What last happened to a purchase.
var message := ""

## The billing plugin's client, or null where there is no Google Play.
var _play: Node
var _wanted := false


func _init(owner: Profile, play: Node) -> void:
	profile = owner
	_play = play


## Listens for purchases for as long as the game runs, and asks again for
## anything paid for but not yet handed over.
func start() -> void:
	if _play == null:
		return
	_play.connected.connect(_connected)
	_play.connect_error.connect(func(_code, _why): _unavailable())
	_play.disconnected.connect(_unavailable)
	_play.query_product_details_response.connect(_listed)
	_play.query_purchases_response.connect(_owned)
	_play.on_purchase_updated.connect(_updated)
	_play.start_connection()


func recover() -> void:
	if _play != null and _play.is_ready():
		_play.query_purchases(IN_APP)


## Fetches the packs and their local prices.
func load_packs() -> void:
	message = ""
	products = null
	_wanted = true
	if _play == null:
		products = []
	elif _play.is_ready():
		_connected()
	elif _play.get_connection_state() != CONNECTING:
		_play.start_connection()
	changed.emit()


## Opens Google Play's payment sheet; the result arrives by itself.
func buy(id: String) -> void:
	# Consumed in _pay_out, only after the coins are saved.
	var result: Dictionary = _play.purchase(id)
	var code: int = result.get("response_code", OK_CODE)
	if code == ALREADY_OWNED:
		recover()
	elif code != OK_CODE and code != CANCELLED:
		message = "The purchase could not start."
		changed.emit()


func _connected() -> void:
	recover()
	if _wanted:
		_play.query_product_details(PackedStringArray(PACKS.keys()), IN_APP)


func _unavailable() -> void:
	if products == null:
		products = []
		changed.emit()


func _listed(response: Dictionary) -> void:
	var found := []
	for item: Dictionary in response.get("product_details", []):
		var id: String = item.get("product_id", "")
		var offers: Array = item.get("one_time_purchase_offer_details_list", [])
		if PACKS.has(id) and not offers.is_empty():
			found.append({"id": id, "coins": PACKS[id],
				"price": str(offers[0].get("formatted_price", ""))})
	found.sort_custom(func(a, b): return a.coins < b.coins)
	products = found
	changed.emit()


func _owned(response: Dictionary) -> void:
	for purchase: Dictionary in response.get("purchases", []):
		_pay_out(purchase)
	changed.emit()


func _updated(response: Dictionary) -> void:
	var code: int = response.get("response_code", -1)
	if code == CANCELLED:
		message = ""
	elif code == ALREADY_OWNED:
		recover()
	elif code != OK_CODE:
		message = "The purchase did not go through."
	_owned(response)


## Adds the coins, saves them, then lets Play forget the purchase.
func _pay_out(purchase: Dictionary) -> void:
	var coins := 0
	for id: String in purchase.get("product_ids", []):
		coins += PACKS.get(id, 0) * int(purchase.get("quantity", 1))
	var token: String = purchase.get("purchase_token", "")
	if coins == 0 or token == "":
		return
	var paid: int = purchase.get("purchase_state", 0)
	if paid == PENDING:
		message = "Payment pending. The coins arrive once it clears."
	if paid != PURCHASED:
		return
	if not token in profile.bought:
		profile.bought.append(token)
		profile.coins += coins
		message = "%d coins added" % coins
	if profile.save():
		_play.consume_purchase(token)
