## One tick of player intent, shared by input (T-005), chassis (T-004b), bot (T-018) and net
## (ADR 0012). One-shot actions are monotonically increasing counters so a lost/duplicated
## packet can never drop or double a boost/special; deltas are wrap-aware in u8 space.
## Public fields + `copy()`, `equals()`, `boost_presses_since(other)`,
## `special_presses_since(other)`.
class_name PlayerInput
extends RefCounted

## -1 (full left) .. +1 (full right).
var steer: float = 0.0
## Throttle lever -1..+1: > 0 drive toward that share of top speed, 0 brake & hold, < 0 brake while
## rolling forward, then reverse (share of reverse speed). The chassis decides brake vs reverse.
var throttle: float = 0.0
var fire_held: bool = false
var boost_counter: int = 0
var special_counter: int = 0
var weapon_cycle_counter: int = 0


func copy() -> PlayerInput:
	var out: PlayerInput = PlayerInput.new()
	out.steer = steer
	out.throttle = throttle
	out.fire_held = fire_held
	out.boost_counter = boost_counter
	out.special_counter = special_counter
	out.weapon_cycle_counter = weapon_cycle_counter
	return out


## The same input with the car parked: brake, no fire; the one-shot counters keep running so
## presses made meanwhile are not replayed later (wrecked player in co-op, T-059).
func parked() -> PlayerInput:
	var out: PlayerInput = copy()
	out.steer = 0.0
	out.throttle = 0.0
	out.fire_held = false
	return out


func equals(other: PlayerInput) -> bool:
	return other != null and steer == other.steer and throttle == other.throttle \
			and fire_held == other.fire_held and boost_counter == other.boost_counter \
			and special_counter == other.special_counter \
			and weapon_cycle_counter == other.weapon_cycle_counter


## Boost presses since an older input (0 when `previous` is null or newer).
func boost_presses_since(previous: PlayerInput) -> int:
	return _u8_delta(boost_counter, previous.boost_counter if previous != null else 0)


func special_presses_since(previous: PlayerInput) -> int:
	return _u8_delta(special_counter, previous.special_counter if previous != null else 0)


func weapon_cycle_presses_since(previous: PlayerInput) -> int:
	return _u8_delta(weapon_cycle_counter, previous.weapon_cycle_counter if previous != null else 0)


static func _u8_delta(current: int, previous: int) -> int:
	var diff: int = ((current & 0xFF) - (previous & 0xFF)) & 0xFF
	return diff if diff < 128 else 0
