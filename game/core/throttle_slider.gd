## Vertical throttle slider in the bottom-left corner (specs/game-design.md §2.2, tilt ON): the knob
## rests in the middle (`value = 0`, brake & hold); up = drive (top = full speed), down = brake while
## rolling forward, reverse once stopped (the chassis decides with its speed). The knob stays where it
## is released (throttle lever) unless `controls.throttle_spring_return`. Touching the knob grabs it
## without a jump; touching the track jumps the knob to the finger. A double tap on the knob while it
## sits at the top (`value >= controls.throttle_boost_min`) requests a Boost. Fast moves past
## `±controls.throttle_hard_level` report hard launch / hard brake (haptics). Real time, viewport px.
## Public: `Event` (bit flags), `value`, `grabbed`, `touch_index`, `track`, `knob_radius`,
## `configure(track, knob_radius)`, `knob_center()`, `travel()`, `value_at(y)`,
## `grab(index, pos, now_ms, forward_speed) -> int`, `drag(index, pos, now_ms, forward_speed) -> int`,
## `release(index) -> bool`, `nudge(step)`, `at_top()`, `reset()`.
class_name ThrottleSlider
extends RefCounted

enum Event { NONE = 0, GRAB = 1, BOOST = 2, HARD_LAUNCH = 4, HARD_BRAKE = 8 }

## Shortest time step for the flick-rate estimate (touch events can share a timestamp).
const MIN_RATE_DT_MS: float = 4.0
## Smoothing of the flick rate between drag events (0 = keep old, 1 = newest only).
const RATE_SMOOTHING: float = 0.6
## A touch this close to the knob (in knob radii) grabs it without jumping.
const KNOB_GRAB_RADII: float = 1.25

var value: float = 0.0
var grabbed: bool = false
var touch_index: int = -1
var track: Rect2 = Rect2()
var knob_radius: float = 0.0
var _config: TuningConfig
var _grab_offset: float = 0.0
var _last_top_tap_ms: float = -INF
var _sample_ms: float = 0.0
var _rate: float = 0.0


func _init(config: TuningConfig) -> void:
	_config = config


func configure(track_rect: Rect2, radius: float) -> void:
	track = track_rect
	knob_radius = radius


func reset() -> void:
	value = 0.0
	grabbed = false
	touch_index = -1
	_last_top_tap_ms = -INF
	_rate = 0.0


## Knob travel from the centre to either end, in px.
func travel() -> float:
	return maxf(track.size.y * 0.5 - knob_radius, 1.0)


func knob_center() -> Vector2:
	return track.get_center() - Vector2(0.0, value * travel())


## Raw (unsnapped) value under a viewport y coordinate.
func value_at(y: float) -> float:
	return clampf((track.get_center().y - y) / travel(), -1.0, 1.0)


func at_top() -> bool:
	return value >= _config.get_float("controls.throttle_boost_min")


func grab(index: int, pos: Vector2, now_ms: float, forward_speed: float) -> int:
	if grabbed:
		return Event.NONE
	grabbed = true
	touch_index = index
	_rate = 0.0
	_sample_ms = now_ms
	var events: int = Event.GRAB
	var knob: Vector2 = knob_center()
	if absf(pos.y - knob.y) <= knob_radius * KNOB_GRAB_RADII:
		_grab_offset = pos.y - knob.y
		if at_top():
			if now_ms - _last_top_tap_ms <= _config.get_float("controls.throttle_double_tap_ms"):
				_last_top_tap_ms = -INF
				events |= Event.BOOST
			else:
				_last_top_tap_ms = now_ms
	else:
		_grab_offset = 0.0
		var target: float = value_at(pos.y)
		_rate = INF if target > value else -INF  # a jump to the finger counts as a flick
		events |= _set_value(target, forward_speed)
	return events


func drag(index: int, pos: Vector2, now_ms: float, forward_speed: float) -> int:
	if not grabbed or index != touch_index:
		return Event.NONE
	var target: float = value_at(pos.y - _grab_offset)
	var dt_ms: float = maxf(now_ms - _sample_ms, MIN_RATE_DT_MS)
	var instant: float = (_snap(target) - value) / (dt_ms / 1000.0)
	_rate = instant if is_inf(_rate) else lerpf(_rate, instant, RATE_SMOOTHING)
	_sample_ms = now_ms
	return _set_value(target, forward_speed)


func release(index: int) -> bool:
	if not grabbed or index != touch_index:
		return false
	grabbed = false
	touch_index = -1
	if _config.get_bool("controls.throttle_spring_return"):
		value = 0.0
	return true


## Keyboard / tests: move the lever by `step` (W / S).
func nudge(step: float) -> void:
	value = _snap(clampf(value + step, -1.0, 1.0))


func _set_value(raw: float, forward_speed: float) -> int:
	var previous: float = value
	value = _snap(raw)
	var level: float = _config.get_float("controls.throttle_hard_level")
	var rate: float = _config.get_float("controls.throttle_hard_rate_per_s")
	var events: int = Event.NONE
	if previous < level and value >= level and _rate >= rate \
			and forward_speed <= _config.get_float("controls.throttle_hard_launch_max_mps"):
		events |= Event.HARD_LAUNCH
	if previous > -level and value <= -level and _rate <= -rate \
			and forward_speed >= _config.get_float("controls.throttle_hard_brake_min_mps"):
		events |= Event.HARD_BRAKE
	return events


func _snap(raw: float) -> float:
	var deadzone: float = _config.get_float("controls.throttle_deadzone")
	return 0.0 if absf(raw) <= deadzone else raw
