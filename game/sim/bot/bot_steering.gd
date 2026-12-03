## Converts bot tactical goals into human-identical `PlayerInput` (T-018, specs/game-design.md §9).
## Follows A* `WaypointPath` routes, handles `RECOVER` reversing, edge avoidance, speed-scale cap,
## and one-shot counters (`boost_counter`, `special_counter`, `cycle_weapon_counter`).
## Public: `reach_m`, `route`, `route_index`, `set_path(path)`, `set_goal(car_pos, goal_pos)`,
## `steer_toward(car, target_pos, speed_scale, recovering, evade_boost, fire, special, cycle)`.
class_name BotSteering
extends RefCounted

const REACH_M: float = 4.5
const REPATH_GOAL_SHIFT_M: float = 6.0

var path: WaypointPath = null
var route: PackedInt32Array = PackedInt32Array()
var route_index: int = 0

var _last_goal_node: int = -1
var _recover_steer: float = 1.0
var _boost_counter: int = 0
var _special_counter: int = 0
var _cycle_counter: int = 0


func set_path(wp: WaypointPath) -> void:
	path = wp
	route = PackedInt32Array()
	route_index = 0
	_last_goal_node = -1


func set_goal(car_pos: Vector3, goal_pos: Vector3) -> void:
	if path == null or path.nodes.is_empty():
		route = PackedInt32Array()
		return
	var goal_node: int = path.nearest_node(goal_pos)
	if goal_node < 0:
		return
	if goal_node != _last_goal_node or route_index >= route.size():
		var start_node: int = path.nearest_node(car_pos)
		route = path.find_path(start_node, goal_node)
		route_index = 0
		_last_goal_node = goal_node


func next_waypoint(car_pos: Vector3, direct_goal: Vector3) -> Vector3:
	if route.is_empty() or path == null:
		return direct_goal
	while route_index < route.size():
		var wp_pos: Vector3 = path.nodes[route[route_index]]
		var flat: Vector2 = Vector2(wp_pos.x - car_pos.x, wp_pos.z - car_pos.z)
		if flat.length() <= REACH_M:
			route_index += 1
		else:
			return wp_pos
	return direct_goal


func flip_recover_dir() -> void:
	_recover_steer = -_recover_steer


func build_input(car: ChassisPhysics, target_pos: Vector3, speed_scale: float,
		recovering: bool, want_boost: bool, fire_held: bool, want_special: bool,
		want_cycle: bool, drop_edge_ahead: bool) -> PlayerInput:
	var inp := PlayerInput.new()
	if recovering:
		inp.throttle = -0.95
		inp.steer = _recover_steer
	else:
		var flat_to: Vector3 = target_pos - car.global_position
		flat_to.y = 0.0
		var fwd: Vector3 = -car.global_basis.z
		fwd.y = 0.0
		var angle: float = 0.0
		if flat_to.length_squared() > 0.25 and fwd.length_squared() > 0.001:
			fwd = fwd.normalized()
			var dir: Vector3 = flat_to.normalized()
			angle = atan2(-fwd.cross(dir).y, fwd.dot(dir))
		if drop_edge_ahead:
			# Turn hard inward toward arena origin and brake to avoid falling off rooftop edges.
			var to_center: Vector3 = -car.global_position
			to_center.y = 0.0
			if to_center.length_squared() > 1.0 and fwd.length_squared() > 0.001:
				var c_dir: Vector3 = to_center.normalized()
				angle = atan2(-fwd.cross(c_dir).y, fwd.dot(c_dir))
			inp.steer = clampf(angle * 2.4, -1.0, 1.0)
			inp.throttle = -0.6 if absf(angle) > 1.1 else 0.35 * speed_scale
		else:
			inp.steer = clampf(angle * 1.65, -1.0, 1.0)
			var turn_slow: float = 0.45 if absf(angle) > 1.15 else (0.75 if absf(angle) > 0.6 else 1.0)
			inp.throttle = clampf(speed_scale * turn_slow, 0.2, 1.0)
	if want_boost and not recovering and not drop_edge_ahead:
		_boost_counter = (_boost_counter + 1) & 0xFF
	if want_special:
		_special_counter = (_special_counter + 1) & 0xFF
	if want_cycle:
		_cycle_counter = (_cycle_counter + 1) & 0xFF
	inp.boost_counter = _boost_counter
	inp.special_counter = _special_counter
	inp.weapon_cycle_counter = _cycle_counter
	inp.fire_held = fire_held
	return inp
