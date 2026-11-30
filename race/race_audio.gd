extends Node
## Sounds, music and vibration, as far as the settings allow. The sounds were
## generated for this game, so nothing is licensed.

const Profile = preload("res://game/profile.gd")
const RaceState = preload("res://game/race_state.gd")
const Car = preload("res://game/car.gd")

## The latest sounds played and buzzes felt, for the tests.
var played: Array = []
var buzzes: Array = []
var engine: AudioStreamPlayer
var tune: AudioStreamPlayer

var _voices := {}
var _seen := {}
var _scrape_at := -1.0
var _clock := 0.0


func _ready() -> void:
	for name in ["beep", "go", "lap", "finish", "crash", "scrape", "nitro"]:
		_voices[name] = _player(load("res://audio/%s.wav" % name), 0)
	engine = _player(_looped("engine"), -9)
	tune = _player(_looped("music"), -13)


func _looped(name: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV = load("res://audio/%s.wav" % name).duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


func _player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume
	add_child(player)
	return player


## For a new race.
func reset() -> void:
	_seen = {}


## Plays whatever has changed since last time.
func update(state: RaceState, profile: Profile, paused: bool, dt: float) -> void:
	_clock += dt
	var me := state.player
	var racing := not paused and not me.over()
	var lights := state.lights()
	if _grew("lights", lights):
		_play(profile, "beep")
	if state.countdown <= 0 and _grew("started", 1):
		_play(profile, "go")
		_buzz(profile, 60)
	if _grew("crashes", me.crashes):
		_play(profile, "crash")
		_buzz(profile, 150)
		_scrape_at = _clock
	if _grew("scrapes", me.scrapes) and _clock - _scrape_at > 0.35:
		_play(profile, "scrape")
		_buzz(profile, 30)
		_scrape_at = _clock
	if _grew("boost", 1 if me.burning else 0):
		_play(profile, "nitro")
		_buzz(profile, 80)
	if _grew("lap", me.laps.lap) and me.finish_time < 0:
		_play(profile, "lap")
	if _grew("finished", 1 if me.finish_time >= 0 else 0):
		_play(profile, "finish")
		_buzz(profile, 250)
	_keep(engine, racing and profile.sound)
	engine.pitch_scale = clampf(0.7 + me.car.speed / Car.MAX_SPEED * 1.1, 0.5, 2.0)
	_keep(tune, racing and profile.music)


## Whether `value` has risen since it was last seen under `what`.
func _grew(what: String, value: int) -> bool:
	var before: int = _seen.get(what, 0)
	_seen[what] = value
	return value > before


func _keep(player: AudioStreamPlayer, on: bool) -> void:
	if on and not player.playing:
		player.play()
	elif not on and player.playing:
		player.stop()


func _play(profile: Profile, name: String) -> void:
	if not profile.sound:
		return
	played.append(name)
	if played.size() > 40:
		played.pop_front()
	_voices[name].play()


func _buzz(profile: Profile, milliseconds: int) -> void:
	if not profile.vibration:
		return
	buzzes.append(milliseconds)
	if buzzes.size() > 40:
		buzzes.pop_front()
	Input.vibrate_handheld(milliseconds)
