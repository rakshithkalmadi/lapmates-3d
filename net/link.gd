extends RefCounted
## UDP connections: the host to each guest, or a guest to the host.

const Packet = preload("res://net/packet.gd")
const PORT := 4040
## What a phone looking for races broadcasts, and how a host answers.
static var QUERY := "lapmates?%d" % Packet.VERSION
static var REPLY := "lapmates!%d " % Packet.VERSION

var is_host := false
var port := PORT
## False if the port could not be opened.
var ok := false
## Guest only: the host sent another version.
var mismatch := false

var _socket := PacketPeerUDP.new()
## By seat number: address, port and last sequence seen. A guest knows seat 0.
var _peers := {}


static func host(at := PORT) -> RefCounted:
	var link: RefCounted = (load("res://net/link.gd") as GDScript).new()
	link.is_host = true
	link.port = at
	link.ok = link._socket.bind(at) == OK
	# Lets an Android host hear phones that are looking for races.
	link._socket.set_broadcast_enabled(true)
	return link


static func join(address: String, at := PORT) -> RefCounted:
	var link: RefCounted = (load("res://net/link.gd") as GDScript).new()
	link.port = at
	link.ok = link._socket.bind(0) == OK
	link._peers[0] = {"address": address, "port": at, "seq": -1}
	return link


func close() -> void:
	_socket.close()


## Frees a seat whose guest has gone.
func forget(seat: int) -> void:
	if is_host:
		_peers.erase(seat)


## Does nothing if nobody holds seat `to`.
func send(packet: Dictionary, to: int) -> void:
	if _peers.has(to):
		_send_bytes(Packet.encode(packet), _peers[to].address, _peers[to].port)


func _send_bytes(bytes: PackedByteArray, address: String, at: int) -> void:
	if _socket.set_dest_address(address, at) == OK:
		_socket.put_packet(bytes)


## Everything newly arrived, as [seat, packet] pairs.
func receive() -> Array:
	var found := []
	while _socket.get_available_packet_count() > 0:
		var bytes := _socket.get_packet()
		var address := _socket.get_packet_ip()
		var from := _socket.get_packet_port()
		if is_host and bytes.get_string_from_utf8() == QUERY:
			# Someone is looking for a race; answering takes no seat.
			_send_bytes((REPLY + str(_peers.size() + 1)).to_utf8_buffer(), address,
				from)
			continue
		var seat := -1
		for id: int in _peers:
			if _peers[id].port == from and _peers[id].address == address:
				seat = id
		if seat < 0 and not is_host:
			continue  # not the host
		var packet := Packet.decode(bytes)
		if packet.is_empty():
			if Packet.other_version(bytes):
				if not is_host:
					mismatch = true
				elif seat < 0:
					# Answer so the guest can see the versions differ.
					_send_bytes(Packet.encode(Packet.make(0, 0, Packet.LOBBY, 0, 0,
						"Oval", 3, [])), address, from)
			continue
		if seat < 0:
			for free in range(1, Packet.MAX_PLAYERS):
				if not _peers.has(free):
					seat = free
					break
			if seat < 0:
				_send_bytes(Packet.encode(Packet.make(0, 0, Packet.LOBBY, 0,
					Packet.FULL, "Oval", 3, [])), address, from)
				continue
			_peers[seat] = {"address": address, "port": from, "seq": -1}
		if packet.seq <= _peers[seat].seq and packet.you != Packet.FULL:
			continue  # older than what we have
		_peers[seat].seq = packet.seq
		found.append([seat, packet])
	return found
