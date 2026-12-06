## Converts bot tactical goals into human-identical `PlayerInput` (T-018, specs/game-design.md §9).
## Follows A* `WaypointPath` routes, handles `RECOVER` reversing, edge avoidance, speed-scale cap,
## and one-shot counters (`boost_counter`, `special_counter`, `cycle_weapon_counter`).
## Public: `reach_m`, `route`, `route_index`, `set_path(path)`, `set_goal(car_pos, goal_pos)`,
## `steer_toward(car, target_pos, speed_scale, recovering, evade_boost, fire, special, cycle)`.
class_name BotSteering
extends RefCounted

const REACH_M: float = 4.5
const REPATH_GOAL_SHIFT_M: float = 6.0
const ORBIT_TRIGGER_S: float = 1.6

var path: WaypointPath = null
var route: PackedInt32Array = PackedInt32Array()
var route_index: int = 0

var _last_goal_node: int = -1
var _recover_steer: float = 1.0
var _ramp_approach: bool = false
var _orbit_s: float = 0.0
var orbit_detected: bool = false
var _boost_counter: int = 0
var _special_counter: int = 0
var _cycle_counter: int = 0


func set_path(wp: WaypointPath) -> void:
	path = wp
	route = PackedInt32Array()
	route_index = 0
	_last_goal_node = -1


func invalidate_route() -> void:
	_last_goal_node = -1
	route_index = 0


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


## `car_fwd` (optional): skips a route node behind the car when another follows, so the bot
## never circles a waypoint it overshot (turning radius > `REACH_M`).
func next_waypoint(car_pos: Vector3, direct_goal: Vector3, car_fwd: Vector3 = Vector3.ZERO) -> Vector3:
	if route.is_empty() or path == null:
		return direct_goal
	while route_index < route.size():
		var wp_pos: Vector3 = path.nodes[route[route_index]]
		var flat: Vector2 = Vector2(wp_pos.x - car_pos.x, wp_pos.z - car_pos.z)
		var dy: float = wp_pos.y - car_pos.y
		var same_level: bool = dy <= WaypointPath.SAME_LEVEL_ABOVE_M and dy >= -WaypointPath.SAME_LEVEL_BELOW_M
		var ramp_entry: bool = route_index < route.size() - 1 \
				and path.edge_type(route[route_index], route[route_index + 1]) == "ramp"
		var on_ramp: bool = false
		if ramp_entry and flat.length() <= 8.0:
			var next_wp: Vector3 = path.nodes[route[route_index + 1]]
			var car_to_next: float = Vector2(next_wp.x - car_pos.x, next_wp.z - car_pos.z).length()
			var wp_to_next: float = Vector2(next_wp.x - wp_pos.x, next_wp.z - wp_pos.z).length()
			on_ramp = car_to_next < wp_to_next and (car_pos.y > wp_pos.y + 1.1 or flat.length() <= 6.5)
		var behind: bool = same_level and not ramp_entry and car_fwd != Vector3.ZERO \
				and route_index < route.size() - 1 \
				and flat.dot(Vector2(car_fwd.x, car_fwd.z)) < 0.0 and flat.length() < 14.0
		if (same_level and flat.length() <= REACH_M) or behind or on_ramp:
			route_index += 1
		else:
			_ramp_approach = ramp_entry
			return wp_pos
	_ramp_approach = false
	return direct_goal


func flip_recover_dir() -> void:
	_recover_steer = -_recover_steer


func set_recover_steer(dir: float) -> void:
	_recover_steer = 1.0 if dir >= 0.0 else -1.0


func build_input(car: ChassisPhysics, target_pos: Vector3, speed_scale: float,
		recovering: bool, want_boost: bool, fire_held: bool, want_special: bool,
		want_cycle: bool, drop_edge_ahead: bool, wall_avoid: Dictionary = {},
		sim_delta: float = 0.0167) -> PlayerInput:
	var inp := PlayerInput.new()
	orbit_detected = false
	var wall_blocked: bool = bool(wall_avoid.get("blocked", false))
	var wall_steer: float = float(wall_avoid.get("steer", 0.0))
	var wall_slow: float = float(wall_avoid.get("slow", 1.0))
	if recovering or wall_blocked:
		_orbit_s = 0.0
		inp.throttle = -0.9
		inp.steer = -wall_steer if wall_blocked and absf(wall_steer) > 0.1 else _recover_steer
	else:
		var flat_to: Vector3 = target_pos - car.global_position
		flat_to.y = 0.0
		var flat_dist: float = flat_to.length()
		var fwd: Vector3 = -car.global_basis.z
		fwd.y = 0.0
		var angle: float = 0.0
		if flat_dist > 0.5 and fwd.length_squared() > 0.001:
			fwd = fwd.normalized()
			var dir: Vector3 = flat_to / flat_dist
			angle = atan2(-fwd.cross(dir).y, fwd.dot(dir))
		if drop_edge_ahead:
			_orbit_s = 0.0
			var to_center: Vector3 = -car.global_position
			to_center.y = 0.0
			if to_center.length_squared() > 1.0 and fwd.length_squared() > 0.001:
				var c_dir: Vector3 = to_center.normalized()
				angle = atan2(-fwd.cross(c_dir).y, fwd.dot(c_dir))
			inp.steer = clampf(angle * 2.4, -1.0, 1.0)
			inp.throttle = -0.6 if absf(angle) > 1.1 else 0.35 * speed_scale
		else:
			var goal_steer: float = clampf(angle * 1.65, -1.0, 1.0)
			if car.forward_speed() < -0.5:
				goal_steer = -goal_steer  # while braking out of reverse, yaw sign is inverted
			var w_weight: float = clampf(absf(wall_steer), 0.0, 1.0)
			inp.steer = clampf(lerpf(goal_steer, wall_steer, w_weight), -1.0, 1.0)
			var turn_slow: float = 0.25 if (_ramp_approach and absf(angle) > 1.8) else (
					0.45 if absf(angle) > 1.15 else (0.75 if absf(angle) > 0.6 else 1.0))
			inp.throttle = clampf(speed_scale * turn_slow * wall_slow, 0.2, 1.0)
			if flat_dist < 13.0 and absf(angle) > 1.05 and absf(inp.steer) > 0.85:
				_orbit_s += sim_delta
				if _orbit_s >= ORBIT_TRIGGER_S:
					_orbit_s = 0.0
					orbit_detected = true
			else:
				_orbit_s = maxf(0.0, _orbit_s - sim_delta * 2.0)
	if want_boost and not recovering and not drop_edge_ahead and not wall_blocked and absf(wall_steer) < 0.35:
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
