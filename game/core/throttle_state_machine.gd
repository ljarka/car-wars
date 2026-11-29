## Throttle state machine driven by left-zone swipes (specs/game-design.md §2.2):
## Swipe Up: REVERSE -> STOP -> DRIVE (DRIVE stays). Swipe Down: brake to STOP above
## `driving.brake_to_reverse_speed_mps`, else REVERSE. Double Swipe Up always ends in DRIVE (the
## boost itself is decided by BoostMeter). DRIVE = full auto-throttle; STOP brakes and holds.
## Public: `State`, `state`, `swipe_up() -> bool`, `swipe_down(forward_speed) -> bool`,
## `double_swipe_up() -> bool` (each returns whether the state changed), `throttle_axis()`,
## `is_braking()`, `reset(state := STOP)`.
class_name ThrottleStateMachine
extends RefCounted

enum State { REVERSE = -1, STOP = 0, DRIVE = 1 }

var state: State = State.STOP
var _config: TuningConfig


func _init(config: TuningConfig, initial: State = State.STOP) -> void:
	_config = config
	state = initial


func reset(initial: State = State.STOP) -> void:
	state = initial


func swipe_up() -> bool:
	match state:
		State.REVERSE:
			return _change(State.STOP)
		State.STOP:
			return _change(State.DRIVE)
	return false


## `forward_speed` in m/s along the car's forward axis (negative when rolling backwards).
func swipe_down(forward_speed: float) -> bool:
	if forward_speed > _config.get_float("driving.brake_to_reverse_speed_mps"):
		return _change(State.STOP)
	return _change(State.REVERSE)


func double_swipe_up() -> bool:
	return _change(State.DRIVE)


## +1 full auto-throttle (DRIVE), 0 brake/hold (STOP), -1 reverse (REVERSE).
func throttle_axis() -> float:
	return float(state)


func is_braking() -> bool:
	return state == State.STOP


func _change(next: State) -> bool:
	if next == state:
		return false
	state = next
	return true
