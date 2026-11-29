## Simulation (scaled) time: physics, cooldowns, projectile flight, boost duration, pickups, round
## timer (specs/game-design.md §3). Accumulates the scaled `delta` of `_physics_process` /
## `state.step`, so slow-mo slows it automatically (ADR 0002 item 3); never wall-clock time.
## Public: `advance(delta)`, `now_s() -> float`, `ticks() -> int`, `reset()`, `since(t) -> float`.
class_name SimClock
extends RefCounted

var _time_s: float = 0.0
var _ticks: int = 0


func advance(delta: float) -> void:
	_time_s += delta
	_ticks += 1


func now_s() -> float:
	return _time_s


func ticks() -> int:
	return _ticks


## Simulation seconds elapsed since `t` (a previous `now_s()`).
func since(t: float) -> float:
	return _time_s - t


func reset() -> void:
	_time_s = 0.0
	_ticks = 0
