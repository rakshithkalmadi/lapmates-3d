extends Node3D
## One race on screen: the rules move the cars, this draws them, and keeps the
## player's coins, damage and records.

## The player has left for the menu.
signal left

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const RaceState = preload("res://game/race_state.gd")
const Profile = preload("res://game/profile.gd")
const Space = preload("res://race/space.gd")
const Circuit = preload("res://race/circuit.gd")
const CarModel = preload("res://race/car_model.gd")
const ChaseCamera = preload("res://race/chase_camera.gd")
const RaceAudio = preload("res://race/race_audio.gd")
const TouchControls = preload("res://ui/touch_controls.gd")
const Hud = preload("res://ui/hud.gd")
const Kit = preload("res://ui/kit.gd")
const Style = preload("res://ui/style.gd")
const Dialogs = preload("res://ui/dialogs.gd")
const Results = preload("res://ui/results.gd")
const Rules = preload("res://game/rules.gd")
const Session = preload("res://net/session.gd")

## Cars nearer the camera than this, in metres, would fill the screen.
const CAMERA_ROOM := 7.0
const LOW_SCALE := 0.7  # share of the screen's pixels drawn on low graphics
## How much larger cars are drawn when the whole track is in view.
const MAP_SIZE := 3.5
## Body and trim for each computer driver; invented colour schemes.
const LIVERIES := {
	"KAI": [Color(0.02, 0.16, 0.55), Color(0.95, 0.75, 0.05)],
	"REN": [Color(0.9, 0.38, 0.02), Color(0.03, 0.03, 0.04)],
	"OTO": [Color(0.02, 0.45, 0.33), Color(0.92, 0.93, 0.94)],
	"ZED": [Color(0.8, 0.82, 0.85), Color(0.02, 0.55, 0.7)],
}

## Whose coins, car and settings these are.
var profile: Profile
## Set for a race with friends: it runs the race, and `config` is not used.
var session: Session
## track (its name), laps, rivals and level.
var config := {"track": "Oval", "laps": 3, "rivals": 4, "level": 1}
var track: Track
var state: RaceState
var circuit: Circuit
## A car on screen for each driver, by code.
var models := {}
var camera: ChaseCamera
var sun: DirectionalLight3D
var world: WorldEnvironment
var touch: TouchControls
var hud: Hud
var audio: RaceAudio
var paused := false

var _screen := CanvasLayer.new()
var _health := 100  # as last saved
var _records := {}
var _pause_box: VBoxContainer
var _results: VBoxContainer
var _rematch: Button  # the host's, in the results


