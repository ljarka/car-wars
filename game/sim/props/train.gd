## Frost Pass train (T-058): a solid steam train that crosses the arena on `TrainSchedule`. Solo:
## local clock; 2P: `Authority.world_tick()` on both phones, like `CarLift`. The body is one convex
## hull (pointed plough, sloped roof) on `world`: it stops cars and projectiles.
## A car in front of the plough takes `train.damage_frac` of its max HP once per pass (authority,
## `hit_confirmed` source `train`) and is thrown sideways off the track. Where walls close both
## sides (under a bridge) the plough first carries it out into the open. Every peer throws the cars
## it simulates, so a Guest sees its own hit at once; the Host's `EXTERNAL_IMPULSE` corrects it.
## Public: `schedule`, `clock_authority`, `clock_offset_s` (tests, captures), `clock_s()`,
## `setup(cars, hulls, authority)`, signal `car_hit(car)`.
class_name Train
extends Node3D

signal car_hit(car: ChassisPhysics)

const GROUP: StringName = &"trains"
const LAYER_WORLD: int = 1
const HALF_WIDTH_M: float = 1.45
const PLOUGH_M: float = 1.7
const WALL_TOP_M: float = 3.5
const RIDGE_M: float = 4.25
## A car is hit this long before the plough would touch it, so it never sinks into the engine.
const REACH_S: float = 0.06
const REACH_M: float = 0.4
## Side contact deeper than this means the car is inside the train, not leaning on it.
const DEEP_M: float = 0.45
## A thrown car ignores the train for this long; still overlapping then = put beside the track.
const FREE_S: float = 0.6
## Speed along the track after a hit, as a share of the train's: keeps the car ahead of the plough.
const FORWARD_SHARE: float = 0.55
const CARRY_SHARE: float = 1.08
const CARRY_MAX_S: float = 1.2
const SIDE_ROOM_M: float = 3.0
const PROBE_RADIUS_M: float = 0.7
const SPIN_RPS: float = 2.2
## Yaw inertia of a car per kg (box of ~1.8 x 3.2 m).
const YAW_INERTIA_M2: float = 1.1

var schedule: TrainSchedule = TrainSchedule.new()
## `Authority` node with the world clock (null = the autoload; loopback tests pass their own).
var clock_authority: Node = null
var clock_offset_s: float = 0.0

var _elapsed_s: float = 0.0
var _body: AnimatableBody3D = null
var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _hit_pass: Dictionary = {}   # slot -> pass index of its last hit
var _free_s: Dictionary = {}     # slot -> seconds left without train contact
var _carry_s: Dictionary = {}    # slot -> seconds pushed ahead of the plough


func _ready() -> void:
	add_to_group(GROUP)
	_body = $Body as AnimatableBody3D
	_body.collision_mask = 0
	_body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = _hull_points()
	shape.shape = hull
	_body.add_child(shape)
	_place(false)


func setup(cars: Array[ChassisPhysics], hulls: Array[DamageHull], authority: Node = null) -> void:
	_cars = cars
	_hulls = hulls
	if authority != null:
		clock_authority = authority


func clock_s() -> float:
	var auth: Node = _auth()
	if auth != null and bool(auth.call("has_world_clock")):
		return float(auth.call("world_tick")) / TrainSchedule.TICKS_PER_SECOND + clock_offset_s
	return _elapsed_s + clock_offset_s


func _physics_process(delta: float) -> void:
	_elapsed_s += delta
	var was_running: bool = schedule.running
	schedule.at(clock_s())
	_place(was_running)
	for slot: int in _cars.size():
		var car: ChassisPhysics = _cars[slot]
		if car != null and is_instance_valid(car) and car.control_mode != ChassisPhysics.ControlMode.PUPPET:
			_step_car(slot, car, delta)


func _place(was_running: bool) -> void:
	var on: bool = schedule.running
	_body.visible = on
	_body.collision_layer = LAYER_WORLD if on and was_running else 0
	if not on:
		return
	# Local -Z is the direction of travel, the origin is the tip of the plough on the rails.
	_body.transform = Transform3D(Basis(Vector3.UP, -schedule.dir * PI * 0.5), Vector3(schedule.nose_x, 0.0, 0.0))
	if not was_running:
		_body.reset_physics_interpolation()


