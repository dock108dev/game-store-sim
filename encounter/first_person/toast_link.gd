extends RefCounted
## One trusted-LAN guest. No remote shop commands, objects or save data.
## The host owns the orders, counts matching pairs and alone emits completion.
signal completed(score: int)
signal changed

const PORT := 41724
const ORDERS := 6
var magic := [84, 80, 1] # TP, protocol version
enum { HELLO, PICK, ORDER }

var server := TCPServer.new()
var peer: StreamPeerTCP
var hosting := false
var code := ""
var message := ""
var playing := false
var served := 0
var points := 0
var hint := 0
var selected := 0
var last_hit := false

var _expires := 0
var _hello_sent := false
var _target := 0
var _partner := 0
var _random := RandomNumberGenerator.new()


static func local_address(address: String) -> bool:
	if address == "127.0.0.1":
		return true
	var parts := address.split(".")
	if parts.size() != 4 or not address.is_valid_ip_address():
		return false
	for part in parts:
		if str(int(part)) != part:
			return false
	return parts[0] == "10" or (parts[0] == "172" and int(parts[1]) in range(16,32)) \
			or (parts[0] == "192" and parts[1] == "168")


func _init(rally := false):
	if rally:
		magic = [71,88,1] # GX uses the same framing, never cross-pairs with TP.


func host(address: String) -> bool:
	if peer or server.is_listening() or served == ORDERS or not local_address(address):
		return false
	if server.listen(PORT,address) != OK:
		message = "Can’t host here. Check local network access or try another address."
		return false
	hosting = true
	code = str(Crypto.new().generate_random_bytes(4).decode_u32(0) % 900000 + 100000)
	_random.randomize()
	_next_order()
	return true


func join(address: String, pin: String) -> bool:
	if hosting or peer or served == ORDERS:
		return false
	if not local_address(address) or pin.length() != 6 or not pin.is_valid_int() or int(pin) < 100000:
		message = "Check the private IPv4 address and six-digit code."
		return false
	peer = StreamPeerTCP.new()
	if peer.connect_to_host(address,PORT) != OK:
		_disconnect()
		return false
	code = pin
	_expires = Time.get_ticks_msec() + 10000
	message = "Connecting…"
	return true


func _next_order():
	_target = _random.randi_range(1,3)
	hint = _random.randi_range(1,3)


func _disconnect():
	if peer:
		peer.disconnect_from_host()
	peer = null
	playing = false
	selected = 0
	_partner = 0
	_hello_sent = false
	message = "Link lost. Rejoin with the same code." if hosting else \
			"Check Wi-Fi, network permission, game, version and code. Join again."
	changed.emit()


func close():
	server.stop()
	_disconnect()


# Fixed eight-byte frames. A stalled reader cannot block the shop.
func _send(packet: PackedByteArray) -> bool:
	var result := peer.put_partial_data(packet)
	if result[0] != OK or result[1] != packet.size():
		_disconnect()
		return false
	return true


func poll():
	if served == ORDERS:
		return
	var now := Time.get_ticks_msec()
	if not peer and server.is_listening() and server.is_connection_available():
		peer = server.take_connection()
		_expires = now + 5000
		if not local_address(peer.get_connected_host()):
			_disconnect()
	if not peer:
		return
	if now > _expires or peer.poll() != OK:
		_disconnect()
		return
	if peer.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		return
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_disconnect()
		return
	if not hosting and not _hello_sent:
		var hello := PackedByteArray(magic + [HELLO,0,0,0,0])
		hello.encode_u32(4,int(code))
		_hello_sent = _send(hello)
		return
	if peer.get_available_bytes() < 8:
		return
	var read := peer.get_data(8)
	if read[0] != OK or not _receive(read[1]):
		_disconnect()


func _receive(packet: PackedByteArray) -> bool:
	if packet.slice(0,3) != PackedByteArray(magic):
		return false
	if hosting:
		if not playing:
			if packet[3] != HELLO or packet.decode_u32(4) != int(code):
				return false
			playing = true
			_send_order()
		else:
			if packet[3] != PICK or packet[4] != served or packet[5] not in [1,2,3] \
					or packet.decode_u16(6) != 0 or _partner:
				return false
			_partner = packet[5]
			_check_pair()
	else:
		if packet[3] != ORDER or packet[4] > ORDERS or packet[5] > packet[4] \
				or packet[6] not in [1,2,3] or packet[7] > 1:
			return false
		if playing and (not selected or packet[4] != served + 1 or packet[5] != points + packet[7]):
			return false
		playing = true
		served = packet[4]
		points = packet[5]
		hint = packet[6]
		last_hit = bool(packet[7])
		selected = 0
		_expires = Time.get_ticks_msec() + 90000
		changed.emit()
	return true


func choose(topping: int):
	if not playing or selected or served >= ORDERS or topping not in [1,2,3]:
		return
	selected = topping
	if hosting:
		_check_pair()
	else:
		_send(PackedByteArray(magic + [PICK,served,selected,0,0]))
	changed.emit()


func _send_order():
	_expires = Time.get_ticks_msec() + 90000
	_send(PackedByteArray(magic + [ORDER,served,points,_target,int(last_hit)]))
	changed.emit()


func _check_pair():
	if not selected or not _partner:
		return
	last_hit = selected == _target and _partner == hint
	points += int(last_hit)
	served += 1
	selected = 0
	_partner = 0
	if served < ORDERS:
		_next_order()
	else:
		server.stop()
	_send_order()
	# Both final inputs arrived. Losing the result screen cannot undo the pair.
	if served == ORDERS:
		completed.emit(points)
