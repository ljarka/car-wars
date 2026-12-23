## Tilt steering from `Input.get_gravity()` (ADR 0011, specs/game-design.md §2.1). Godot 4.6.3
## hands Android gravity over screen-rotated (GodotInputHandler.java:780-820) and negated
## (InputEventRunnable.java:328): held in landscape it reads (0, -9.81, 0) and turning the phone
## clockwise (steer right) adds +x. Roll = atan2(g.x, -g.y); right-positive gyro rate = -gyro.z.
## Pipeline: (rotate if not screen aligned) -> roll -> low-pass (`gyro_smoothing_hz`, real time)
## + optional gyro blend -> minus neutral -> deadzone / max tilt / curve -> invert.
## Public: `screen_aligned`, `update(gravity, gyro, real_dt, display_rotation) -> float` (steer),
## `calibrate()`, `try_auto_center(now_ms)`, `needs_center`, `reset()`, raw values `raw_gravity`, `raw_roll_deg`, `filtered_roll_deg`,
## `neutral_deg`, `steer`, static `roll_deg(gravity)`, `align(v, rotation)`, `shape(angle_deg, cfg)`.
class_name GyroProcessor
extends RefCounted

## Hysteresis threshold (m/s^2) to detect Godot Android's stale `cachedRotation` after a 180 deg
## landscape <-> reverse-landscape flip (Android skips `onConfigurationChanged` on 180 deg turns).
const FLIP_180_Y_THRESHOLD: float = 1.5
## Shorter gravity vectors (m/s^2) mean no sensor (desktop) or free fall.
const MIN_GRAVITY: float = 0.1

var screen_aligned: bool = true
var raw_gravity: Vector3 = Vector3.ZERO
var raw_roll_deg: float = 0.0
var filtered_roll_deg: float = 0.0
var neutral_deg: float = 0.0
var steer: float = 0.0
var _config: TuningConfig
var _has_sample: bool = false
var _flipped_180: bool = false
## No neutral captured since start / `reset()`: `try_auto_center` takes one from a settled grip.
var needs_center: bool = true
var _settle_ref_deg: float = INF
var _settle_since_ms: float = 0.0


func _init(config: TuningConfig, aligned: bool = true) -> void:
	_config = config
	screen_aligned = aligned


## One real-time update; returns the shaped steer value in -1..1 (+ = right).
func update(gravity: Vector3, gyro: Vector3, real_dt: float, display_rotation: int) -> float:
	raw_gravity = gravity
	var g: Vector3 = gravity if screen_aligned else align(gravity, display_rotation)
	var w: Vector3 = gyro if screen_aligned else align(gyro, display_rotation)
	if g.length() < MIN_GRAVITY:  # keep the last value
		return steer
	if screen_aligned:
		var was_flipped: bool = _flipped_180
		if g.y > FLIP_180_Y_THRESHOLD:
			_flipped_180 = true
		elif g.y < -FLIP_180_Y_THRESHOLD:
			_flipped_180 = false
		if _flipped_180:
			g = Vector3(-g.x, -g.y, g.z)
		if _flipped_180 != was_flipped:
			_has_sample = false
	raw_roll_deg = roll_deg(g)
	if not _has_sample:
		filtered_roll_deg = raw_roll_deg
		_has_sample = true
	else:
		var hz: float = _config.get_float("controls.gyro_smoothing_hz")
		var alpha: float = 1.0 - exp(-TAU * hz * maxf(real_dt, 0.0))
		var blend: float = _config.get_float("controls.gyro_blend")
		var predicted: float = filtered_roll_deg + rad_to_deg(-w.z) * real_dt
		var base: float = lerpf(filtered_roll_deg, predicted, blend)
		filtered_roll_deg = lerpf(base, raw_roll_deg, alpha)
	steer = shape(filtered_roll_deg - neutral_deg, _config)
	return steer


## Current filtered roll becomes neutral (every 3-2-1 countdown, Pause "re-center").
func calibrate() -> void:
	neutral_deg = filtered_roll_deg
	steer = 0.0
	needs_center = false


## Auto neutral only from a plausible landscape grip held still for `auto_center_settle_ms`
## (real time): a portrait first sample, the emulator default or a fused gravity sensor still
## swinging into landscape would otherwise offset the neutral and pin the steering.
func try_auto_center(now_ms: float) -> void:
	if not needs_center:
		return
	if raw_gravity.length() < MIN_GRAVITY \
			or absf(filtered_roll_deg) > _config.get_float("controls.gyro_max_tilt_deg") \
			or absf(filtered_roll_deg - _settle_ref_deg) > _config.get_float("controls.gyro_deadzone_deg"):
		_settle_ref_deg = filtered_roll_deg
		_settle_since_ms = now_ms
	elif now_ms - _settle_since_ms >= _config.get_float("controls.auto_center_settle_ms"):
		calibrate()


## Clears filter history and neutral offset (e.g. after a 180 deg display rotation).
func reset() -> void:
	needs_center = true
	_settle_ref_deg = INF
	_has_sample = false
	filtered_roll_deg = 0.0
	neutral_deg = 0.0
	steer = 0.0


static func roll_deg(gravity: Vector3) -> float:
	return rad_to_deg(atan2(gravity.x, -gravity.y))


## Device-natural vector -> screen space, the same mapping as GodotInputHandler.onSensorChanged.
static func align(v: Vector3, display_rotation: int) -> Vector3:
	match display_rotation:
		1:
			return Vector3(-v.y, v.x, v.z)
		2:
			return Vector3(-v.x, -v.y, v.z)
		3:
			return Vector3(v.y, -v.x, v.z)
	return v


## Deadzone -> normalized -> sign(x) * |x|^curve -> clamp -> optional invert.
static func shape(angle_deg: float, cfg: TuningConfig) -> float:
	var deadzone: float = cfg.get_float("controls.gyro_deadzone_deg")
	var max_tilt: float = cfg.get_float("controls.gyro_max_tilt_deg")
	var magnitude: float = absf(angle_deg)
	if magnitude <= deadzone:
		return 0.0
	var x: float = clampf((magnitude - deadzone) / maxf(max_tilt - deadzone, 0.001), 0.0, 1.0)
	var value: float = signf(angle_deg) * pow(x, cfg.get_float("controls.gyro_curve_exp"))
	return -value if cfg.get_bool("controls.tilt_invert") else value
