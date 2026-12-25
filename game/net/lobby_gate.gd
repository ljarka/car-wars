## Nearby bandwidth gate (specs/networking.md §2, T-023): a Nearby link starts on Bluetooth
## (MEDIUM); the match waits for `HIGH` (Wi-Fi) or `net.nearby_upgrade_wait_s` (real time, counted
## from `peer_connected`) — whichever comes first. Pure `RefCounted` on `RealClock` ms; inactive
## (always open) for LAN / loopback. A timeout start is flagged `timed_out` so the session can log
## `[NET] started_without_wifi_upgrade`.
## Public: `QUALITY_HIGH`, `active`, `quality`, `timed_out`, `arm(now_ms, wait_s)`,
## `arm_for(transport, on_bandwidth)`, `disarm(transport, on_bandwidth)`,
## `set_quality(q)`, `is_open(now_ms) -> bool`.
class_name LobbyGate
extends RefCounted

const QUALITY_HIGH: int = 3  # Nearby BandwidthInfo: UNKNOWN 0, LOW 1, MEDIUM 2, HIGH 3

var active: bool = false
var quality: int = 0
var timed_out: bool = false

var _deadline_ms: float = -1.0


func arm(now_ms: float, wait_s: float) -> void:
	active = true
	timed_out = false
	_deadline_ms = now_ms + wait_s * 1000.0


## Nearby only: the upgrade timer starts at `peer_connected`; duck-typed so the base
## `MatchTransport` interface stays free of Nearby specifics (LAN / loopback = gate inactive).
func arm_for(transport: MatchTransport, on_bandwidth: Callable) -> void:
	if transport == null or transport.transport_name() != "nearby":
		return
	arm(RealClock.now_ms(), Tuning.get_float("net.nearby_upgrade_wait_s"))
	var q: Variant = transport.get("bandwidth_quality")
	if q != null:
		set_quality(int(q))
	if transport.has_signal("bandwidth_changed") and not transport.is_connected("bandwidth_changed", on_bandwidth):
		transport.connect("bandwidth_changed", on_bandwidth)


func disarm(transport: MatchTransport, on_bandwidth: Callable) -> void:
	active = false
	if transport.has_signal("bandwidth_changed") and transport.is_connected("bandwidth_changed", on_bandwidth):
		transport.disconnect("bandwidth_changed", on_bandwidth)


func set_quality(q: int) -> void:
	quality = q


func is_open(now_ms: float) -> bool:
	if not active or quality >= QUALITY_HIGH:
		return true
	if now_ms >= _deadline_ms:
		timed_out = true
		return true
	return false
