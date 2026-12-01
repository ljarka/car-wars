## Hard launch / hard brake detection from the car's real longitudinal acceleration (ADR 0018):
## low-passed `d(forward_speed)/dt` on simulation time (`haptics.accel_smoothing_hz`). Hard launch
## = acceleration >= `haptics.hard_launch_accel_mps2` while the lever is forward; hard brake =
## deceleration >= `haptics.hard_brake_decel_mps2` while the lever is back and the car still rolls
## forward faster than `haptics.hard_brake_min_mps`. Lever gating keeps crashes out. Each fires
## once and re-arms when the acceleration falls below `REARM_FRACTION` of its threshold.
## Public: `Kind`, `accel_mps2`, `update(forward_speed, throttle, sim_delta) -> Kind`, `reset()`.
class_name AccelFeel
extends RefCounted

enum Kind { NONE, HARD_LAUNCH, HARD_BRAKE }

## Hysteresis and cooldown of the one-shot detectors (not gameplay numbers).
const REARM_FRACTION: float = 0.5
const COOLDOWN_S: float = 1.6
const LAUNCH_MIN_THROTTLE: float = 0.75
const LAUNCH_MAX_SPEED_MPS: float = 12.0
const BRAKE_MIN_THROTTLE: float = -0.5

var accel_mps2: float = 0.0
var _config: TuningConfig
var _last_speed: float = 0.0
var _has_sample: bool = false
var _launch_armed: bool = true
var _brake_armed: bool = true
var _cooldown_left_s: float = 0.0


func _init(config: TuningConfig) -> void:
	_config = config


func reset() -> void:
	accel_mps2 = 0.0
	_has_sample = false
	_launch_armed = true
	_brake_armed = true
	_cooldown_left_s = 0.0


func update(forward_speed: float, throttle: float, sim_delta: float) -> Kind:
	if sim_delta <= 0.0:
		return Kind.NONE
	if _cooldown_left_s > 0.0:
		_cooldown_left_s = maxf(0.0, _cooldown_left_s - sim_delta)
	if not _has_sample:
		_has_sample = true
		_last_speed = forward_speed
		return Kind.NONE
	var raw: float = (forward_speed - _last_speed) / sim_delta
	_last_speed = forward_speed
	var alpha: float = 1.0 - exp(-TAU * _config.get_float("haptics.accel_smoothing_hz") * sim_delta)
	accel_mps2 = lerpf(accel_mps2, raw, alpha)
	var launch: float = _config.get_float("haptics.hard_launch_accel_mps2")
	var brake: float = _config.get_float("haptics.hard_brake_decel_mps2")
	if accel_mps2 < launch * REARM_FRACTION:
		_launch_armed = true
	if -accel_mps2 < brake * REARM_FRACTION:
		_brake_armed = true
	if _cooldown_left_s > 0.0:
		return Kind.NONE
	if _launch_armed and throttle >= LAUNCH_MIN_THROTTLE and forward_speed <= LAUNCH_MAX_SPEED_MPS \
			and accel_mps2 >= launch:
		_launch_armed = false
		_cooldown_left_s = COOLDOWN_S
		return Kind.HARD_LAUNCH
	if _brake_armed and throttle <= BRAKE_MIN_THROTTLE and -accel_mps2 >= brake \
			and forward_speed > _config.get_float("haptics.hard_brake_min_mps"):
		_brake_armed = false
		_cooldown_left_s = COOLDOWN_S
		return Kind.HARD_BRAKE
	return Kind.NONE
