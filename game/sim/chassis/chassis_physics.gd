## Arcade raycast chassis (ADR 0002): `RigidBody3D` on Jolt composed of Suspension, DriveModel,
## RamDetector and AutoRighting. Every number comes from `Tuning` (`driving.*`,
## `vehicles.<vehicle_id>.*`). External state writes happen only inside `_integrate_forces`.
## Public: `ControlMode`, `control_mode`, `vehicle_id`, `set_input(PlayerInput)`,
## `capture_state() -> CarState`, `queue_correction(CarState, blend)`,
## `apply_external_impulse(impulse, torque_impulse)`, `set_puppet_state(CarState)`,
## 2P flags `boosting`, `drive_scale`, `frozen_by_special` (+ read-only `drifting`),
## `forward_speed()`, `steer_input()`, `grounded_corners()`, `tilt_deg()`, `sim_clock`, shallow water
## (`set_in_water(on)` from `WaterZone`, `in_water()`: `driving.water_*` speed/grip/drag), moving
## ground (`set_belt(provider, on)` from `ConveyorBelt`, T-035: drive forces act relative to it),
## oil (`oil_slip(seconds)` from `OilSlick`, T-049: a short skid, `DriveModel.slip_left_s`),
## signal `ram_detected(other, closing_speed, dmg)` (damage applied via Authority, T-010).
class_name ChassisPhysics
extends RigidBody3D

signal ram_detected(other: ChassisPhysics, closing_speed: float, dmg: float)
signal impact_detected(speed_mps: float)
signal landed(fall_speed_mps: float)
## Any `apply_external_impulse` (weapon knockback, blast, launch): the Host flags
## `EXTERNAL_IMPULSE` for the Guest's authority-follow (T-011).
signal external_impulse_applied(impulse: Vector3)

## AUTHORITATIVE: Solo/Host (input -> forces). PREDICTED: Guest's own car (same forces +
## corrections). PUPPET: frozen kinematic, transform set from outside (remote car / victim).
enum ControlMode { AUTHORITATIVE, PREDICTED, PUPPET }

const LAYER_VEHICLES: int = 2
const MASK_WORLD_VEHICLES_BARRIERS: int = 1 | 2 | 128
const IMPACT_MIN_DV_MPS: float = 2.2
const IMPACT_COOLDOWN_S: float = 0.22
## Real-time audio look-ahead (s) to cancel Android's audio output buffer latency on impacts.
const IMPACT_LEAD_REAL_S: float = 0.10
const LAND_MIN_AIR_S: float = 0.12
const LAND_MIN_FALL_MPS: float = 3.2
## Extra downward gravity while falling airborne so ramp drops feel weighty instead of floaty.
const AIR_FALL_EXTRA_G: float = 6.5

@export var vehicle_id: String = "prototype"

var control_mode: ControlMode = ControlMode.AUTHORITATIVE: set = _set_control_mode
## Flags that must be identical for prediction (ADR 0012): set by gameplay owners.
var boosting: bool = false
var drive_scale: float = 1.0
var frozen_by_special: bool = false
var drifting: bool = false
var sim_clock: SimClock = SimClock.new()

var _input: PlayerInput = PlayerInput.new()
var _suspension: Suspension = Suspension.new()
var _drive: DriveModel = DriveModel.new()
var _ram: RamDetector = RamDetector.new()
var _righting: AutoRighting = AutoRighting.new()
var _pending_correction: CarState = null
var _pending_blend: float = 0.0
var _pending_impulse: Vector3 = Vector3.ZERO
var _pending_torque_impulse: Vector3 = Vector3.ZERO
var _has_pending_impulse: bool = false
var _puppet_state: CarState = CarState.new()
## Overlapping `WaterZone`s (static arena geometry: Host and Guest derive it identically).
var _water_zones: int = 0
## Overlapping conveyor belts (T-035): Callables returning each belt's world velocity.
var _belts: Array[Callable] = []
var _last_impact_s: float = -10.0
var _airborne_s: float = 0.0
var _peak_fall_mps: float = 0.0


func _ready() -> void:
	collision_layer = LAYER_VEHICLES
	collision_mask = MASK_WORLD_VEHICLES_BARRIERS
	contact_monitor = true
	max_contacts_reported = 8
	can_sleep = false
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	if physics_material_override == null:
		var mat := PhysicsMaterial.new()
		mat.friction = 0.0
		mat.bounce = 0.05
		physics_material_override = mat
	_ensure_collision_shape()
	_apply_tuning()
	Tuning.tuning_changed.connect(_on_tuning_changed)