func _step_car(slot: int, car: ChassisPhysics, delta: float) -> void:
	var free: float = maxf(0.0, float(_free_s.get(slot, 0.0)) - delta)
	var was_free: bool = float(_free_s.get(slot, 0.0)) > 0.0
	_free_s[slot] = free
	if not schedule.running:
		_release(slot, car)
		return
	if free > 0.0:
		return
	var pos: Vector3 = to_local(car.global_position)
	var reach: Vector2 = _car_reach(car)               # half extents along X and Z
	var ahead: float = (pos.x - schedule.nose_x) * schedule.dir
	var gap: float = absf(pos.z) - reach.y - HALF_WIDTH_M   # < 0: across the side wall
	var above: bool = pos.y > WALL_TOP_M
	var beside: bool = gap >= 0.0 or ahead > reach.x + schedule.speed * REACH_S + REACH_M \
			or ahead < -TrainSchedule.LENGTH_M - reach.x
	if was_free:
		_body.remove_collision_exception_with(car)
		if not beside and not above and gap < -DEEP_M:
			_put_beside(car, reach, pos)
			return
	if beside:
		_carry_s.erase(slot)
	elif above:
		if not _is_over_bridge(car, pos):
			_throw(slot, car, _side_of(car, pos), 0.0)     # landed on the roof: slide it off, no damage
	elif ahead > -PLOUGH_M or gap < -DEEP_M:
		_hit(slot, car, pos, reach, delta)


func _hit(slot: int, car: ChassisPhysics, pos: Vector3, reach: Vector2, delta: float) -> void:
	var first: bool = int(_hit_pass.get(slot, -1)) != schedule.pass_index
	if first:
		_hit_pass[slot] = schedule.pass_index
		car_hit.emit(car)
		_damage(slot, car)
	var side: float = _side_of(car, pos)
	if not _side_is_free(car, side, reach):
		side = -side
		if not _side_is_free(car, side, reach):
			var carried: float = float(_carry_s.get(slot, 0.0)) + delta
			_carry_s[slot] = carried
			if carried < CARRY_MAX_S:
				_set_velocity(car, Vector3(schedule.dir * schedule.speed * CARRY_SHARE, 0.0, 0.0), 0.0)
				return
			_put_beside(car, reach, pos)
			return
	_throw(slot, car, side, FORWARD_SHARE)


func _damage(slot: int, car: ChassisPhysics) -> void:
	if not _is_authority() or slot >= _hulls.size() or _hulls[slot] == null:
		return
	var hull: DamageHull = _hulls[slot]
	hull.apply_damage(roundi(float(hull.max_hp) * Tuning.get_float("train.damage_frac")), "train",
			car.global_position)


func _throw(slot: int, car: ChassisPhysics, side: float, forward_share: float) -> void:
	_carry_s.erase(slot)
	_free_s[slot] = FREE_S
	_body.add_collision_exception_with(car)
	_set_velocity(car, Vector3(schedule.dir * schedule.speed * forward_share,
			Tuning.get_float("train.throw_up_mps"), side * Tuning.get_float("train.throw_side_mps")),
			side * SPIN_RPS)


## Authority: one impulse (flags `EXTERNAL_IMPULSE`); Guest: the same velocity as a prediction.
func _set_velocity(car: ChassisPhysics, local_v: Vector3, spin: float) -> void:
	var v: Vector3 = global_basis * local_v
	if _is_authority():
		car.apply_external_impulse((v - car.linear_velocity) * car.mass,
				Vector3.UP * spin * car.mass * YAW_INERTIA_M2)
		return
	car.queue_correction(CarState.from_transform(car.global_transform, v, Vector3(0.0, spin, 0.0)), 1.0)


