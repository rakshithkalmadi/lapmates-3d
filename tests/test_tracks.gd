extends "res://tests/suite.gd"

const Track = preload("res://game/track.gd")
const Car = preload("res://game/car.gd")
const Bot = preload("res://game/bot.gd")
const RaceState = preload("res://game/race_state.gd")
const Circuit = preload("res://race/circuit.gd")


func test_the_five_tracks_load() -> Variant:
	check(Track.NAMES == ["Oval", "Valley", "Corner", "Notch", "Sprint"],
		"names %s" % [Track.NAMES])
	for title in Track.NAMES:
		check(Track.named(title).title == title, title)
	return true


func test_laps_are_about_two_and_a_half_times_longer() -> Variant:
	var line: PackedVector2Array = Track.named("Oval").centre
	var length := 0.0
	for i in line.size():
		length += line[i].distance_to(line[(i + 1) % line.size()])
	check(length > 8000 and length < 11000, "oval lap %f units" % length)
	return true


func test_every_start_and_gate_fits_its_road() -> Variant:
	for title in Track.NAMES:
		var track: Track = Track.named(title)
		for slot: Vector2 in RaceState.GRID:
			check(track.on_road(slot, Car.HALF_WIDTH), "%s grid %s" % [title, slot])
		for gate in track.checkpoints:
			# Walk across the road through the gate's middle.
			var middle: Vector2 = track.nearest(gate.get_center())
			var sideways := Vector2(0, 63) if gate.size.x < gate.size.y \
				else Vector2(63, 0)
			for point in [middle + sideways, middle - sideways]:
				check(gate.has_point(point), "%s gate %s misses %s"
					% [title, gate, point])
	return true


func test_computer_cars_finish_every_track_cleanly() -> Variant:
	for title in Track.NAMES:
		for level in [Bot.Level.EASY, Bot.Level.MEDIUM, Bot.Level.HARD]:
			var race := RaceState.new(Track.named(title), 2, 4, level)
			for frame in 60 * 100:
				race.tick(Car.Controls.new(false, false, false, 0), 1.0 / 30)
				if race.entries.all(func(e): return e == race.player or e.finish_time >= 0):
					break
			for entry in race.entries:
				if entry == race.player:
					continue
				check(entry.finish_time > 0, "%s %d %s did not finish"
					% [title, level, entry.code])
				check(not entry.touched, "%s %d %s met a wall"
					% [title, level, entry.code])
	return true


func test_scenery_stays_off_every_road() -> Variant:
	for title in Track.NAMES:
		var track: Track = Track.named(title)
		for area in Circuit.buildings(track):
			for x in range(int(area.position.x), int(area.end.x) + 1, 20):
				for y in [area.position.y, area.get_center().y, area.end.y]:
					var p := Vector2(x, y)
					check(p.distance_to(track.nearest(p)) >= Track.WIDTH / 2 + 4,
						"%s building at %s" % [title, p])
		var trees := Circuit.trees(track)
		check(trees.size() > 100 and trees.size() < 1500,
			"%s has %d trees" % [title, trees.size()])
		for at in trees:
			check(at.distance_to(track.nearest(at)) >= Track.WIDTH / 2 + 60,
				"%s tree %s" % [title, at])
	return true
