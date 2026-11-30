extends RefCounted
## Asks the local network for hosts, over and over until closed.

const Link = preload("res://net/link.gd")
const EVERY := 1.0
const FORGET_AFTER := 3.0

## Hosts answering at the moment: {address, players}.
var races: Array = []

var _socket := PacketPeerUDP.new()
var _port: int
var _targets: Array
var _wait := 0.0
var _heard := {}  # address -> seconds since it answered


func _init(at := Link.PORT, targets: Array = []) -> void:
	_port = at
	_targets = targets
	_socket.bind(0)
	_socket.set_broadcast_enabled(true)


func close() -> void:
	_socket.close()


## Asks everywhere, plus each local network by name, because a phone on a hotspot
## without internet may send the general broadcast over mobile data.
func targets() -> Array:
	if not _targets.is_empty():
		return _targets
	var found := {"255.255.255.255": true}
	for address in IP.get_local_addresses():
		if is_private(address):
			# shortcut: assumes /24 networks, which hotspots and home routers
			# use; read the real prefix if hosts on larger networks go unfound.
			found[address.substr(0, address.rfind(".")) + ".255"] = true
	return found.keys()


func step(dt: float) -> void:
	_wait -= dt
	if _wait <= 0:
		_wait = EVERY
		for target: String in targets():
			if _socket.set_dest_address(target, _port) == OK:
				_socket.put_packet(Link.QUERY.to_utf8_buffer())
	while _socket.get_available_packet_count() > 0:
		var text := _socket.get_packet().get_string_from_utf8()
		var address := _socket.get_packet_ip()
		if not text.begins_with(Link.REPLY):
			continue
		var players := text.substr(Link.REPLY.length())
		if players.is_valid_int() and int(players) >= 1 and int(players) <= 5:
			_heard[address] = {"age": 0.0, "players": int(players)}
	races = []
	for address: String in _heard.keys():
		_heard[address].age += dt
		if _heard[address].age > FORGET_AFTER:
			_heard.erase(address)
		else:
			races.append({"address": address, "players": _heard[address].players})


## A typed dotted IPv4 address.
static func is_address(text: String) -> bool:
	var parts := text.strip_edges().split(".")
	if parts.size() != 4:
		return false
	for part in parts:
		if not part.is_valid_int() or part.length() > 3 or int(part) < 0 \
				or int(part) > 255:
			return false
	return true


static func is_private(address: String) -> bool:
	var parts := address.split(".")
	if parts.size() != 4:
		return false
	return parts[0] == "10" or (parts[0] == "192" and parts[1] == "168") \
		or (parts[0] == "172" and int(parts[1]) >= 16 and int(parts[1]) <= 31)
