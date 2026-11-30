extends "res://tests/screen_suite.gd"

const Shop = preload("res://game/shop.gd")

const SHOP_PATH := "user://test_shop.json"


## Stands in for Google Play, answering with the plugin's own shapes.
class FakePlay:
	extends Node
	signal connected
	signal disconnected
	signal connect_error(code: int, why: String)
	signal query_product_details_response(response: Dictionary)
	signal query_purchases_response(response: Dictionary)
	signal on_purchase_updated(response: Dictionary)

	var answering := true
	var asked_for := []
	var bought := []
	var consumed := []
	var owned := []  # paid for and not yet consumed
	var buy_code := 0
	## What the saved profile held when each purchase was consumed.
	var saved_then := []

	func start_connection() -> void:
		pass

	func is_ready() -> bool:
		return answering

	func get_connection_state() -> int:
		return 2 if answering else 0

	func query_purchases(_type: int) -> void:
		query_purchases_response.emit({"response_code": 0, "purchases": owned})

	func query_product_details(ids: PackedStringArray, _type: int) -> void:
		asked_for = Array(ids)
		var found := []
		for id in ["coins_1500", "coins_250", "coins_700"]:
			found.append({"product_id": id, "one_time_purchase_offer_details_list":
				[{"formatted_price": "price of " + id}]})
		query_product_details_response.emit({"response_code": 0,
			"product_details": found})

	func purchase(id: String) -> Dictionary:
		bought.append(id)
		return {"response_code": buy_code}

	func consume_purchase(token: String) -> void:
		saved_then.append(FileAccess.get_file_as_string("user://test_shop.json"))
		consumed.append(token)


func paid(token: String, product := "coins_700", state := 1) -> Dictionary:
	return {"purchase_token": token, "product_ids": [product],
		"purchase_state": state, "quantity": 1}


func shop_with(play: Node, path := SHOP_PATH) -> Shop:
	DirAccess.remove_absolute(SHOP_PATH)
	var profile := Profile.new()
	profile.path = path
	var shop := Shop.new(profile, play)
	shop.start()
	return shop


func test_a_purchase_is_saved_before_play_forgets_it() -> Variant:
	var play := FakePlay.new()
	var shop := shop_with(play)
	play.on_purchase_updated.emit({"response_code": 0, "purchases": [paid("a")]})
	check(shop.profile.coins == 700 and play.consumed == ["a"], "paid and consumed")
	var then: Dictionary = JSON.parse_string(play.saved_then[0])
	check(int(then.coins) == 700 and then.bought == ["a"], "saved first: %s" % then)
	check(shop.message == "700 coins added", shop.message)
	play.free()
	return true


func test_the_same_purchase_is_never_paid_twice() -> Variant:
	var play := FakePlay.new()
	var shop := shop_with(play)
	play.owned = [paid("b", "coins_250")]
	shop.recover()
	shop.recover()
	check(shop.profile.coins == 250, "once: %d" % shop.profile.coins)
	check(play.consumed == ["b", "b"], "but consumed until Play forgets it")
	play.free()
	return true


func test_nothing_is_consumed_if_the_coins_cannot_be_saved() -> Variant:
	var play := FakePlay.new()
	var shop := shop_with(play, "user://no_such_folder/profile.json")
	play.on_purchase_updated.emit({"response_code": 0, "purchases": [paid("c")]})
	check(play.consumed.is_empty(), "kept on Play")
	shop.profile.path = SHOP_PATH
	play.owned = [paid("c")]
	shop.recover()
	check(shop.profile.coins == 700 and play.consumed == ["c"], "later, once")
	play.free()
	return true


func test_unfinished_unknown_and_failed_purchases_pay_nothing() -> Variant:
	var play := FakePlay.new()
	var shop := shop_with(play)
	play.on_purchase_updated.emit({"response_code": 0,
		"purchases": [paid("d", "coins_700", 2)]})
	check(shop.message.begins_with("Payment pending"), shop.message)
	play.owned = [paid("e", "coins_700", 0), paid("f", "gems"), {}]
	shop.recover()
	play.on_purchase_updated.emit({"response_code": 6})
	check(shop.message == "The purchase did not go through.", shop.message)
	play.on_purchase_updated.emit({"response_code": 1})
	check(shop.message == "", "cancelling says nothing")
	check(shop.profile.coins == 0 and play.consumed.is_empty(), "nothing")
	play.free()
	return true


func test_packs_are_listed_cheapest_first_or_not_at_all() -> Variant:
	var play := FakePlay.new()
	var shop := shop_with(play)
	check(shop.products == null, "not asked yet")
	shop.load_packs()
	check(play.asked_for == ["coins_250", "coins_700", "coins_1500"], "asked")
	check(shop.products.map(func(p): return p.coins) == [250, 700, 1500], "order")
	check(shop.products[0].price == "price of coins_250", "price")
	play.answering = false
	shop.load_packs()
	check(shop.products == null, "waiting for Play")
	play.connect_error.emit(3, "no billing")
	check(shop.products == [], "unavailable")
	play.answering = true
	play.connected.emit()
	check(shop.products.size() == 3, "there once Play answers")
	var none := Shop.new(Profile.new(), null)
	none.start()
	none.load_packs()
	check(none.products == [], "no Google Play at all")
	play.free()
	return true


func test_coins_are_bought_from_the_menu_and_garage() -> Variant:
	var app := open_app()
	var play := FakePlay.new()
	app.add_child(play)
	app.shop = Shop.new(app.profile, play)
	app.shop.start()
	press(app, "GET COINS")
	check(shows(app, "250 COINS") and shows(app, "Uninstalling"), "packs")
	press(app, "price of coins_700")
	check(play.bought == ["coins_700"], "asked Play")
	play.on_purchase_updated.emit({"response_code": 0, "purchases": [paid("g")]})
	check(shows(app, "700 coins added"), "said so")
	press(app, "CLOSE")
	check(shows(app, "700 COINS"), "menu shows them")
	app.show_garage()
	press(app, "GET COINS")
	check(shows(app, "price of") or button(app, "price of coins_250") != null, "here too")
	app.free()
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(SHOP_PATH)
	return true


func test_without_play_the_shop_says_why() -> Variant:
	var app := open_app()
	press(app, "GET COINS")
	check(shows(app, "The shop is not available"), "explained")
	press(app, "CLOSE")
	app.free()
	return true