## Last resort (wedged between the train and a wall): upright beside the track, at the nearest free spot.
func _put_beside(car: ChassisPhysics, reach: Vector2, pos: Vector3) -> void:
	var z: float = HALF_WIDTH_M + reach.y + 0.8
	var first: float = 1.0 if pos.z >= 0.0 else -1.0
	for step: int in 12:
		for side: float in [first, -first]:
			for along: float in [1.0, -1.0]:
				var x: float = pos.x + along * float(step) * 2.0
				var spot := Vector3(x, 1.0, side * z)
				if absf(x) < TrainSchedule.ENTRY_X - 8.0 and _spot_is_free(car, spot, reach):
					var at: Transform3D = Transform3D(Basis(Vector3.UP, car.global_rotation.y), to_global(spot))
					car.queue_correction(CarState.from_transform(at,
							global_basis * Vector3(0.0, 0.0, side * 6.0), Vector3.ZERO), 1.0)
					if _is_authority():
						car.apply_external_impulse(Vector3.ZERO)   # flags it for the Guest
					return


func _release(slot: int, car: ChassisPhysics) -> void:
	if _body.get_collision_exceptions().has(car):
		_body.remove_collision_exception_with(car)
	_free_s.erase(slot)
	_carry_s.erase(slot)


## Side it already leans or drives to; a car dead on the centre line goes where its nose points.
func _side_of(car: ChassisPhysics, pos: Vector3) -> float:
	var lean: float = pos.z + car.linear_velocity.dot(global_basis.z) * 0.15
	if absf(lean) < 0.05:
		lean = -car.global_basis.z.dot(global_basis.z)
	return 1.0 if lean >= 0.0 else -1.0


## A bridge deck between the car and the roof: the train passes below and must leave the car alone.
func _is_over_bridge(car: ChassisPhysics, pos: Vector3) -> bool:
	if pos.y <= RIDGE_M:
		return false
	var q := PhysicsRayQueryParameters3D.create(car.global_position,
			to_global(Vector3(pos.x, RIDGE_M, pos.z)), LAYER_WORLD, [car.get_rid(), _body.get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _side_is_free(car: ChassisPhysics, side: float, reach: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = PROBE_RADIUS_M
	q.shape = ball
	q.collision_mask = LAYER_WORLD
	q.exclude = [car.get_rid(), _body.get_rid()]
	var from: Vector3 = to_local(car.global_position)
	from.y = maxf(from.y, PROBE_RADIUS_M + 0.4)
	q.transform = Transform3D(Basis.IDENTITY, to_global(from))
	q.motion = global_basis * Vector3(0.0, 0.0, side * (HALF_WIDTH_M + reach.y + SIDE_ROOM_M) - from.z)
	return get_world_3d().direct_space_state.cast_motion(q)[0] >= 1.0


func _spot_is_free(car: ChassisPhysics, spot: Vector3, reach: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(reach.x * 2.0, 1.2, reach.y * 2.0)
	q.shape = box
	q.collision_mask = LAYER_WORLD
	q.exclude = [car.get_rid()]
	q.transform = Transform3D(global_basis, to_global(spot))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _car_reach(car: ChassisPhysics) -> Vector2:
	var key: String = "vehicles.%s." % car.vehicle_id
	var half := Vector2(Tuning.get_float(key + "half_width_m"), Tuning.get_float(key + "half_length_m"))
	var b: Basis = global_basis.inverse() * car.global_basis
	return Vector2(absf(b.x.x) * half.x + absf(b.z.x) * half.y, absf(b.x.z) * half.x + absf(b.z.z) * half.y)


func _auth() -> Node:
	return clock_authority if clock_authority != null else get_node_or_null(^"/root/Authority")


func _is_authority() -> bool:
	var auth: Node = _auth()
	return auth != null and bool(auth.get("is_authority"))


static func _hull_points() -> PackedVector3Array:
	var out := PackedVector3Array([Vector3(0.0, -0.3, 0.0), Vector3(0.0, WALL_TOP_M, 0.0)])
	for z: float in [PLOUGH_M, TrainSchedule.LENGTH_M]:
		for x: float in [-HALF_WIDTH_M, HALF_WIDTH_M]:
			out.append(Vector3(x, -0.3, z))
			out.append(Vector3(x, WALL_TOP_M, z))
		out.append(Vector3(0.0, RIDGE_M, z))
	return out
