extends "res://tests/suite.gd"

const Car = preload("res://game/car.gd")
const Packet = preload("res://net/packet.gd")
const Link = preload("res://net/link.gd")
const Finder = preload("res://net/finder.gd")
const Session = preload("res://net/session.gd")

var still := Car.Controls.new(false, false, false, 0)
var _next_port := 47000


func port() -> int:
	_next_port += 1 + randi() % 50
	return _next_port


func party(guests := 1) -> Array:
	var at := port()
	var all := [Session.new(Link.host(at), true, {"paint": 1, "design": 2})]
	for i in guests:
		all.append(Session.new(Link.join("127.0.0.1", at), false))
	return all


## Runs every phone for `seconds`; `inputs` maps a session to what it asks.
func run(all: Array, seconds: float, inputs := {}) -> void:
	for i in roundi(seconds * 60):
		for session in all:
			session.step(inputs.get(session, still), 1.0 / 60)
		OS.delay_usec(200)  # let the datagrams arrive


func close(all: Array) -> void:
	for session in all:
		session.close()


func finish(session: Session) -> void:
	var me = session.state.player
	me.laps.lap = session.state.total_laps - 1
	me.laps.next = 0
	me.car = Car.new(Vector2(890, 750), 0, 0)


func test_guests_get_seats_and_see_the_hosts_choice() -> Variant:
	var all := party(2)
	run(all, 0.3)
	check(all[0].players() == 3 and all[1].players() == 3, "three in the lobby")
	check([all[0].seat, all[1].seat, all[2].seat] == [0, 1, 2], "seats")
	all[0].setup.track = "Notch"
	all[0].setup.laps = 5
	run(all, 0.2)
	check(all[1].setup.track == "Notch" and all[1].setup.laps == 5, "choice")
	close(all)
	return true


func test_a_race_starts_together_and_cars_are_seen_moving() -> Variant:
	var all := party(2)
	run(all, 0.3)
	check(not all[1].start(), "only the host starts")
	check(all[0].start(), "started")
	run(all, 0.2)
	for session in all:
		check(session.state != null and session.state.entries.size() == 3,
			"everyone racing")
		check(session.state.countdown > 3.5, "counting down")
		check(session.state.player.health == 100, "whole cars")
	var go := Car.Controls.new()
	run(all, 6.0, {all[1]: go})
	var guest_car: Vector2 = all[1].state.player.car.pos
	for watcher in [all[0], all[2]]:
		var seen = watcher.state.entries.filter(func(e): return e.code == "P2")[0]
		check(seen.car.pos.distance_to(guest_car) < 120,
			"seen at %s, is at %s" % [seen.car.pos, guest_car])
	var looks = all[2].state.entries.filter(func(e): return e.code == "P1")[0]
	check(looks.paint == 1 and looks.design == 2, "the host's colours")
	close(all)
	return true


func test_everyone_agrees_on_the_result_and_a_rematch_follows() -> Variant:
	var all := party(1)
	all[0].setup.laps = 1
	run(all, 0.3)
	all[0].start()
	run(all, 5.0)
	finish(all[1])
	run(all, 0.5)
	check(not all[0].start(), "the host is still driving")
	finish(all[0])
	run(all, 0.5)
	for session in all:
		var order: Array = session.state.standings()
		check(order[0].finish_time >= 0 and order[1].finish_time >= 0
			and order[0].finish_time < order[1].finish_time, "both home")
	check(all[0].state.standings()[0].code == "P2"
		and all[1].state.standings()[0].code == "YOU", "same winner")
	check(all[0].start(), "rematch")
	run(all, 0.3)
	check(all[1].race_number == 2 and all[1].state.player.finish_time < 0,
		"fresh for the guest")
	var front: Vector2 = all[1].state.GRID[0]
	check(all[1].state.player.car.pos.distance_to(front) < 5,
		"the front of the grid is taken in turn")
	close(all)
	return true


func test_a_late_joiner_waits_for_the_next_race() -> Variant:
	var at := port()
	var all := [Session.new(Link.host(at), true),
		Session.new(Link.join("127.0.0.1", at), false)]
	all[0].setup.laps = 1
	run(all, 0.3)
	all[0].start()
	run(all, 0.3)
	var late := Session.new(Link.join("127.0.0.1", at), false,
		{"paint": 4, "design": 3})
	all.append(late)
	run(all, 0.3)
	check(late.state == null and late.mid_race, "waiting")
	check(all[0].state.entries.size() == 2, "not on this grid")
	run(all, 5.0)
	finish(all[0])
	finish(all[1])
	run(all, 0.5)
	check(all[0].start(), "next race")
	run(all, 0.3)
	check(late.state != null and not late.mid_race, "racing now")
	var seen = all[1].state.entries.filter(func(e): return e.seat == 2)[0]
	check(seen.paint == 4 and seen.design == 3, "in its own colours")
	close(all)
	return true


