## Hydraulic Compactor grab state machine (game-design §5.1, T-013), authority only, all phases on
## sim time. GRAB: victim -> `PUPPET` (kinematic, chassis forces / auto-righting off), two-way
## collision exception, `tween_method` (`TWEEN_PROCESS_PHYSICS`) moving it onto the *live*
## `CompactorBay`; Crusher drives at `weapons.compactor_drive_scale`. CRUSH: victim stays on the bay,
## `weapons.compactor_damage` in `compactor_ticks` ticks (only Compactor damage lands), Heavy Impact
## slow-mo on the first. EJECT: free spot behind-above (shape query of the victim hull, 4 fallbacks),
## zero velocities, unfreeze, `reset_physics_interpolation()`, launch over
## `weapons.compactor_eject_impulse` metres, invulnerability, exception removed later.
## Fail-safes (eject at once): Crusher KO, Crusher tilt > `compactor_max_tilt_deg`, round reset,
## `compactor_timeout_ms`. Victim KO mid-crush: released at the bay, then the Total Wreck plays.
## Crusher below `compactor_fall_y`: victim released at the nearest spawn, no fall damage.
## `weapons.compactor_simple`: victim frozen in place at the scoop, Crusher frozen while crushing.
## Every phase emits `compactor_grab`. Public: `State`, `state`, `victim_slot`, `setup(...)`,
## `start(victim, victim_slot, victim_hull)`, `cancel(why)`, `is_busy()`, `spawn_provider`,
## `bay_transform()`, `hold_exception(body, seconds)`, `clear_exceptions()`.
class_name CompactorGrab
extends Node

enum State { IDLE, GRAB, CRUSH }

const SOURCE: String = "compactor"
const SHAPE_MASK: int = 1 | 2 | 128
const BAY_YAW: float = PI * 0.5
const EJECT_HEIGHT_M: float = 1.6
const EJECT_GAP_M: float = 0.8

var state: State = State.IDLE
var victim_slot: int = -1
## `Callable(slot: int, near: Vector3) -> Transform3D`, the arena's nearest spawn (fall release).
var spawn_provider: Callable = Callable()

var _crusher: ChassisPhysics = null
var _crusher_slot: int = 0
var _crusher_hull: DamageHull = null
var _auth: Node = null
var _victim: ChassisPhysics = null
var _victim_hull: DamageHull = null
var _victim_mode: ChassisPhysics.ControlMode = ChassisPhysics.ControlMode.AUTHORITATIVE
var _start_xf: Transform3D = Transform3D.IDENTITY
var _elapsed_s: float = 0.0
var _crush_s: float = 0.0
var _ticks_done: int = 0
var _tween: Tween = null
## Victims whose collision exception with the Crusher is still on: body -> seconds left.
var _exceptions: Dictionary = {}


func setup(crusher: ChassisPhysics, crusher_slot: int, crusher_hull: DamageHull, authority: Node) -> void:
	_crusher = crusher
	_crusher_slot = crusher_slot
	_crusher_hull = crusher_hull
	_auth = authority


func is_busy() -> bool:
	return state != State.IDLE


func start(victim: ChassisPhysics, p_victim_slot: int, victim_hull: DamageHull) -> void:
	if is_busy() or victim == null:
		return
	_victim = victim
	victim_slot = p_victim_slot
	_victim_hull = victim_hull
	_victim_mode = victim.control_mode
	_start_xf = victim.global_transform
	_elapsed_s = 0.0
	_crush_s = 0.0
	_ticks_done = 0
	state = State.GRAB
	victim.control_mode = ChassisPhysics.ControlMode.PUPPET
	victim.linear_velocity = Vector3.ZERO
	victim.angular_velocity = Vector3.ZERO
	_set_exception(victim, true)
	_exceptions.erase(victim)
	if _victim_hull != null:
		_victim_hull.exclusive_source = SOURCE
	if Tuning.get_bool("weapons.compactor_simple"):
		_crusher.frozen_by_special = true
		_place(1.0)
	else:
		_crusher.drive_scale = Tuning.get_float("weapons.compactor_drive_scale")
		_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_tween.tween_method(_place, 0.0, 1.0, Tuning.get_int("weapons.compactor_grab_ms") / 1000.0)
	_emit("grab")


## Ends a running grab now and ejects the victim (fail-safe / round reset). No-op when idle.
func cancel(why: String = "cancel") -> void:
	if not is_busy():
		return
	FlightLog.note(FlightRecorder.Category.WPN, "spc:compactor cancel (%s)" % why)
	_emit("cancel")
	_eject()


