## Minimal steer-to-node driver over a `WaypointPath` (T-015; the full bot is T-018). Driver
## contract: `next_input(car, sim_delta) -> PlayerInput` (like `DummyDriver`). Steers at the next
## node of `route` (positive `steer` turns right), full throttle, slows for sharp turns, reverses
## briefly when stuck. A node counts as reached inside `reach_m` (horizontal).
## Public: `path`, `route`, `index`, `reach_m`, `set_route(ids)`, `current_target() -> int`,
## `is_done()`, `next_input(car, sim_delta)`.
class_name WaypointFollower
extends RefCounted

const STEER_GAIN: float = 2.2
const SLOW_TURN_RAD: float = 0.9
const STUCK_SPEED_MPS: float = 1.0
const STUCK_AFTER_S: float = 1.2
const REVERSE_S: float = 0.8

var path: WaypointPath = null
var route: PackedInt32Array = PackedInt32Array()
var index: int = 0
var reach_m: float = 4.0

var _stuck_s: float = 0.0
var _reverse_left_s: float = 0.0


func _init(p_path: WaypointPath = null) -> void:
	path = p_path


func set_route(ids: PackedInt32Array) -> void:
	route = ids
	index = 0
	_stuck_s = 0.0
	_reverse_left_s = 0.0


func current_target() -> int:
	return route[index] if index < route.size() else -1


func is_done() -> bool:
	return index >= route.size()


func next_input(car: ChassisPhysics, sim_delta: float) -> PlayerInput:
	var inp := PlayerInput.new()
	if path == null or is_done() or car == null:
		return inp
	var target: Vector3 = path.nodes[route[index]]
	var to: Vector3 = target - car.global_position
	to.y = 0.0
	if to.length() <= reach_m:
		index += 1
		if is_done():
			return inp
		target = path.nodes[route[index]]
		to = target - car.global_position
		to.y = 0.0
	var fwd: Vector3 = -car.global_basis.z
	fwd.y = 0.0
	var ang: float = fwd.normalized().signed_angle_to(to.normalized(), Vector3.UP)  # + = target left
	if _reverse_left_s > 0.0:
		_reverse_left_s -= sim_delta
		inp.throttle = -1.0
		inp.steer = clampf(ang * STEER_GAIN, -1.0, 1.0)  # reversing: steer the other way round
		return inp
	inp.steer = clampf(-ang * STEER_GAIN, -1.0, 1.0)
	inp.throttle = 0.55 if absf(ang) > SLOW_TURN_RAD else 1.0
	_stuck_s = _stuck_s + sim_delta if car.linear_velocity.length() < STUCK_SPEED_MPS else 0.0
	if _stuck_s >= STUCK_AFTER_S:
		_stuck_s = 0.0
		_reverse_left_s = REVERSE_S
	return inp
