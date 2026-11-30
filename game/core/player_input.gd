## One tick of player intent, shared by input (T-005), chassis (T-004b), bot (T-018) and net
## (ADR 0012). One-shot actions are monotonically increasing counters so a lost/duplicated
## packet can never drop or double a boost/special; deltas are wrap-aware in u8 space.
## Public fields + `copy()`, `equals()`, `boost_presses_since(other)`,
## `special_presses_since(other)`.
class_name PlayerInput
extends RefCounted

## -1 (full left) .. +1 (full right).
var steer: float = 0.0
## ThrottleStateMachine.State value: -1 REVERSE, 0 STOP, 1 DRIVE.
var throttle_state: int = 0
var fire_held: bool = false
var boost_counter: int = 0
var special_counter: int = 0


func copy() -> PlayerInput:
	var out: PlayerInput = PlayerInput.new()
	out.steer = steer
	out.throttle_state = throttle_state
	out.fire_held = fire_held
	out.boost_counter = boost_counter
	out.special_counter = special_counter
	return out


func equals(other: PlayerInput) -> bool:
	return other != null and steer == other.steer and throttle_state == other.throttle_state \
			and fire_held == other.fire_held and boost_counter == other.boost_counter \
			and special_counter == other.special_counter


## Boost presses since an older input (0 when `previous` is null or newer).
func boost_presses_since(previous: PlayerInput) -> int:
	return _u8_delta(boost_counter, previous.boost_counter if previous != null else 0)


func special_presses_since(previous: PlayerInput) -> int:
	return _u8_delta(special_counter, previous.special_counter if previous != null else 0)


static func _u8_delta(current: int, previous: int) -> int:
	var diff: int = ((current & 0xFF) - (previous & 0xFF)) & 0xFF
	return diff if diff < 128 else 0
