## Boost meter 0..`driving.boost_meter_max` (specs/game-design.md §2.2). Starts each round at
## `boost_meter_start`, recharges `boost_recharge_per_s` (+`boost_drift_recharge_per_s` while
## drifting), Boost Pads add `boost_pad_amount`, a boost costs `boost_cost` and lasts
## `boost_duration_s` of **simulation** time. Separate class so the Host owns it in 2P (ADR 0012).
## Public: `value`, `tick(sim_delta, drifting)`, `can_boost()`, `try_activate() -> bool`,
## `add_pad()`, `is_active()`, `remaining_s()`, `speed_multiplier()`, `reset_round()`.
class_name BoostMeter
extends RefCounted

## Float error of summed sim steps (108 x 1/60 is not exactly 1.8); not a gameplay number.
const END_EPSILON_S: float = 1e-9

var value: float = 0.0
var _active_left_s: float = 0.0
var _config: TuningConfig


func _init(config: TuningConfig) -> void:
	_config = config
	reset_round()


func reset_round() -> void:
	value = _config.get_float("driving.boost_meter_start")
	_active_left_s = 0.0


## Advance by one simulation step (scaled delta).
func tick(sim_delta: float, drifting: bool) -> void:
	var rate: float = _config.get_float("driving.boost_recharge_per_s")
	if drifting:
		rate += _config.get_float("driving.boost_drift_recharge_per_s")
	_add(rate * sim_delta)
	_active_left_s -= sim_delta
	if _active_left_s <= END_EPSILON_S:
		_active_left_s = 0.0


func can_boost() -> bool:
	return value >= _config.get_float("driving.boost_cost")


## Spends `boost_cost` and starts a boost; false ("denied" blip) when the meter is too low.
func try_activate() -> bool:
	if not can_boost():
		return false
	value -= _config.get_float("driving.boost_cost")
	_active_left_s = _config.get_float("driving.boost_duration_s")
	return true


func add_pad() -> void:
	_add(_config.get_float("driving.boost_pad_amount"))


func is_active() -> bool:
	return _active_left_s > 0.0


func remaining_s() -> float:
	return _active_left_s


## Top-speed multiplier for the chassis (1.0 when no boost is running).
func speed_multiplier() -> float:
	return _config.get_float("driving.boost_speed_mult") if is_active() else 1.0


func _add(amount: float) -> void:
	value = clampf(value + amount, 0.0, _config.get_float("driving.boost_meter_max"))
