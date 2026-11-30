## Deterministic in-memory `MatchTransport` pair for headless tests (specs/networking.md §1,
## ADR 0012). Driven by `RealClock.now_ms()` with configurable one-way latency, jitter, and fast-path
## drop rate (reliable path never drops and stays strictly FIFO-ordered). Always copies bytes so
## callers never share mutable buffers or object references.
## Public: `create_pair(seed)`, `configure(latency_ms, jitter_ms, drop_rate)`, `connect_pair()`,
## `disconnect_pair(reason)`, `poll()`, `pending_count()`, `sent_reliable`, `sent_fast`, `dropped_fast`.
class_name LoopbackMatchTransport
extends MatchTransport

var peer_id: String = ""
var latency_ms: int = 0
var jitter_ms: int = 0
var drop_rate: float = 0.0
var sent_reliable: int = 0
var sent_fast: int = 0
var dropped_fast: int = 0

var _peer_ref: WeakRef = null
var _connected: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _inbox: Array[Dictionary] = []
var _last_reliable_deliver_ms: int = 0
var _seq: int = 0


## Creates a linked `[host_side, guest_side]` pair with deterministic RNG seed.
## Never use this class's own name at runtime inside it (`LoopbackMatchTransport.new()`,
## `Array[...]`, `as`, or a typed var assigned from a Variant): when `MatchTransport` is loaded
## first, Godot 4.6 then leaks scripts at exit ("resources still in use"). Use `new()` instead.
static func create_pair(rng_seed: int = 1) -> Array[MatchTransport]:
	var host: LoopbackMatchTransport = new()
	var guest: LoopbackMatchTransport = new()
	host.peer_id = "guest"
	guest.peer_id = "host"
	host._peer_ref = weakref(guest)
	guest._peer_ref = weakref(host)
	host._rng.seed = rng_seed
	guest._rng.seed = rng_seed ^ 0x5A5A5A5A
	return [host, guest]


## Peer side typed as the base class on purpose (see `create_pair`); its private state is
## reached through `get`/`set`/`call`.
func _peer() -> MatchTransport:
	if _peer_ref == null:
		return null
	var peer: MatchTransport = _peer_ref.get_ref()
	return peer


func configure(p_latency_ms: int, p_jitter_ms: int = 0, p_drop_rate: float = 0.0) -> void:
	latency_ms = maxi(0, p_latency_ms)
	jitter_ms = maxi(0, p_jitter_ms)
	drop_rate = clampf(p_drop_rate, 0.0, 1.0)


func connect_pair() -> void:
	var peer: MatchTransport = _peer()
	if peer == null or _connected:
		return
	_connected = true
	peer.set("_connected", true)
	peer_connected.emit(peer_id)
	peer.peer_connected.emit(str(peer.get("peer_id")))


func disconnect_pair(reason: String = "closed") -> void:
	if not _connected:
		return
	_connected = false
	_inbox.clear()
	var peer: MatchTransport = _peer()
	if peer != null and peer.is_connected_peer():
		peer.set("_connected", false)
		peer.call("_clear_inbox")
		peer_disconnected.emit(peer_id, reason)
		peer.peer_disconnected.emit(str(peer.get("peer_id")), reason)
	else:
		peer_disconnected.emit(peer_id, reason)


func send_reliable(bytes: PackedByteArray) -> bool:
	var peer: MatchTransport = _peer()
	if not _connected or peer == null:
		return false
	sent_reliable += 1
	var deliver_ms: int = _compute_deliver_ms(true)
	peer.call("_enqueue", bytes.duplicate(), true, deliver_ms)
	return true


func send_fast(bytes: PackedByteArray) -> bool:
	var peer: MatchTransport = _peer()
	if not _connected or peer == null:
		return false
	sent_fast += 1
	if drop_rate > 0.0 and _rng.randf() < drop_rate:
		dropped_fast += 1
		return true
	var deliver_ms: int = _compute_deliver_ms(false)
	peer.call("_enqueue", bytes.duplicate(), false, deliver_ms)
	return true


func poll() -> void:
	if not _connected or _inbox.is_empty():
		return
	var now: int = RealClock.now_ms()
	var ready: Array[Dictionary] = []
	var remaining: Array[Dictionary] = []
	for item: Dictionary in _inbox:
		if int(item["deliver_ms"]) <= now:
			ready.append(item)
		else:
			remaining.append(item)
	_inbox = remaining
	ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: int = int(a["deliver_ms"])
		var db: int = int(b["deliver_ms"])
		if da != db:
			return da < db
		return int(a["seq"]) < int(b["seq"]))
	for item: Dictionary in ready:
		if not _connected:
			return
		var payload: PackedByteArray = item["bytes"]
		packet_received.emit(payload.duplicate(), bool(item["reliable"]))


func close() -> void:
	disconnect_pair("closed")


func is_connected_peer() -> bool:
	return _connected


func pending_count() -> int:
	return _inbox.size()


func transport_name() -> String:
	return "loopback"


func _clear_inbox() -> void:
	_inbox.clear()


func _enqueue(bytes: PackedByteArray, reliable: bool, deliver_ms: int) -> void:
	_seq += 1
	_inbox.append({"bytes": bytes, "reliable": reliable, "deliver_ms": deliver_ms, "seq": _seq})


func _compute_deliver_ms(reliable: bool) -> int:
	var now: int = RealClock.now_ms()
	var jitter: int = _rng.randi_range(-jitter_ms, jitter_ms) if jitter_ms > 0 else 0
	var delay: int = maxi(0, latency_ms + jitter)
	var deliver_ms: int = now + delay
	if reliable:
		# Reliable channel never reorders behind an earlier reliable packet.
		deliver_ms = maxi(deliver_ms, _last_reliable_deliver_ms)
		_last_reliable_deliver_ms = deliver_ms
	return deliver_ms