func _ready() -> void:
	if profile == null:
		profile = Profile.new()
	world = Circuit.daylight()
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.25
	sun.rotation = Vector3(-0.78, 0.9, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70
	add_child(sun)
	camera = ChaseCamera.new()
	camera.set_view(profile.view)
	add_child(camera)
	camera.make_current()
	add_child(_screen)
	touch = TouchControls.new()
	_screen.add_child(touch)
	hud = Hud.new()
	_screen.add_child(hud)
	hud.pause_asked.connect(pause)
	hud.graphics_asked.connect(_toggle_graphics)
	hud.view_asked.connect(_next_view)
	hud.view.text = "CAM: " + camera.view_name()
	audio = RaceAudio.new()
	add_child(audio)
	if session != null:
		session.race_started.connect(restart)
		session.lap_paid.connect(_paid)
	restart()


func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0


func restart() -> void:
	_close_dialogs()
	if session != null:
		state = session.state
	else:
		state = RaceState.new(Track.named(config.track), config.laps, config.rivals,
			config.level, profile.engine, profile.tyres, profile.health)
		state.lap_paid.connect(_paid)
		_health = profile.health
	_records = {}
	if track == null or track.title != state.track.title:
		_build_circuit(state.track)
	audio.reset()
	touch.reset()
	camera.restart()
	_show(Car.Controls.new(false, false, false, 0), 0)


func _build_circuit(on: Track) -> void:
	track = on
	if circuit != null:
		circuit.free()
	circuit = Circuit.new()
	circuit.build(track)
	add_child(circuit)
	camera.frame_track(track.bounds)


## One car on screen for each driver still in the race, in the right colours.
func _sync_models() -> void:
	var here := {}
	for entry in state.entries:
		here[entry.code] = true
		var look := _look_of(entry)
		var model: CarModel = models.get(entry.code)
		if model != null and model.get_meta("look") == look:
			continue
		if model != null:
			model.free()
		model = CarModel.new()
		model.callv("build", look)
		model.set_meta("look", look)
		add_child(model)
		models[entry.code] = model
	for code: String in models.keys():
		if not here.has(code):
			models[code].free()
			models.erase(code)
			if session != null:
				hud.announce("%s LEFT" % code)


## What CarModel.build takes: body, trim, design, engine and tyres.
func _look_of(entry: RaceState.Entry) -> Array:
	var white := Color(0.95, 0.95, 0.95)
	if session != null:
		# Friends race standard cars, so no upgrades are shown either.
		return [_colour(entry), white, entry.design, 0, 0]
	if entry == state.player:
		return [_colour(entry), white, profile.design, profile.engine,
			profile.tyres]
	var livery: Array = LIVERIES.get(entry.code, LIVERIES.KAI)
	return [livery[0], livery[1], RaceState.RIVALS.find(entry.code) % 2, 0, 0]


## The colour a driver is shown in on the board and the map.
func _colour(entry: RaceState.Entry) -> Color:
	if session != null:
		return Profile.PAINTS[entry.paint][1]
	if entry == state.player:
		return Profile.PAINTS[profile.paint][1]
	return LIVERIES.get(entry.code, LIVERIES.KAI)[0]


func _process(delta: float) -> void:
	if not paused:
		tick(touch.read(), delta)


func tick(input: Car.Controls, delta: float) -> void:
	if session == null:
		state.tick(input, delta)
	else:
		session.step(input, delta)  # may begin the next race
	var me := state.player
	# Saved as it happens, so leaving a race does not undo the damage. Only a
	# change is saved, so a repair made meanwhile is not written over.
	if session == null and me.health != _health:
		_health = me.health
		profile.health = me.health
		profile.save()
	if me.over() and _results == null:
		_finish()
	elif _results != null:
		Results.update(_results, state)
		if _rematch != null:
			_rematch.disabled = not session.can_start()
	_show(input, minf(delta, 0.25))
	audio_update(minf(delta, 0.25))


func audio_update(dt := 0.0) -> void:
	audio.update(state, profile, paused, dt)


## Saved at once, so leaving a race keeps what its laps earned.
func _paid(amount: int) -> void:
	profile.coins += amount
	profile.save()
	hud.announce("+%d COINS" % amount)


func _finish() -> void:
	var me := state.player
	if me.finish_time >= 0:
		_records = profile.record(track.title, me.finish_time, me.best_lap,
			state.total_laps)
		profile.save()
	if _pause_box != null:
		resume()
	touch.release_all()
	hud.announce("")
	_open_results()


func _open_results() -> void:
	if session != null:
		_open_friend_results()
		return
	var first := ["REMATCH", restart]
	if profile.health == 0:
		first = ["REPAIR CAR", func(): Dialogs.broken_car(_screen, profile,
			func():
				Kit.close(_results)
				_open_results())]
	_results = Results.open(_screen, state, _records,
		[first, ["MENU", func(): left.emit()]])


func _open_friend_results() -> void:
	var menu := ["MENU", func(): left.emit()]
	if not session.is_host:
		_results = Results.open(_screen, state, _records, [menu])
		Kit.label(_results, "Waiting for the host", 22, Style.MUTED)
		return
	_results = Results.open(_screen, state, _records,
		[["REMATCH", func(): session.start()], menu])
	_rematch = _results.find_children("*", "Button", true, false)[0]
	_rematch.disabled = not session.can_start()
	_next_race_row()


## The host's choice of what the rematch is run on.
func _next_race_row() -> void:
	var line := Kit.row(_results, 10)
	for item in [["TRACK", "track", Track.NAMES], ["LAPS", "laps", Rules.LAP_CHOICES]]:
		_cycle(line, item[0], item[1], item[2])


func _cycle(line: Node, title: String, key: String, all: Array) -> void:
	var words := func() -> String:
		return "%s: %s" % [title, str(session.setup[key]).to_upper()]
	var made := Kit.button(line, words.call(), func(): pass, Style.PANEL, 20)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.pressed.connect(func():
		session.setup[key] = all[(all.find(session.setup[key]) + 1) % all.size()]
		made.text = words.call())


## With friends the race goes on behind the menu.
func pause() -> void:
	if _pause_box != null or _results != null:
		return
	paused = session == null
	touch.release_all()
	audio_update()
	_pause_box = Kit.dialog(_screen, "PAUSED")
	Dialogs.settings_rows(_pause_box, profile, func():
		camera.set_view(profile.view)
		hud.view.text = "CAM: " + camera.view_name()
		_show(Car.Controls.new(false, false, false, 0), 0)
		audio_update())
	var line := Kit.row(_pause_box, 10)
	Kit.button(line, "RESUME", resume, Style.RED).size_flags_horizontal = \
		Control.SIZE_EXPAND_FILL
	if session == null:
		Kit.button(line, "RESTART", restart)
	Kit.button(line, "LEAVE RACE", func(): left.emit())


func resume() -> void:
	paused = false
	if _pause_box != null:
		Kit.close(_pause_box)
		_pause_box = null


func _close_dialogs() -> void:
	resume()
	if _results != null:
		Kit.close(_results)
		_results = null
		_rematch = null


## Puts the cars, the camera and the display where the race is.
func _show(input: Car.Controls, dt: float) -> void:
	var waiting := state.countdown > 0
	var me := state.player
	_sync_models()
	for entry in state.entries:
		var model: CarModel = models[entry.code]
		var heading := entry.car.angle
		var steer := 0.0
		if entry == me:
			steer = float(int(input.right) - int(input.left))
		else:
			steer = clampf(angle_difference(-model.rotation.y, heading) * 20, -1, 1)
		model.position = Space.to_3d(entry.car.pos)
		model.rotation.y = Space.yaw(heading)
		model.move_wheels(steer, entry.car.speed * Space.SCALE, dt)
		model.show_boost(entry.burning)
	var share := me.car.speed / Car.MAX_SPEED
	camera.follow(Space.to_3d(me.car.pos), me.car.angle, share, dt)
	var whole := camera.view_name() == "MAP"
	for entry in state.entries:
		var model: CarModel = models[entry.code]
		var from := model.position - camera.position
		model.visible = entry == me or whole \
			or Vector2(from.x, from.z).length() > CAMERA_ROOM \
			or camera.view_name() == "HIGH"
		model.scale = Vector3.ONE * (MAP_SIZE if whole else 1.0)
	circuit.show_lights(state.lights())
	hud.lamps.light(state.lights(), waiting)
	_show_board(me)
	# From high above there is no need for the small map, and the dials and haze
	# would only hide the track.
	hud.map.visible = not whole
	hud.telemetry.visible = not whole
	world.environment.fog_enabled = not whole
	hud.telemetry.read(Hud.telemetry_for(share),
		0.0 if waiting else input.throttle, input.brake)
	var lapping := 0.0 if waiting else state.time - me.lap_start
	hud.current.text = Hud.clock(me.finish_time if me.finish_time >= 0 else lapping)
	hud.last.text = "LAST  " + (Hud.clock(me.last_lap) if me.last_lap >= 0 else "—")
	hud.best.text = "BEST  " + (Hud.clock(me.best_lap) if me.best_lap >= 0 else "—")
	hud.show_health(me.health)
	hud.hint.visible = not me.over() and input.throttle == 0 and me.car.speed < 1
	hud.update(dt)
	touch.charge = me.nitro
	touch.ready_to_boost = me.nitro >= 0.15
	touch.queue_redraw()


func _show_board(me: RaceState.Entry) -> void:
	var order := state.standings()
	var rows := []
	var dots := []
	for i in order.size():
		var entry := order[i]
		var gap := state.gap(entry)
		var text := "OUT" if entry.broken else "LEADER" if i == 0 \
			else "—" if gap < 0 else "+%.3f" % gap
		var colour := _colour(entry)
		rows.append({"position": i + 1, "code": entry.code, "colour": colour,
			"gap": text, "player": entry == me})
		dots.append({"at": entry.car.pos, "colour": colour, "player": entry == me})
	dots.sort_custom(func(a, b): return not a.player and b.player)  # mine on top
	hud.tower.show_order("LAP %d/%d"
		% [mini(me.laps.lap + 1, state.total_laps), state.total_laps], rows)
	hud.map.show_cars(track.centre, dots)


## Shadows and full resolution, or neither, for slower phones.
func _toggle_graphics() -> void:
	var high := not sun.shadow_enabled
	sun.shadow_enabled = high
	get_viewport().scaling_3d_scale = 1.0 if high else LOW_SCALE
	hud.graphics.text = "GFX: HIGH" if high else "GFX: LOW"


func _next_view() -> void:
	camera.next_view()
	profile.view = camera.view_name().to_lower()
	profile.save()
	hud.view.text = "CAM: " + camera.view_name()
	_show(Car.Controls.new(false, false, false, 0), 0)
