## Transport half of a 2P screen, shared by `WirelessLobby` (T-023) and `NetSpike` (T-008c debug):
## Host on LAN + Nearby at once, scan both (`finder` dedupes the list), join by IP or Nearby
## endpoint, adopt the first transport that connects (closing the other and stopping discovery,
## specs/networking.md §1) and close everything in one place. The screen keeps the UI,
## `MatchSession` and `NetBattle`; it tears those down first, then calls `close()`.
## Also remembers the last Join-by-IP address. Polls its transports itself (child node, `PROCESS_MODE_ALWAYS`); `close()` is idempotent and
## also runs on `_exit_tree`.
class_name NetLink
extends Node

signal connected(transport: MatchTransport, peer_id: String)
signal disconnected(reason: String)
## An async LAN join failed (dead port, AP isolation). `from_host_id` = discovered Host id or "".
signal join_failed(ip: String, reason: String, from_host_id: String)
signal nearby_error(reason: String)

const LAST_IP_PATH: String = "user://last_lan_ip.txt"

var transport: MatchTransport = null
var is_host: bool = false
var lan: LanMatchTransport = null
var nearby: NearbyMatchTransport = null
var discovery: LanDiscovery = LanDiscovery.new()
var finder: HostFinder = HostFinder.new()
var reconnect_attempts: int = 0
var fsm_invalid_transitions: int = 0
var _had_connection_activity: bool = false
var _last_keepalive_ms: int = -1
var _keepalive_seq: int = 0


func _init() -> void:
	discovery.host_found.connect(finder.add_lan)
	discovery.host_lost.connect(finder.remove_lan)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	close()


func _process(_delta: float) -> void:
	if transport != null:
		transport.poll()
		_tick_keepalive()
		return
	if lan != null:
		lan.poll()
	if nearby != null:
		nearby.poll()
	discovery.poll()


## True while hosting and waiting for a Guest: a second Host tap must be a no-op then (owner
## crash report 2026-12-05: re-binding the live listener).
func is_advertising() -> bool:
	return is_host and transport == null and lan != null \
		and lan.fsm.state == ConnectionFsm.State.ADVERTISING


## Hosts on LAN `port` (+ UDP beacon) and Nearby. Returns `{"lan": bool, "nearby": bool}`; when
## both are false nothing can accept a Guest and the link is closed again (`is_host` false).
func host(nickname: String, port: int) -> Dictionary:
	if _had_connection_activity:
		reconnect_attempts += 1
	_had_connection_activity = true
	close()
	is_host = true
	var inst_id: String = "%08x" % (randi() & 0x7FFFFFFF)
	lan = _new_lan()
	var l: LanMatchTransport = lan
	l.peer_connected.connect(func(pid: String) -> void: adopt(l, pid))
	var lan_ok: bool = l.host(port) == OK
	if lan_ok:
		discovery.start_advertising(nickname, inst_id, l.bound_port)
	var nearby_ok: bool = _make_nearby(nickname, inst_id)
	if not lan_ok and not nearby_ok:
		close()
		is_host = false
	return {"lan": lan_ok, "nearby": nearby_ok}


## Scans Wi-Fi (UDP beacons) and, when available, Nearby. Returns whether Nearby scans too.
func scan() -> bool:
	if _had_connection_activity:
		reconnect_attempts += 1
	_had_connection_activity = true
	close()
	is_host = false
	finder.clear()
	discovery.start_scanning()
	return _make_nearby("", "")


## Starts an ENet join. False = it could not even start (link closed). An async failure later
## emits `join_failed`.
func join_lan(ip: String, port: int, from_host_id: String = "") -> bool:
	close()
	is_host = false
	lan = _new_lan()
	var l: LanMatchTransport = lan
	l.peer_connected.connect(func(pid: String) -> void: adopt(l, pid))
	l.connection_failed.connect(_on_lan_failed.bind(l, ip, from_host_id), CONNECT_DEFERRED)
	if l.join(ip, port) != OK:
		close()
		return false
	return true


## Joins a Host found by the Nearby scan. False = Nearby is not running.
func join_nearby(endpoint: String, nickname: String) -> bool:
	if nearby == null:
		return false
	discovery.stop()
	nearby.connect_to_host(endpoint, nickname)
	return true


## Makes `winner` THE transport (first one wins); public so tests can inject a fake transport.
func adopt(winner: MatchTransport, peer_id: String) -> void:
	if transport != null:
		return
	transport = winner
	_last_keepalive_ms = RealClock.now_ms()
	_keepalive_seq = 0
	discovery.stop()  # the Host stops advertising on BOTH transports at the first peer (§1)
	if lan != null and lan != winner:
		lan.close()
		lan = null
	if nearby != null and nearby != winner:
		nearby.close()
		nearby = null
	winner.peer_disconnected.connect(func(_id: String, reason: String) -> void: disconnected.emit(reason))
	connected.emit(winner, peer_id)


