## Vertical throttle slider in the bottom-right corner (specs/game-design.md §2.2, tilt ON): the knob
## rests in the middle (`value = 0`, brake & hold); up = drive (top = full speed), down = brake while
## rolling forward, reverse once stopped (the chassis decides with its speed). The knob stays where it
## is released (throttle lever) unless `controls.throttle_spring_return`. Touching the knob grabs it
## without a jump; touching the track jumps the knob to the finger. A double tap on the knob while it
## sits at the top (`value >= controls.throttle_boost_min`) requests a Boost. Reaching the bottom,
## the centre (deadzone) or the top reports a `DETENT` (light haptic notch). Real time, viewport px.
## Hard launch / brake rumble comes from the car's real acceleration (`AccelFeel`).
## Public: `Event` (bit flags), `value`, `grabbed`, `touch_index`, `track`, `knob_radius`,
## `configure(track, knob_radius)`, `knob_center()`, `travel()`, `value_at(y)`,
## `grab(index, pos, now_ms) -> int`, `drag(index, pos) -> int`,
## `release(index) -> bool`, `nudge(step)`, `at_top()`, `reset()`.
class_name ThrottleSlider
extends RefCounted

enum Event { NONE = 0, GRAB = 1, BOOST = 2, DETENT = 4 }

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


func grab(index: int, pos: Vector2, now_ms: float) -> int:
	if grabbed:
		return Event.NONE
	grabbed = true
	touch_index = index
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
		events |= _set_value(value_at(pos.y))
	return events


func drag(index: int, pos: Vector2) -> int:
	if not grabbed or index != touch_index:
		return Event.NONE
	return _set_value(value_at(pos.y - _grab_offset))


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


## DETENT when the knob reaches the bottom, the top, or the centre (entering or crossing it).
func _set_value(raw: float) -> int:
	var previous: float = value
	value = _snap(raw)
	if value == previous:
		return Event.NONE
	var at_end: bool = absf(value) >= 1.0
	var at_centre: bool = value == 0.0 or signf(value) * signf(previous) < 0.0
	return Event.DETENT if at_end or at_centre else Event.NONE


func _snap(raw: float) -> float:
	var deadzone: float = _config.get_float("controls.throttle_deadzone")
	return 0.0 if absf(raw) <= deadzone else raw