## World transform of the victim at the bay (sideways in the jaws).
func bay_transform() -> Transform3D:
	var bay: Node3D = _crusher.get_node_or_null("CompactorBay") as Node3D
	var xf: Transform3D = bay.global_transform if bay != null else _crusher.global_transform
	return Transform3D(xf.basis.orthonormalized().rotated(xf.basis.y.normalized(), BAY_YAW), xf.origin)


func _physics_process(delta: float) -> void:
	_tick_exceptions(delta)
	if not is_busy():
		return
	if _victim == null or not is_instance_valid(_victim) or _crusher == null or not is_instance_valid(_crusher):
		_reset_state()
		return
	_elapsed_s += delta
	if _crusher.global_position.y < Tuning.get_float("weapons.compactor_fall_y"):
		_release_to_spawn()
		return
	if (_crusher_hull != null and _crusher_hull.hp <= 0) \
			or _crusher.tilt_deg() > Tuning.get_float("weapons.compactor_max_tilt_deg"):
		cancel("crusher_down")
		return
	if _elapsed_s * 1000.0 > float(Tuning.get_int("weapons.compactor_timeout_ms")):
		cancel("timeout")
		return
	if state == State.GRAB:
		if _elapsed_s * 1000.0 >= float(Tuning.get_int("weapons.compactor_grab_ms")):
			state = State.CRUSH
			_place(1.0)
			_emit("crush")
		return
	_crush_s += delta
	if not Tuning.get_bool("weapons.compactor_simple"):
		_place(1.0)
	_step_ticks()


func _step_ticks() -> void:
	var crush_s: float = Tuning.get_int("weapons.compactor_crush_ms") / 1000.0
	var ticks: int = maxi(1, Tuning.get_int("weapons.compactor_ticks"))
	while _ticks_done < ticks and _crush_s >= crush_s * float(_ticks_done) / float(ticks):
		var dmg: int = _tick_damage(_ticks_done, ticks)
		_ticks_done += 1
		if _ticks_done == 1:
			SlowMoDirector.request(&"compactor", _victim.global_position)
		_emit("tick")
		if _victim_hull != null and dmg >= _victim_hull.hp:
			var hull: DamageHull = _victim_hull
			var pos: Vector3 = _victim.global_position
			_release_at_bay()  # never leave a wreck frozen inside the truck
			hull.apply_damage(dmg, SOURCE, pos)
			return
		if _victim_hull != null:
			_victim_hull.apply_damage(dmg, SOURCE, _victim.global_position)
	if _crush_s >= crush_s:
		_eject()


func _tick_damage(index: int, ticks: int) -> int:
	var total: int = Tuning.get_int("weapons.compactor_damage")
	var base: int = total / ticks
	return base + (total - base * ticks if index == ticks - 1 else 0)


func _place(t: float) -> void:
	if _victim == null or not is_instance_valid(_victim) or _crusher == null:
		return
	var target: Transform3D = bay_transform()
	var xf: Transform3D = _start_xf.interpolate_with(target, clampf(t, 0.0, 1.0))
	_victim.set_puppet_state(CarState.from_transform(xf, Vector3.ZERO, Vector3.ZERO))


func _eject() -> void:
	var victim: ChassisPhysics = _victim  # kept past _reset_state below
	var spot: Vector3 = _eject_spot()
	var flat_basis: Basis = Basis(Vector3.UP, _crusher.global_rotation.y)
	_unfreeze(Transform3D(flat_basis, spot))
	var back: Vector3 = Vector3(_crusher.global_basis.z.x, 0.0, _crusher.global_basis.z.z).normalized()
	var dir: Vector3 = (back + Vector3.UP).normalized()
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	var speed: float = sqrt(maxf(Tuning.get_float("weapons.compactor_eject_impulse"), 0.0) * g)
	if _auth.is_authority:
		victim.apply_external_impulse(dir * speed * victim.mass)
	if _victim_hull != null:
		_victim_hull.set_invulnerable(Tuning.get_float("weapons.compactor_eject_invuln_s"))
	_exceptions[victim] = Tuning.get_int("weapons.compactor_exception_ms") / 1000.0
	_emit("eject", dir * speed)
	_reset_state()