func set_input(input: PlayerInput) -> void:
	_input = input.copy() if input != null else PlayerInput.new()


func capture_state() -> CarState:
	if control_mode == ControlMode.PUPPET:
		return _puppet_state.copy()
	return CarState.from_transform(global_transform, linear_velocity, angular_velocity)


## Applied inside the next `_integrate_forces`: blend 1.0 adopts `target` exactly.
func queue_correction(target: CarState, blend: float) -> void:
	_pending_correction = target.copy()
	_pending_blend = clampf(blend, 0.0, 1.0)


## One-shot impulse (explosion, eject, debug), applied exactly once in the next tick.
## Authority-only: callers check `Authority.is_authority` (T-006a).
func apply_external_impulse(impulse: Vector3, torque_impulse: Vector3 = Vector3.ZERO) -> void:
	_pending_impulse += impulse
	_pending_torque_impulse += torque_impulse
	_has_pending_impulse = true
	external_impulse_applied.emit(impulse)


## PUPPET only: frozen kinematic body placed from outside (interpolated remote car, victim).
func set_puppet_state(state: CarState) -> void:
	_puppet_state = state.copy()
	if control_mode == ControlMode.PUPPET:
		global_transform = state.transform()


## Called by `WaterZone` on enter (true) / exit (false); zones may overlap.
func set_in_water(on: bool) -> void:
	_water_zones = maxi(0, _water_zones + (1 if on else -1))


func in_water() -> bool:
	return _water_zones > 0


func oil_slip(seconds: float) -> void:
	_drive.slip_left_s = maxf(_drive.slip_left_s, seconds)


func set_belt(provider: Callable, on: bool) -> void:
	if on and not _belts.has(provider):
		_belts.append(provider)
	elif not on:
		_belts.erase(provider)


## Velocity of the ground under the car (sum of the belts it is on; zero elsewhere).
func ground_velocity() -> Vector3:
	var v: Vector3 = Vector3.ZERO
	for provider: Callable in _belts:
		v += provider.call() as Vector3
	return v


func ram_pre_contact_velocity() -> Vector3:
	return _ram.pre_contact_velocity


func forward_speed() -> float:
	return _drive.forward_speed


## Last steer input (-1..1, +1 = right) for visuals (front-wheel angle); stale in PUPPET.
func steer_input() -> float:
	return clampf(_input.steer, -1.0, 1.0)


func grounded_corners() -> int:
	return _suspension.grounded


func tilt_deg() -> float:
	return _righting.tilt_deg


func _physics_process(delta: float) -> void:
	sim_clock.advance(delta)
	_ram.cache_tick_start(linear_velocity)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if control_mode == ControlMode.PUPPET:
		return
	if _pending_correction != null:
		var current: CarState = CarState.from_transform(state.transform, state.linear_velocity,
				state.angular_velocity)
		var target: CarState = current.lerp_to(_pending_correction, _pending_blend)
		state.transform = target.transform()
		state.linear_velocity = target.linear_velocity
		state.angular_velocity = target.angular_velocity
		_pending_correction = null
	if _has_pending_impulse:
		state.apply_central_impulse(_pending_impulse)
		state.apply_torque_impulse(_pending_torque_impulse)
		_pending_impulse = Vector3.ZERO
		_pending_torque_impulse = Vector3.ZERO
		_has_pending_impulse = false
	var cfg: TuningConfig = Tuning.config
	var prefix: String = "vehicles.%s." % vehicle_id
	var grounded: int = _suspension.update(state, self, cfg, prefix)
	_detect_landing(grounded, state)
	if frozen_by_special:
		drifting = false
	else:
		var speed_mult: float = drive_scale * (cfg.get_float("driving.boost_speed_mult") if boosting else 1.0)
		var grip_mult: float = 1.0
		if in_water():
			speed_mult *= cfg.get_float("driving.water_speed_mult")
			grip_mult = cfg.get_float("driving.water_grip_mult")
		_drive.apply(state, self, _input, cfg, prefix, grounded / 4.0, speed_mult, grip_mult,
				_suspension.ground_normal, cfg.get_float("driving.boost_idle_throttle") if boosting else 0.0,
				ground_velocity())
		drifting = _drive.drifting
	if in_water() and grounded > 0:
		# Wading drag on the horizontal velocity (force, scaled by the wet share of the wheels).
		var flat: Vector3 = Vector3(state.linear_velocity.x, 0.0, state.linear_velocity.z)
		state.apply_central_force(-flat * cfg.get_float("driving.water_drag") * mass * grounded / 4.0)
	_righting.update(state, cfg, state.step)
	for event: Dictionary in _ram.detect(state, self, cfg, sim_clock.now_s()):
		ram_detected.emit(event["other"], event["closing_speed"], event["dmg"])
	_detect_impact(state)