## Closes discovery and every transport and gives authority back to this device (solo default).
func close() -> void:
	discovery.stop()
	_harvest_fsm_errors(transport)
	_harvest_fsm_errors(lan)
	_harvest_fsm_errors(nearby)
	if transport != null:
		transport.close()
		transport = null
	if lan != null:
		lan.close()
		lan = null
	if nearby != null:
		nearby.close()
		nearby = null
	Authority.is_authority = true
	Authority.local_slot = 0
	_last_keepalive_ms = -1
	_keepalive_seq = 0


## Keeps `ConnectionFsm` alive across idle lobby / Garage / Arena / Rematch screens (`RealClock`).
func _tick_keepalive() -> void:
	if transport == null or not transport.is_connected_peer():
		return
	var stall_ms: int = Tuning.get_int("net.stall_timeout_ms") if Tuning != null else 3000
	var interval_ms: int = maxi(250, stall_ms / 3)
	var now_ms: int = RealClock.now_ms()
	if _last_keepalive_ms >= 0 and now_ms - _last_keepalive_ms < interval_ms:
		return
	_last_keepalive_ms = now_ms
	_keepalive_seq += 1
	transport.send_reliable(NetCodecReliable.encode_ping(_keepalive_seq, now_ms))


func diagnostics() -> Dictionary:
	var live_invalid: int = fsm_invalid_transitions
	var t_ref: MatchTransport = transport if transport != null else (nearby if nearby != null else lan)
	var bw: int = 0
	var bp_drops: int = 0
	if t_ref != null:
		var t_fsm: Variant = t_ref.get("fsm")
		if t_fsm is ConnectionFsm:
			live_invalid += (t_fsm as ConnectionFsm).invalid_transitions.size()
		if t_ref.get("bandwidth_quality") != null:
			bw = int(t_ref.get("bandwidth_quality"))
		if t_ref.get("backpressure_drops") != null:
			bp_drops = int(t_ref.get("backpressure_drops"))
	return {
		"transport": t_ref.transport_name() if t_ref != null else "none",
		"reconnect_attempts": reconnect_attempts,
		"fsm_invalid_transitions": live_invalid,
		"bandwidth_quality": bw,
		"backpressure_drops": bp_drops,
	}


func _harvest_fsm_errors(t: MatchTransport) -> void:
	if t == null:
		return
	var t_fsm: Variant = t.get("fsm")
	if t_fsm is ConnectionFsm:
		var c: ConnectionFsm = t_fsm
		fsm_invalid_transitions += c.invalid_transitions.size()
		c.invalid_transitions.clear()


## This device's LAN IPv4 for status lines, or `fallback` when there is none.
static func local_ip_or(fallback: String) -> String:
	var ip: String = LanMatchTransport.local_ipv4()
	return ip if ip != "" else fallback


## The last manually typed Host IP (Join-by-IP field), "" when none.
static func load_last_ip() -> String:
	if not FileAccess.file_exists(LAST_IP_PATH):
		return ""
	return FileAccess.get_file_as_string(LAST_IP_PATH).strip_edges()


static func save_last_ip(ip: String) -> void:
	var f: FileAccess = FileAccess.open(LAST_IP_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(ip)


func _new_lan() -> LanMatchTransport:
	var l: LanMatchTransport = LanMatchTransport.new(
		Tuning.get_int("net.stall_timeout_ms"), Tuning.get_int("net.end_timeout_ms"))
	l.fsm.on_log = func(ev: String, data: Dictionary) -> void:
		if FlightLog != null:
			FlightLog.note(FlightRecorder.Category.NET, "%s %s" % [ev, JSON.stringify(data)])
	return l


## `inst_id` non-empty = advertising (Host), empty = scanning.
func _make_nearby(nickname: String, inst_id: String) -> bool:
	if AndroidBridge == null or not AndroidBridge.is_available() or not AndroidBridge.has_wireless_permissions():
		return false
	nearby = NearbyMatchTransport.new(Tuning.get_int("net.stall_timeout_ms"), Tuning.get_int("net.end_timeout_ms"))
	var n: NearbyMatchTransport = nearby
	n.peer_connected.connect(func(pid: String) -> void: adopt(n, pid))
	n.connection_error.connect(func(reason: String) -> void: nearby_error.emit(reason))
	if inst_id != "":
		return n.start_advertising(nickname, inst_id)
	n.host_found.connect(finder.add_nearby)
	n.host_lost.connect(finder.remove_nearby)
	return n.start_scanning()


func _on_lan_failed(reason: String, l: LanMatchTransport, ip: String, from_host_id: String) -> void:
	if lan != l or transport != null:
		return  # stale: the player already moved on
	lan = null
	join_failed.emit(ip, reason, from_host_id)
