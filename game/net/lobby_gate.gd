## Nearby bandwidth gate (specs/networking.md §2, T-023): a Nearby link starts on Bluetooth
## (MEDIUM); the match waits for `HIGH` (Wi-Fi) or `net.nearby_upgrade_wait_s` (real time, counted
## from `peer_connected`) — whichever comes first. Pure `RefCounted` on `RealClock` ms; inactive
## (always open) for LAN / loopback. A timeout start is flagged `timed_out` so the session can log
## `[NET] started_without_wifi_upgrade`.
## Public: `QUALITY_HIGH`, `active`, `quality`, `timed_out`, `arm(now_ms, wait_s)`,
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


func set_quality(q: int) -> void:
	quality = q


func is_open(now_ms: float) -> bool:
	if not active or quality >= QUALITY_HIGH:
		return true
	if now_ms >= _deadline_ms:
		timed_out = true
		return true
	return false
