## T-023 test fake: a synchronous Nearby-like transport pair for the bandwidth-gate tests
## (`tests/unit/test_lobby_session.gd`). `transport_name() == "nearby"` + `bandwidth_quality` /
## `bandwidth_changed` are what `MatchSession` duck-types; delivery is immediate (no clock).
## Kept as a standalone script (not an inner class) and used through base-typed vars + `set` /
## `emit_signal` to avoid the Godot 4.6 script-leak gotcha (game/net/AGENTS.md).
extends MatchTransport

signal bandwidth_changed(quality: int)

var bandwidth_quality: int = 0
## Weak peer ref (like LoopbackMatchTransport): two strong refs would be a RefCounted cycle leak.
var peer_ref: WeakRef = null


func send_reliable(bytes: PackedByteArray) -> bool:
	var p: MatchTransport = peer_ref.get_ref() if peer_ref != null else null
	if p != null:
		p.packet_received.emit(bytes, true)
	return true


func send_fast(_bytes: PackedByteArray) -> bool:
	return true


func is_connected_peer() -> bool:
	return true


func transport_name() -> String:
	return "nearby"