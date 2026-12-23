## UDP broadcast LAN host discovery (specs/networking.md §1, port 47777).
## Host calls `start_advertising(name, instance_id, game_port)` and polls `poll()` to broadcast a
## small JSON beacon every 500 ms. Guest calls `start_scanning()` (acquires Android MulticastLock)
## and polls `poll()` to emit `host_found` / `host_lost` for 1-tap LAN joining without typing an IP.
## iOS may neither send nor receive broadcasts without Apple's multicast entitlement (ADR 0026), so
## the Guest also sends small unicast probes to every address of its /24 (`SWEEP_*`) and the Host
## answers each with its beacon. Works in both directions between iPhone, Android and desktop.
## Tests pass `dest_ip = "127.0.0.1"` + an ephemeral `dest_port` (loopback broadcast is unreliable
## on macOS, ADR 0006); `start_scanning(listen_port)` binds the matching ephemeral port.
## Public: `DISCOVERY_PORT`, `start_advertising(...)`, `start_scanning()`, `stop()`, `poll()`,
## `sweep_targets(ips)`, `probe_targets`, signals `host_found(ip, host_name, instance_id, port)`, `host_lost(instance_id)`.
class_name LanDiscovery
extends RefCounted

signal host_found(ip: String, host_name: String, instance_id: String, port: int)
signal host_lost(instance_id: String)

const DISCOVERY_PORT: int = 47777
const BEACON_INTERVAL_MS: int = 500
const HOST_EXPIRE_MS: int = 3500
const APP_TAG: String = "carwars_lan_v1"
## Probes per `poll()` and pause between sweeps: 254 addresses take about 0.5 s at 60 FPS.
const SWEEP_BATCH: int = 8
const SWEEP_PAUSE_MS: int = 1500
## Interfaces that are never the shared Wi-Fi: cellular, VPN, AirDrop, container/VM bridges.
const SKIP_INTERFACES: PackedStringArray = [
	"pdp_ip", "utun", "ipsec", "awdl", "llw", "rmnet", "tun", "ccmni",
	"docker", "br-", "veth", "virbr",
]

var _udp: PacketPeerUDP = null
var _advertising: bool = false
var _scanning: bool = false
var _beacon_bytes: PackedByteArray = PackedByteArray()
var _last_beacon_ms: int = -1000000
var _dest: Array = []  # [ip, port] of the broadcast / unicast beacon
var _probe_bytes: PackedByteArray = JSON.stringify({"app": APP_TAG, "probe": 1}).to_utf8_buffer()
var _probe_at: int = 0
var _next_sweep_ms: int = 0
var _seen: Dictionary = {}  # instance_id: String -> {ip, name, port, last_ms}

## Addresses the scanner probes; tests set their own `ip` list and `probe_port`.
var probe_targets: PackedStringArray = []
var probe_port: int = DISCOVERY_PORT
## Actual port the scanner bound (ephemeral when `start_scanning(0)`), for unicast tests.
var bound_port: int = 0


func start_advertising(host_name: String, instance_id: String,
		game_port: int = LanMatchTransport.DEFAULT_PORT,
		dest_ip: String = "255.255.255.255", dest_port: int = DISCOVERY_PORT,
		listen_port: int = DISCOVERY_PORT) -> bool:
	stop()
	_udp = PacketPeerUDP.new()
	if _udp.bind(listen_port, "0.0.0.0") == OK:
		bound_port = _udp.get_local_port()  # else (port taken): beacons only, no probe replies
	_udp.set_broadcast_enabled(true)
	_dest = [dest_ip, dest_port]
	if _udp.set_dest_address(dest_ip, dest_port) != OK:
		_udp = null
		bound_port = 0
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
	probe_targets = sweep_targets(lan_ipv4s())
	_probe_at = 0
	_next_sweep_ms = 0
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
		_send(_beacon_bytes, str(_dest[0]), int(_dest[1]))
	if _advertising:
		_answer_probes()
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
		_sweep(now)


## This device's private IPv4 addresses, without cellular / VPN interfaces.
static func lan_ipv4s() -> PackedStringArray:
	var out: PackedStringArray = []
	for iface: Dictionary in IP.get_local_interfaces():
		var skip: bool = false
		for prefix: String in SKIP_INTERFACES:
			skip = skip or str(iface["name"]).begins_with(prefix)
		if skip:
			continue
		for addr: String in iface["addresses"]:
			var p: PackedStringArray = addr.split(".")
			if p.size() == 4 and (p[0] == "10" or (p[0] == "192" and p[1] == "168")
					or (p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31)):
				out.append(addr)
	return out


## Every other address in the /24 of each own address.
static func sweep_targets(own: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	var done: Dictionary = {}
	for ip: String in own:
		var net: String = ip.get_slice(".", 0) + "." + ip.get_slice(".", 1) + "." + ip.get_slice(".", 2) + "."
		if done.has(net):
			continue
		done[net] = true
		for i: int in range(1, 255):
			if not own.has(net + str(i)):
				out.append(net + str(i))
	return out


func _send(bytes: PackedByteArray, ip: String, port: int) -> void:
	if _udp.set_dest_address(ip, port) == OK:
		_udp.put_packet(bytes)  # unreachable / not permitted (iOS broadcast): just no answer


func _sweep(now: int) -> void:
	if probe_targets.is_empty() or now < _next_sweep_ms:
		return
	for i: int in SWEEP_BATCH:
		_send(_probe_bytes, probe_targets[_probe_at], probe_port)
		_probe_at += 1
		if _probe_at >= probe_targets.size():
			_probe_at = 0
			_next_sweep_ms = now + SWEEP_PAUSE_MS
			return


func _answer_probes() -> void:
	while _udp.get_available_packet_count() > 0:
		var pkt: PackedByteArray = _udp.get_packet()
		if pkt == _probe_bytes:
			_send(_beacon_bytes, _udp.get_packet_ip(), _udp.get_packet_port())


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
