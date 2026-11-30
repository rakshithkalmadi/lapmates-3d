extends Node
## The game: keeps the profile and swaps between the menu, the garage, races and
## the screens for racing with friends.

const Profile = preload("res://game/profile.gd")
const Menu = preload("res://ui/menu.gd")
const Garage = preload("res://ui/garage.gd")
const Dialogs = preload("res://ui/dialogs.gd")
const Kit = preload("res://ui/kit.gd")
const Style = preload("res://ui/style.gd")
const Lobby = preload("res://ui/lobby.gd")
const Join = preload("res://ui/join.gd")
const Link = preload("res://net/link.gd")
const Session = preload("res://net/session.gd")
const Shop = preload("res://game/shop.gd")
const ShopDialog = preload("res://ui/shop_dialog.gd")
const BillingClient = preload(
	"res://addons/GodotGooglePlayBilling/BillingClient.gd")

const SAVE := "user://profile.json"

var profile: Profile
var shop: Shop
## The menu or the garage, when no race is on.
var screen: Control
var race: Node
## The connection while hosting or joining friends.
var session: Session
## Where friend races meet.
var port := Link.PORT
## What the menu last set up, kept between races.
var setup := {"track": "Oval", "laps": 3, "rivals": 3}
var _layer := CanvasLayer.new()


func _ready() -> void:
	if profile == null:
		profile = Profile.load_or_import(SAVE)
	var play: Node = null
	if Engine.has_singleton("GodotGooglePlayBilling"):
		play = BillingClient.new()
		add_child(play)
	shop = Shop.new(profile, play)
	shop.start()
	add_child(_layer)
	show_menu()
	if not profile.seen_help:
		Dialogs.help(screen)
		profile.seen_help = true
		profile.save()


func show_menu() -> void:
	_clear()
	screen = Menu.new()
	screen.app = self
	_layer.add_child(screen)


func show_garage() -> void:
	_clear()
	screen = Garage.new()
	screen.app = self
	_layer.add_child(screen)


## Races the computer at `level`; a broken car is offered a repair first.
func start_race(level: int) -> void:
	if profile.health == 0:
		Dialogs.broken_car(screen, profile, func(): start_race(level))
		return
	_clear()
	race = load("res://race/race.tscn").instantiate()
	race.profile = profile
	race.config = setup.merged({"level": level}, true)
	race.left.connect(_leave_race)
	add_child(race)


func host_race() -> void:
	var made := Session.new(Link.host(port), true, _look())
	made.setup = {"track": setup.track, "laps": setup.laps}
	_meet(made)


## `done` runs when the shop is closed.
func show_shop(done: Callable) -> void:
	ShopDialog.open(screen, shop, done)


func show_join() -> void:
	_clear()
	screen = Join.new()
	screen.app = self
	_layer.add_child(screen)


func join_race(address: String) -> void:
	_meet(Session.new(Link.join(address, port), false, _look()))


## Leaves the friends, if any, for the menu, saying why if there is a reason.
func end_session(why := "") -> void:
	if session != null:
		session.close()
		session = null
	show_menu()
	if why != "":
		var box := Kit.dialog(screen, why)
		Kit.button(box, "OK", Kit.close.bind(box), Style.RED)


func _look() -> Dictionary:
	return {"paint": profile.paint, "design": profile.design}


func _meet(made: Session) -> void:
	if made.problem != "":
		made.close()
		end_session(made.problem)
		return
	session = made
	# Put off until the lobby has finished stepping.
	session.race_started.connect(func(): _enter_race.call_deferred())
	_clear()
	screen = Lobby.new()
	screen.app = self
	_layer.add_child(screen)


## The first race of a session; later ones the race screen handles itself.
func _enter_race() -> void:
	if session == null or race != null:
		return
	_clear()
	race = load("res://race/race.tscn").instantiate()
	race.profile = profile
	race.session = session
	race.left.connect(_leave_race)
	add_child(race)


func _leave_race() -> void:
	end_session()


func _process(_delta: float) -> void:
	if session != null and session.problem != "":
		end_session(session.problem)


func _clear() -> void:
	for old: Node in [screen, race]:
		if old != null:
			old.get_parent().remove_child(old)
			old.queue_free()
	screen = null
	race = null


## The phone's back gesture steps back instead of closing the game.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		# A host still alone may need the settings to switch the hotspot on.
		if session != null and (session.players() > 1 if session.is_host
				else session.seat >= 0):
			end_session("Race ended: app went to background")
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if race != null:
			race.pause()
		elif session != null:
			end_session()
		elif screen is Garage or screen is Join:
			show_menu()
		else:
			get_tree().quit()
