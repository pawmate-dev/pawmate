## QUIC runs off the SceneTree thread. Only the authenticated HTTP response
## provides a ticket, certificate and UDP port. Never persist those fields.
extends RefCounted

signal pose(point: Vector2, facing: float)
signal game_input(sequence: int, payload: PackedByteArray)
signal game_event(payload: PackedByteArray)
signal disconnected

const POSE := 1
const INPUT := 2
const MAX_PAYLOAD := 900
var ready := false
var connecting := false
var retry_at := 0
var last_received := -1
var _sequence := [0, 0, 0]
var _last := []
var _next_send := 0
var _repeat := 0
var _key := ""


## A missing native module leaves older builds on HTTP. Session handles
## separate concurrent actors in tests and prevent reuse after logout.
func wants_offer() -> bool:
	return (
		not connecting
		and not ready
		and Time.get_ticks_msec() >= retry_at
		and ClassDB.class_exists("PawmateQUIC")
	)


func _call(command: String) -> String:
	return ClassDB.class_call_static("PawmateQUIC", "exchange", _key + " " + command)


## Always dial the normalized API hostname, never a redirect supplied by
## an offer. Support bracketed IPv6 and reverse-proxy URL prefixes.
func open(server: String, offer):
	retry_at = Time.get_ticks_msec() + 10000
	if not offer is Dictionary or not ClassDB.class_exists("PawmateQUIC"):
		return
	var host := server.get_slice("://", 1).get_slice("/", 0)
	host = host.substr(1).get_slice("]", 0) if host.begins_with("[") else host.get_slice(":", 0)
	var port := int(offer.get("port", 0))
	if host.is_empty() or port < 1 or port > 65535:
		return
	_key = str(get_instance_id())
	var config := {
		"host": host,
		"port": port,
		"certificate": offer.get("certificate", ""),
		"ticket": offer.get("ticket", "")
	}
	connecting = _call("open " + JSON.stringify(config)) == "ok"


## No stale events cross a pause, world switch, or change of account.
func close():
	if not ready and not connecting:
		return
	_call("close")
	ready = false
	connecting = false
	_last.clear()
	last_received = -1
	retry_at = Time.get_ticks_msec() + 3000
	disconnected.emit()


## Poll once per frame. Bounded work keeps event bursts from blocking input.
func poll():
	if not connecting and not ready:
		return
	for i in 16:
		var result := _call("poll")
		if result == "waiting":
			return
		if result == "down" or result.is_empty():
			close()
			return
		connecting = false
		ready = true
		if result == "up":
			return
		var bytes := Marshalls.base64_to_raw(result.substr(1))
		if result[0] == "e":
			game_event.emit(bytes)
		elif bytes.size() == 17 and bytes[0] == POSE:
			last_received = Time.get_ticks_usec()
			pose.emit(Vector2(bytes.decode_float(5), bytes.decode_float(9)), bytes.decode_float(13))
		elif bytes.size() > 5 and bytes[0] == INPUT:
			game_input.emit(bytes.decode_u32(1), bytes.slice(5))


## Sequence numbers are per channel. Obsolete packets are dropped by
## the receiver before they can overwrite newer movement or game inputs.
func _send(kind: int, bytes: PackedByteArray) -> bool:
	if not ready or bytes.is_empty() or bytes.size() > MAX_PAYLOAD:
		return false
	var packet := PackedByteArray()
	packet.resize(5)
	packet[0] = kind
	_sequence[kind] += 1
	packet.encode_u32(1, _sequence[kind])
	packet.append_array(bytes)
	return _call("send " + Marshalls.raw_to_base64(packet)) == "ok"


## Games send complete input states immediately. Use ordered events for
## discrete actions such as round start, never for per-frame motion.
func send_input(bytes: PackedByteArray) -> bool:
	return _send(INPUT, bytes)


func send_event(bytes: PackedByteArray) -> bool:
	return (
		ready
		and not bytes.is_empty()
		and bytes.size() <= MAX_PAYLOAD
		and _call("event " + Marshalls.raw_to_base64(bytes)) == "ok"
	)


## At most 30 snapshots/s. Repeat the final state across several ticks
## to tolerate isolated losses without a constant idle packet stream.
func publish(position: Array, facing: float):
	var now := Time.get_ticks_usec()
	if not ready or now < _next_send or position.size() != 2:
		return
	var current := [position[0], position[1], facing]
	if current != _last:
		_last = current
		_repeat = 4
	if _repeat <= 0:
		return
	var bytes := PackedByteArray()
	bytes.resize(12)
	for i in 3:
		bytes.encode_float(i * 4, current[i])
	if _send(POSE, bytes):
		_repeat -= 1
		_next_send = now + 33333
