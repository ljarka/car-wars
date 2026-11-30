## Left-zone throttle swipes (specs/game-design.md §2.2, ADR 0011): Swipe Up / Swipe Down need
## `swipe_min_dp` of vertical travel within `swipe_max_ms` with |dy| > `swipe_axis_ratio` * |dx|;
## a second Swipe Up whose end is within `double_swipe_ms` of the first's start is a Double Swipe
## Up (reported instead of a second Swipe Up). One gesture per touch, recognized as soon as the
## thresholds are met (or on release). Windows use **real time** (RealClock ms), distances dp.
## Public: `Gesture`, `px_per_dp`, `touch_down(index, pos, now_ms)`,
## `touch_move(index, pos, now_ms) -> Gesture`, `touch_up(index, pos, now_ms) -> Gesture`, `reset()`.
class_name GestureRecognizer
extends RefCounted

enum Gesture { NONE, SWIPE_UP, DOUBLE_SWIPE_UP, SWIPE_DOWN }

var px_per_dp: float = 1.0
var _config: TuningConfig
var _touches: Dictionary = {}  # index -> {start: Vector2, start_ms: float, done: bool}
var _last_up_start_ms: float = -INF


func _init(config: TuningConfig, dp_scale: float = 1.0) -> void:
	_config = config
	px_per_dp = dp_scale


func reset() -> void:
	_touches.clear()
	_last_up_start_ms = -INF


func touch_down(index: int, pos: Vector2, now_ms: float) -> void:
	_touches[index] = {"start": pos, "start_ms": now_ms, "done": false}


func touch_move(index: int, pos: Vector2, now_ms: float) -> Gesture:
	return _evaluate(index, pos, now_ms)


func touch_up(index: int, pos: Vector2, now_ms: float) -> Gesture:
	var gesture: Gesture = _evaluate(index, pos, now_ms)
	_touches.erase(index)
	return gesture


func _evaluate(index: int, pos: Vector2, now_ms: float) -> Gesture:
	if not _touches.has(index):
		return Gesture.NONE
	var touch: Dictionary = _touches[index]
	if touch["done"]:
		return Gesture.NONE
	var start_ms: float = touch["start_ms"]
	if now_ms - start_ms > _config.get_float("controls.swipe_max_ms"):
		return Gesture.NONE
	var delta: Vector2 = (pos - (touch["start"] as Vector2)) / maxf(px_per_dp, 0.001)
	if absf(delta.y) < _config.get_float("controls.swipe_min_dp"):
		return Gesture.NONE
	if absf(delta.y) <= _config.get_float("controls.swipe_axis_ratio") * absf(delta.x):
		return Gesture.NONE
	touch["done"] = true
	if delta.y > 0.0:
		return Gesture.SWIPE_DOWN
	if now_ms - _last_up_start_ms <= _config.get_float("controls.double_swipe_ms"):
		_last_up_start_ms = -INF
		return Gesture.DOUBLE_SWIPE_UP
	_last_up_start_ms = start_ms
	return Gesture.SWIPE_UP