func _detect_impact(state: PhysicsDirectBodyState3D) -> void:
	var now_s: float = sim_clock.now_s()
	if now_s - _last_impact_s < IMPACT_COOLDOWN_S:
		return
	# Predictive look-ahead (~55 ms real time) so the SFX lands on the exact visual impact frame.
	var vel: Vector3 = state.linear_velocity
	var speed: float = vel.length()
	if speed >= IMPACT_MIN_DV_MPS:
		var dir: Vector3 = vel / speed
		var half_l: float = Tuning.get_float("vehicles.%s.half_length_m" % vehicle_id)
		var lead: float = speed * IMPACT_LEAD_REAL_S * maxf(Engine.time_scale, 0.1)
		var from: Vector3 = state.transform.origin
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (half_l + lead),
				MASK_WORLD_VEHICLES_BARRIERS, [get_rid()])
		var hit: Dictionary = state.get_space_state().intersect_ray(q)
		if not hit.is_empty():
			var hn: Vector3 = hit["normal"]
			var closing: float = -vel.dot(hn)
			if hn.y < Suspension.MIN_GROUND_NORMAL_Y and closing >= IMPACT_MIN_DV_MPS:
				_last_impact_s = now_s
				impact_detected.emit(closing)
				return
	var count: int = state.get_contact_count()
	if count <= 0:
		return
	var dv: Vector3 = _ram.pre_contact_velocity - state.linear_velocity
	var max_impact: float = 0.0
	for i: int in count:
		var n: Vector3 = state.get_contact_local_normal(i)
		var closing: float = -_ram.pre_contact_velocity.dot(n)
		max_impact = maxf(max_impact, maxf(absf(dv.dot(n)), closing))
	if max_impact >= IMPACT_MIN_DV_MPS:
		_last_impact_s = now_s
		impact_detected.emit(max_impact)


func _detect_landing(grounded: int, state: PhysicsDirectBodyState3D) -> void:
	if grounded == 0:
		if state.linear_velocity.y < 0.0:
			state.apply_central_force(Vector3.DOWN * mass * AIR_FALL_EXTRA_G)
		_airborne_s += state.step
		_peak_fall_mps = maxf(_peak_fall_mps, -state.linear_velocity.y)
		return
	if _airborne_s >= LAND_MIN_AIR_S and _peak_fall_mps >= LAND_MIN_FALL_MPS:
		landed.emit(_peak_fall_mps)
	_airborne_s = 0.0
	_peak_fall_mps = 0.0


func _set_control_mode(mode: ControlMode) -> void:
	control_mode = mode
	if mode == ControlMode.PUPPET:
		_puppet_state = CarState.from_transform(global_transform, linear_velocity, angular_velocity)
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
	else:
		freeze = false


func _apply_tuning() -> void:
	var prefix: String = "vehicles.%s." % vehicle_id
	mass = Tuning.get_float(prefix + "mass_kg")
	center_of_mass = Vector3(0.0, Tuning.get_float(prefix + "com_offset_y_m"), 0.0)
	linear_damp = Tuning.get_float("driving.air_drag")
	angular_damp = Tuning.get_float("driving.angular_drag")


func _on_tuning_changed(_key: String, _value: Variant) -> void:
	_apply_tuning()
	sleeping = false  # a resting body must re-settle on new suspension values (the model moves now)


## Prefabs may bring their own collider; otherwise a body box from `vehicles.<id>.*` dims.
func _ensure_collision_shape() -> void:
	for child: Node in get_children():
		if child is CollisionShape3D:
			return
	var prefix: String = "vehicles.%s." % vehicle_id
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(2.0 * Tuning.get_float(prefix + "half_width_m"),
			Tuning.get_float(prefix + "body_height_m"), 2.0 * Tuning.get_float(prefix + "half_length_m"))
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "BodyShape"
	shape.shape = box
	add_child(shape)