func _release_at_bay() -> void:  # victim KO mid-crush: let go at the bay, then the wreck plays
	_emit("release")
	var victim: ChassisPhysics = _victim
	_unfreeze(victim.global_transform)
	_set_exception(victim, false)
	_reset_state()


func _release_to_spawn() -> void:  # Crusher fell off holding a victim: nearest spawn, no fall damage
	_emit("release")
	var victim: ChassisPhysics = _victim
	var xf: Transform3D = _start_xf
	if spawn_provider.is_valid():
		xf = spawn_provider.call(victim_slot, _crusher.global_position)
	_unfreeze(xf)
	_set_exception(victim, false)
	if _victim_hull != null:
		_victim_hull.set_invulnerable(Tuning.get_float("weapons.compactor_eject_invuln_s"))
	_reset_state()


func _unfreeze(xf: Transform3D) -> void:
	if _victim_hull != null:
		_victim_hull.exclusive_source = ""
	_victim.set_puppet_state(CarState.from_transform(xf, Vector3.ZERO, Vector3.ZERO))
	_victim.control_mode = _victim_mode
	_victim.global_transform = xf
	_victim.linear_velocity = Vector3.ZERO
	_victim.angular_velocity = Vector3.ZERO
	_victim.reset_physics_interpolation()


func _reset_state() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _crusher != null and is_instance_valid(_crusher):
		_crusher.drive_scale = 1.0
		_crusher.frozen_by_special = false
	state = State.IDLE
	_victim = null
	_victim_hull = null
	victim_slot = -1


## Behind-above the truck, else the first free of 4 fallbacks, else high above the truck.
func _eject_spot() -> Vector3:
	var o: Vector3 = _crusher.global_position
	var back: Vector3 = Vector3(_crusher.global_basis.z.x, 0.0, _crusher.global_basis.z.z).normalized()
	var side: Vector3 = back.cross(Vector3.UP).normalized()
	var reach: float = Tuning.get_float("vehicles.%s.half_length_m" % _crusher.vehicle_id) \
			+ Tuning.get_float("vehicles.%s.half_length_m" % _victim.vehicle_id) + EJECT_GAP_M
	var up: Vector3 = Vector3.UP * EJECT_HEIGHT_M
	var candidates: Array[Vector3] = [o + back * reach + up, o + side * reach + up,
		o - side * reach + up, o - back * (reach + 1.5) + up, o + Vector3.UP * 4.0]
	for p: Vector3 in candidates:
		if _spot_free(p):
			return p
	return candidates.back()


func _spot_free(pos: Vector3) -> bool:
	var shape_node: CollisionShape3D = _victim.get_node_or_null("BodyShape") as CollisionShape3D
	if shape_node == null or shape_node.shape == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape_node.shape
	q.transform = Transform3D(Basis(Vector3.UP, _crusher.global_rotation.y), pos)
	q.collision_mask = SHAPE_MASK
	q.exclude = [_victim.get_rid(), _crusher.get_rid()]
	return _crusher.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _set_exception(victim: ChassisPhysics, on: bool) -> void:
	if victim == null or not is_instance_valid(victim) or _crusher == null:
		return
	if on:
		_crusher.add_collision_exception_with(victim)
		victim.add_collision_exception_with(_crusher)
	else:
		_crusher.remove_collision_exception_with(victim)
		victim.remove_collision_exception_with(_crusher)


func _tick_exceptions(delta: float) -> void:
	for body: Variant in _exceptions.keys():
		var left: float = float(_exceptions[body]) - delta
		if left > 0.0 and is_instance_valid(body):
			_exceptions[body] = left
			continue
		_exceptions.erase(body)
		_set_exception(body as ChassisPhysics, false)


## Guest mirror (T-013): keep `body` collision-exempt with the Crusher for `seconds` (INF = until
## called again with a finite time).
func hold_exception(body: ChassisPhysics, seconds: float) -> void:
	_set_exception(body, true)
	_exceptions[body] = seconds


## Removes every pending collision exception now (teardown / round reset).
func clear_exceptions() -> void:
	for body: Variant in _exceptions.keys():
		_set_exception(body as ChassisPhysics, false)
	_exceptions.clear()


func _emit(phase: String, eject_vel: Vector3 = Vector3.ZERO) -> void:
	if _auth != null and _auth.is_authority:
		_auth.emit(&"compactor_grab", {"crusher_slot": _crusher_slot, "victim_slot": victim_slot,
			"phase": phase, "eject_vel": eject_vel})
