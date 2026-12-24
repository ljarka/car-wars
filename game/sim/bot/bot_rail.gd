## Keeps the bot off the railway when the train is near (T-058). Overrides the steering target only,
## so the bot still drives through `PlayerInput`: on the track it leaves by the nearer side; when the
## way ahead crosses the track and the train would be there too, it skirts the track on its own side,
## towards the tail, until the way is clear. Bridges (above the train) are ignored.
## Public: `update(car)`, `train_running()`, `safe_target(car, target) -> Vector3`,
## `is_blocked(x, distance_m, speed_mps)`.
class_name BotRail
extends RefCounted

## Half width of the strip a car must not stand in while a train comes.
const STRIP_M: float = 4.5
## Distance from the track at which the bot turns away from a blocked crossing.
const TURN_M: float = 24.0
const SKIRT_Z_M: float = 17.0
const SKIRT_AHEAD_M: float = 14.0
const EDGE_X_M: float = 66.0
const BRIDGE_Y_M: float = 1.8
const MARGIN_S: float = 1.3
const MIN_SPEED_MPS: float = 7.0
## Between the bridge piers and at the stations there is no way out sideways.
const EXIT_AHEAD_M: float = 5.0

var _train: Train = null


func update(car: ChassisPhysics) -> void:
	if _train != null and is_instance_valid(_train):
		return
	_train = null
	for node: Node in car.get_tree().get_nodes_in_group(Train.GROUP):
		var t: Train = node as Train
		if t != null and t.get_world_3d() == car.get_world_3d():
			_train = t


func train_running() -> bool:
	return _train != null and _train.schedule.running


func safe_target(car: ChassisPhysics, target: Vector3) -> Vector3:
	if _train == null or not is_instance_valid(_train):
		return target
	var at: Vector3 = _train.to_local(car.global_position)
	var to: Vector3 = _train.to_local(target)
	if at.y > BRIDGE_Y_M:
		return target
	var speed: float = maxf(absf(car.forward_speed()), MIN_SPEED_MPS)
	if absf(at.z) < STRIP_M:
		if not is_blocked(at.x, STRIP_M, speed):
			return target
		var heading: float = -car.global_basis.z.dot(_train.global_basis.z)
		var out: float = signf(heading) if absf(heading) > 0.3 else (1.0 if at.z >= 0.0 else -1.0)
		return _train.to_global(Vector3(at.x + _forward_x(car) * EXIT_AHEAD_M, 0.0, out * SKIRT_Z_M))
	var side: float = signf(at.z)
	var crosses: bool = to.z * side < STRIP_M
	if not crosses or absf(at.z) > TURN_M or not is_blocked(_cross_x(at, to), absf(at.z), speed):
		return target
	var along: float = -_train.schedule.dir
	if at.x * along > EDGE_X_M:
		along = -along
	return _train.to_global(Vector3(at.x + along * SKIRT_AHEAD_M, 0.0, side * SKIRT_Z_M))


## True when a car `distance_m` before the track at `x` would meet the train while crossing.
func is_blocked(x: float, distance_m: float, speed_mps: float) -> bool:
	var s: TrainSchedule = _train.schedule
	var arrive_s: float = maxf(0.0, distance_m - STRIP_M) / speed_mps
	var leave_s: float = (distance_m + STRIP_M) / speed_mps + MARGIN_S
	return s.eta_s(x) < leave_s and s.clear_s(x) > arrive_s


func _cross_x(at: Vector3, to: Vector3) -> float:
	var dz: float = at.z - to.z
	return at.x if absf(dz) < 0.5 else lerpf(at.x, to.x, clampf(at.z / dz, 0.0, 1.0))


func _forward_x(car: ChassisPhysics) -> float:
	return clampf(-car.global_basis.z.dot(_train.global_basis.x), -1.0, 1.0)