func test_nobody_starts_in_the_wrong_place() -> Variant:
	var all := party(2)
	run(all, 0.3)
	all[0].start()
	for i in 20:
		run(all, 1.0 / 60)
		for session in all:
			if session.state == null:
				continue
			for entry in session.state.entries:
				var slot: Vector2 = session.state.GRID[entry.seat]
				check(entry.car.pos.distance_to(slot) < 5,
					"seat %d at %s" % [entry.seat, entry.car.pos])
	close(all)
	return true


func test_a_silent_guest_is_dropped_and_a_lost_host_is_noticed() -> Variant:
	var all := party(2)
	run(all, 0.3)
	run([all[0], all[2]], 3.5)
	check(all[0].players() == 2 and all[2].players() == 2, "dropped")
	run([all[2]], 3.5)
	check(all[2].problem == "Connection lost", all[2].problem)
	close(all)
	return true


func test_a_phone_busy_loading_a_race_is_waited_for() -> Variant:
	var all := party(1)
	run(all, 0.3)
	all[0].start()
	run([all[1]], 6.0)  # the host loads, having said only that it started
	check(all[1].state != null and all[1].problem == "",
		"guest waits: '%s'" % all[1].problem)
	run(all, 0.2)
	var apart: float = absf(all[0].state.countdown - all[1].state.countdown)
	check(apart < 0.2, "lights together, %f apart" % apart)
	run([all[0]], 5.0)  # now the guest is the busy one
	check(all[0].players() == 2 and all[0].problem == "", "host waits")
	run(all, 12.0)
	run([all[0]], 3.5)
	check(all[0].problem == "Everyone left the race", "but not for ever")
	close(all)
	return true


func test_nobody_answering_and_a_full_race_are_reported() -> Variant:
	var lonely := Session.new(Link.join("127.0.0.1", port()), false)
	run([lonely], 5.5)
	check(lonely.problem == "No reply from host", lonely.problem)
	lonely.close()
	var all := party(5)
	run(all, 0.5)
	check(all[0].players() == 5, "five at most")
	check(all[5].problem == "That race is full", all[5].problem)
	close(all)
	return true


func test_rubbish_from_the_network_is_ignored() -> Variant:
	var all := party(1)
	run(all, 0.3)
	var stray := PacketPeerUDP.new()
	stray.set_dest_address("127.0.0.1", all[0].link.port)
	var good: Dictionary = Packet.make(0, 1, Packet.LOBBY, 0, 0, "Oval", 3, [])
	var bad := ["nonsense", "[1]", "{}", "x".repeat(3000)]
	for change in [["race", -1], ["phase", 9], ["track", "Moon"], ["laps", 4],
			["cars", "none"], ["cars", [[1, 2]]], ["seq", "a"],
			["cars", [[1, 1e9, 0, 0, 0, 0, -1, 0, 0, false, false]]]]:
		var broken := good.duplicate(true)
		broken[change[0]] = change[1]
		bad.append(JSON.stringify(broken))
	for text: String in bad:
		check(Packet.decode(text.to_utf8_buffer()).is_empty(), "taken: " + text.left(60))
		stray.put_packet(text.to_utf8_buffer())
	check(not Packet.decode(JSON.stringify(good).to_utf8_buffer()).is_empty(), "good")
	run(all, 0.3)
	check(all[0].players() == 2, "strays take no seat: %d" % all[0].players())
	stray.close()
	close(all)
	return true


func test_another_version_is_said_so() -> Variant:
	var host := PacketPeerUDP.new()
	var at := port()
	host.bind(at)
	var guest := Session.new(Link.join("127.0.0.1", at), false)
	run([guest], 0.1)
	host.get_packet()
	host.set_dest_address("127.0.0.1", host.get_packet_port())
	host.put_packet('{"v":7,"race":0}'.to_utf8_buffer())
	run([guest], 0.2)
	check(guest.problem == "Every phone needs the same app version", guest.problem)
	guest.close()
	host.close()
	return true


func test_hosts_are_found_without_typing() -> Variant:
	var all := party(0)
	var finder := Finder.new(all[0].link.port, ["127.0.0.1"])
	for i in 90:
		finder.step(1.0 / 60)
		run(all, 1.0 / 60)
	check(finder.races.size() == 1 and finder.races[0].players == 1,
		"found %s" % [finder.races])
	check(all[0].players() == 1, "asking takes no seat")
	finder.close()
	close(all)
	return true


func test_typed_addresses() -> Variant:
	check(Finder.is_address(" 192.168.1.20 "), "good")
	for bad in ["", "abc", "192.168.1", "300.1.1.1", "1.2.3.4.5"]:
		check(not Finder.is_address(bad), "taken: " + bad)
	check(Finder.is_private("10.0.0.4") and Finder.is_private("172.20.1.1")
		and not Finder.is_private("8.8.8.8"), "private")
	return true
