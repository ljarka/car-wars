## On-screen stick for tilt OFF (specs/game-design.md §2.1): a knob in a ring, bottom-right corner.
## x steers (-1 left .. +1 right), up = throttle forward, down = brake / reverse (same meaning as the
## throttle slider). The knob springs back to the centre on release. Grab, release and grab again
## within `controls.throttle_double_tap_ms` requests a Boost. Per-axis deadzone
## `controls.stick_deadzone`. Viewport px.
## Public: `center`, `radius`, `knob_radius`, `grabbed`, `touch_index`, `offset` (-1..1 per axis,
## screen y down), `configure(center, radius, knob_radius)`, `hit(pos) -> bool`,
## `grab(index, pos, now_ms) -> bool` (true = Boost double tap), `drag(index, pos)`,
## `release(index, now_ms) -> bool`, `steer()`, `throttle()`, `knob_center()`, `reset()`.
class_name VirtualStick
extends RefCounted

var center: Vector2 = Vector2.ZERO
var radius: float = 1.0
var knob_radius: float = 0.0
var grabbed: bool = false
var touch_index: int = -1
var offset: Vector2 = Vector2.ZERO
var _config: TuningConfig
var _last_release_ms: float = -INF


func _init(config: TuningConfig) -> void:
	_config = config


func configure(stick_center: Vector2, ring_radius: float, knob: float) -> void:
	center = stick_center
	radius = maxf(ring_radius, 1.0)
	knob_radius = knob


func reset() -> void:
	grabbed = false
	touch_index = -1
	offset = Vector2.ZERO
	_last_release_ms = -INF


func hit(pos: Vector2) -> bool:
	return pos.distance_to(center) <= radius


## Returns true when this grab completes a double tap (Boost request).
func grab(index: int, pos: Vector2, now_ms: float) -> bool:
	if grabbed:
		return false
	grabbed = true
	touch_index = index
	drag(index, pos)
	var double_tap: bool = now_ms - _last_release_ms <= _config.get_float("controls.throttle_double_tap_ms")
	if double_tap:
		_last_release_ms = -INF
	return double_tap


func drag(index: int, pos: Vector2) -> void:
	if not grabbed or index != touch_index:
		return
	offset = ((pos - center) / radius).limit_length(1.0)


func release(index: int, now_ms: float) -> bool:
	if not grabbed or index != touch_index:
		return false
	grabbed = false
	touch_index = -1
	offset = Vector2.ZERO
	_last_release_ms = now_ms
	return true


func steer() -> float:
	return _dead(offset.x)


func throttle() -> float:
	return _dead(-offset.y)


func knob_center() -> Vector2:
	return center + offset * radius


func _dead(axis: float) -> float:
	var deadzone: float = _config.get_float("controls.stick_deadzone")
	var magnitude: float = absf(axis)
	if magnitude <= deadzone:
		return 0.0
	return signf(axis) * clampf((magnitude - deadzone) / maxf(1.0 - deadzone, 0.001), 0.0, 1.0)
