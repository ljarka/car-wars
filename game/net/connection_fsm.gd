## Transport-agnostic 2P connection FSM (specs/networking.md §1.2, ADR 0012).
## Pure `RefCounted` driven by `RealClock.now_ms()`: tracks `IDLE -> PERMISSION_GATE ->
## SCANNING|ADVERTISING -> CONNECTING -> CONNECTED -> STALLED -> CONNECTED|ENDED`.
## `STALLED` triggers after `stall_timeout_ms` (default 3000 ms) without packets; `ENDED` after
## `end_timeout_ms` (default 8000 ms) total or immediately on transport disconnect.
## Public: `State`, `state`, `transition(to)`, `mark_packet_received()`, `on_transport_disconnected()`,
## `tick()`, `reset()`, `state_name(s)`, signals `state_changed`, `invalid_transition`.
class_name ConnectionFsm
extends RefCounted

enum State {
	IDLE,
	PERMISSION_GATE,
	SCANNING,
	ADVERTISING,
	CONNECTING,
	CONNECTED,
	STALLED,
	ENDED,
}

const STATE_NAMES: PackedStringArray = [
	"IDLE", "PERMISSION_GATE", "SCANNING", "ADVERTISING",
	"CONNECTING", "CONNECTED", "STALLED", "ENDED",
]

const ALLOWED: Dictionary = {
	State.IDLE: [State.PERMISSION_GATE, State.SCANNING, State.ADVERTISING, State.ENDED],
	State.PERMISSION_GATE: [State.SCANNING, State.ADVERTISING, State.ENDED],
	State.SCANNING: [State.CONNECTING, State.ENDED, State.IDLE],
	State.ADVERTISING: [State.CONNECTING, State.ENDED, State.IDLE],
	State.CONNECTING: [State.CONNECTED, State.ENDED],
	State.CONNECTED: [State.STALLED, State.ENDED],
	State.STALLED: [State.CONNECTED, State.ENDED],
	State.ENDED: [],
}

signal state_changed(from_state: State, to_state: State, reason: String)
signal invalid_transition(from_state: State, to_state: State)

var state: State = State.IDLE
var stall_timeout_ms: int = 3000
var end_timeout_ms: int = 8000
var last_packet_ms: int = 0
var invalid_transitions: Array[Dictionary] = []
var on_log: Callable = Callable()


func _init(p_stall_ms: int = 3000, p_end_ms: int = 8000) -> void:
	stall_timeout_ms = p_stall_ms
	end_timeout_ms = p_end_ms


static func state_name(s: State) -> String:
	return STATE_NAMES[int(s)] if int(s) >= 0 and int(s) < STATE_NAMES.size() else "UNKNOWN"


func transition(to_state: State, reason: String = "") -> bool:
	if to_state == state:
		return false
	var allowed_list: Array = ALLOWED.get(state, [])
	if not allowed_list.has(to_state):
		var record: Dictionary = {"from": state_name(state), "to": state_name(to_state)}
		invalid_transitions.append(record)
		if on_log.is_valid():
			on_log.call("fsm_invalid_transition", record)
		invalid_transition.emit(state, to_state)
		return false
	var prev: State = state
	state = to_state
	if to_state == State.CONNECTED:
		last_packet_ms = RealClock.now_ms()
	state_changed.emit(prev, to_state, reason)
	return true


## Records packet arrival on `RealClock`; recovers `STALLED -> CONNECTED`.
func mark_packet_received() -> void:
	last_packet_ms = RealClock.now_ms()
	if state == State.STALLED:
		transition(State.CONNECTED, "packet_resumed")


## Transport-level disconnect goes straight to `ENDED` (no reconnect inside stall window).
func on_transport_disconnected(reason: String = "peer_disconnected") -> void:
	if state == State.ENDED or state == State.IDLE:
		return
	transition(State.ENDED, reason)


## Advances liveness timers on `RealClock`: `CONNECTED -> STALLED` at 3 s, `STALLED -> ENDED` at 8 s.
func tick() -> void:
	if state != State.CONNECTED and state != State.STALLED:
		return
	var elapsed: int = RealClock.now_ms() - last_packet_ms
	if state == State.CONNECTED and elapsed >= stall_timeout_ms:
		transition(State.STALLED, "stall_timeout")
	if state == State.STALLED and elapsed >= end_timeout_ms:
		transition(State.ENDED, "end_timeout")


## Resets a terminal `ENDED` (or any) FSM back to `IDLE` for a new session.
func reset() -> void:
	var prev: State = state
	state = State.IDLE
	last_packet_ms = 0
	if prev != State.IDLE:
		state_changed.emit(prev, State.IDLE, "reset")
