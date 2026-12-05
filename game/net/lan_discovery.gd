## UDP broadcast LAN host discovery (specs/networking.md §1, port 47777).
## Host calls `start_advertising(name, instance_id, game_port)` and polls `poll()` to broadcast a
## small JSON beacon every 500 ms. Guest calls `start_scanning()` (acquires Android MulticastLock)
## and polls `poll()` to emit `host_found` / `host_lost` for 1-tap LAN joining without typing an IP.
## Tests pass `dest_ip = "127.0.0.1"` + an ephemeral `dest_port` (loopback broadcast is unreliable
## on macOS, ADR 0006); `start_scanning(listen_port)` binds the matching ephemeral port.
## Public: `DISCOVERY_PORT`, `start_advertising(...)`, `start_scanning()`, `stop()`, `poll()`,
## signals `host_found(ip, host_name, instance_id, port)`, `host_lost(instance_id)`.
class_name LanDiscovery
extends RefCounted

signal host_found(ip: String, host_name: String, instance_id: String, port: int)
signal host_lost(instance_id: String)

const DISCOVERY_PORT: int = 47777
const BEACON_INTERVAL_MS: int = 500
const HOST_EXPIRE_MS: int = 3500
const APP_TAG: String = "carwars_lan_v1"

var _udp: PacketPeerUDP = null
var _advertising: bool = false
var _scanning: bool = false
var _beacon_bytes: PackedByteArray = PackedByteArray()
var _last_beacon_ms: int = -1000000
var _seen: Dictionary = {}  # instance_id: String -> {ip, name, port, last_ms}

## Actual port the scanner bound (ephemeral when `start_scanning(0)`), for unicast tests.
var bound_port: int = 0


func start_advertising(host_name: String, instance_id: String,
		game_port: int = LanMatchTransport.DEFAULT_PORT,
		dest_ip: String = "255.255.255.255", dest_port: int = DISCOVERY_PORT) -> bool:
	stop()
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	if _udp.set_dest_address(dest_ip, dest_port) != OK:
		_udp = null
		return false
	var payload: String = JSON.stringify({
		"app": APP_TAG,
		"name": host_name,
		"id": instance_id,
		"port": game_port,
	})
	_beacon_bytes = payload.to_utf8_buffer()
	_advertising = true
	_last_beacon_ms = -1000000
	return true


func start_scanning(listen_port: int = DISCOVERY_PORT) -> bool:
	stop()
	if AndroidBridge != null:
		AndroidBridge.acquire_multicast_lock()
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	if _udp.bind(listen_port) != OK:
		_udp = null
		if AndroidBridge != null:
			AndroidBridge.release_multicast_lock()
		return false
	_scanning = true
	bound_port = _udp.get_local_port()
	return true


func stop() -> void:
	if _scanning and AndroidBridge != null:
		AndroidBridge.release_multicast_lock()
	_advertising = false
	_scanning = false
	bound_port = 0
	_seen.clear()
	if _udp != null:
		_udp.close()
		_udp = null


func poll() -> void:
	if _udp == null:
		return
	var now: int = RealClock.now_ms()
	if _advertising and now - _last_beacon_ms >= BEACON_INTERVAL_MS:
		_last_beacon_ms = now
		_udp.put_packet(_beacon_bytes)
	if _scanning:
		while _udp.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _udp.get_packet()
			var ip: String = _udp.get_packet_ip()
			_parse_beacon(pkt, ip, now)
		var expired: Array[String] = []
		for id: String in _seen.keys():
			var entry: Dictionary = _seen[id]
			if now - int(entry["last_ms"]) >= HOST_EXPIRE_MS:
				expired.append(id)
		for id: String in expired:
			_seen.erase(id)
			host_lost.emit(id)


func _parse_beacon(pkt: PackedByteArray, ip: String, now: int) -> void:
	if ip == "" or pkt.is_empty():
		return
	var parsed: Variant = JSON.parse_string(pkt.get_string_from_utf8())
	if not (parsed is Dictionary):
		return
	var d: Dictionary = parsed as Dictionary
	if str(d.get("app", "")) != APP_TAG:
		return
	var id: String = str(d.get("id", ""))
	if id == "":
		return
	var hname: String = str(d.get("name", "Host"))
	var port: int = int(d.get("port", LanMatchTransport.DEFAULT_PORT))
	var is_new: bool = not _seen.has(id) or str((_seen[id] as Dictionary).get("ip", "")) != ip
	_seen[id] = {"ip": ip, "name": hname, "port": port, "last_ms": now}
	if is_new:
		host_found.emit(ip, hname, id, port)
