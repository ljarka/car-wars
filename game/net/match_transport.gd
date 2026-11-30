## Abstract transport interface for all 2P multiplayer (ADR 0004, specs/networking.md §1).
## Lobby and battle sessions talk only to `MatchTransport`; concrete implementations are
## `LoopbackMatchTransport` (T-008a), `LanMatchTransport` (T-008c), and `NearbyMatchTransport`
## (T-009). All payloads are raw `PackedByteArray` bytes, never object references.
## Public: signals `peer_connected`, `peer_disconnected`, `packet_received`; methods
## `send_reliable`, `send_fast`, `poll`, `close`, `is_connected_peer`, `transport_name`.
class_name MatchTransport
extends RefCounted

signal peer_connected(peer_id: String)
signal peer_disconnected(peer_id: String, reason: String)
signal packet_received(bytes: PackedByteArray, reliable: bool)


func send_reliable(_bytes: PackedByteArray) -> bool:
	push_error("MatchTransport.send_reliable must be overridden")
	return false


func send_fast(_bytes: PackedByteArray) -> bool:
	push_error("MatchTransport.send_fast must be overridden")
	return false


func poll() -> void:
	pass


func close() -> void:
	pass


func is_connected_peer() -> bool:
	return false


func transport_name() -> String:
	return "base"
