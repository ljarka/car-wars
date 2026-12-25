## `spc:compactor` — the Crusher's Hydraulic Compactor (game-design §5.1, networking §3.5, T-013).
## Authority: `try_activate()` runs the capture check (front cone `weapons.compactor_range_m` /
## `compactor_cone_deg` from the truck's nose, line of sight; for a remote Crusher in 2P also the
## target's rewound position, `min(net.interp_buffer_ms + 50, compactor_lag_cap_ms)` ago). Hit ->
## `CompactorGrab.start` and true (the caller spends the charge); miss -> `whiff` event + sim-time
## cooldown and false (the charge is kept). Snapshot writer: bit 5 on the victim, bit 8 on the
## Crusher. Guest reader (symmetric rule): a car with bit 5 becomes `PUPPET` on this Crusher's local
## `CompactorBay`; own Crusher with bit 8 predicts `compactor_drive_scale`. On release the own car
## adopts the newest Host state; a remote car eases from the bay to its playout over `EJECT_BLEND_S`.
## Public: `REF_ID`, `grab`, `setup(crusher, slot, cars, hulls, authority)`, `teardown()`,
## `try_activate() -> bool`, `cancel(why)`, `is_busy()`, `whiff_left_s()`, `attached_slot()`.
class_name CompactorSpecial
extends Node

const REF_ID: String = "spc:compactor"
const LOS_MASK: int = 1 | 128
const LAG_EXTRA_MS: float = 50.0
const EJECT_BLEND_S: float = 0.45

var grab: CompactorGrab = null

var _crusher: ChassisPhysics = null
var _slot: int = 0
var _cars: Array[ChassisPhysics] = []
var _hulls: Array[DamageHull] = []
var _loadout: WeaponLoadout = null
var _jaws: Node = null
var _auth: Node = null
var _whiff_left_s: float = 0.0
var _writer_cb: Callable = Callable()
var _reader_cb: Callable = Callable()
## Guest: slot currently attached to this Crusher's bay (-1 none).
var _attached: int = -1
var _attach_from: Transform3D = Transform3D.IDENTITY
var _attach_t: float = 1.0
var _blend_slot: int = -1
var _blend_from: Transform3D = Transform3D.IDENTITY
var _blend_t: float = 0.0


func setup(crusher: ChassisPhysics, slot: int, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		authority: Node = null, loadout: WeaponLoadout = null) -> void:
	teardown()
	_crusher = crusher
	_slot = slot
	_cars = cars
	_hulls = hulls
	_loadout = loadout
	_auth = authority if authority != null else Authority
	grab = CompactorGrab.new()
	grab.name = "Grab"
	add_child(grab)
	grab.setup(crusher, slot, hulls[slot] if slot < hulls.size() else null, _auth)
	_jaws = crusher.get_node_or_null("Visual/CrusherJaws")
	if _jaws != null and _jaws.has_method("bind"):
		_jaws.call("bind", _auth, slot)
	if _loadout != null:
		_loadout.loadout_changed.connect(_on_loadout_changed)
	if _jaws != null and _jaws.has_method("set_armed"):
		_jaws.call("set_armed", _loadout != null and _loadout.special_charges > 0)
	_writer_cb = Callable(self, "_write_snapshot")
	_reader_cb = Callable(self, "_read_snapshot")
	_auth.register_snapshot_writer(_writer_cb)
	_auth.register_snapshot_reader(_reader_cb)


func _on_loadout_changed(p_slot: int, _wid: int, _ammo: int, charges: int) -> void:
	if p_slot == _slot and _jaws != null and is_instance_valid(_jaws) and _jaws.has_method("set_armed"):
		_jaws.call("set_armed", charges > 0)


func teardown() -> void:
	if _loadout != null and is_instance_valid(_loadout) and _loadout.loadout_changed.is_connected(_on_loadout_changed):
		_loadout.loadout_changed.disconnect(_on_loadout_changed)
	_loadout = null
	_jaws = null
	if grab != null and is_instance_valid(grab):
		grab.cancel("teardown")
		grab.clear_exceptions()
		grab.queue_free()
	grab = null
	_detach()
	if _auth != null and is_instance_valid(_auth):
		if _writer_cb.is_valid():
			_auth.unregister_snapshot_writer(_writer_cb)
		if _reader_cb.is_valid():
			_auth.unregister_snapshot_reader(_reader_cb)
	_auth = null


func _exit_tree() -> void:
	teardown()


func is_busy() -> bool:
	return grab != null and grab.is_busy()


func whiff_left_s() -> float:
	return _whiff_left_s


func attached_slot() -> int:
	return _attached


func cancel(why: String = "cancel") -> void:
	if grab != null:
		grab.cancel(why)
		grab.clear_exceptions()


## Authority. True = grabbed (spend a charge); false = busy, cooling down or a whiff (keep it).
func try_activate() -> bool:
	if _auth == null or not _auth.require(&"special"):
		return false
	if is_busy() or _whiff_left_s > 0.0 or _crusher == null or not _alive(_slot):
		return false
	var target: int = _find_target()
	if target < 0:
		_whiff_left_s = Tuning.get_int("weapons.compactor_whiff_cooldown_ms") / 1000.0
		_auth.emit(&"compactor_grab", {"crusher_slot": _slot, "victim_slot": -1, "phase": "whiff",
			"eject_vel": Vector3.ZERO})
		return false
	grab.start(_cars[target], target, _hulls[target] if target < _hulls.size() else null)
	return true


func _physics_process(delta: float) -> void:
	if _whiff_left_s > 0.0:
		_whiff_left_s = maxf(0.0, _whiff_left_s - delta)
	if _auth != null and not _auth.is_authority and _attached >= 0:
		_attach_t = minf(1.0, _attach_t + delta / maxf(Tuning.get_int("weapons.compactor_grab_ms") / 1000.0, 0.01))
		_attach(_attached)  # keep the victim on the bay between snapshots


func _find_target() -> int:
	for i: int in _cars.size():
		if i == _slot or _cars[i] == null or not _alive(i) or Teams.are_allies(_slot, i, _cars.size()):
			continue
		if _hulls[i].exclusive_source != "":
			continue  # already in the jaws of another Crusher
		if _capturable(_cars[i].global_position, _cars[i]):
			return i
		var rewound: Vector3 = _rewound(i)
		if rewound != Vector3.INF and _capturable(rewound, _cars[i]):
			return i
	return -1


func _capturable(target_pos: Vector3, target: ChassisPhysics) -> bool:
	var fwd: Vector3 = -_crusher.global_basis.z
	fwd = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var half: float = Tuning.get_float("vehicles.%s.half_length_m" % _crusher.vehicle_id)
	var nose: Vector3 = _crusher.global_position + fwd * half
	var to: Vector3 = target_pos - nose
	to.y = 0.0
	if to.length() > Tuning.get_float("weapons.compactor_range_m"):
		return false
	if to.length() > 0.01 and rad_to_deg(fwd.angle_to(to.normalized())) > Tuning.get_float("weapons.compactor_cone_deg"):
		return false
	var from: Vector3 = _crusher.global_position + Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(from, target_pos + Vector3.UP * 0.5, LOS_MASK,
			[_crusher.get_rid(), target.get_rid()])
	return _crusher.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## 2P lag compensation for a remote Crusher (Host side); `Vector3.INF` when not applicable.
func _rewound(target: int) -> Vector3:
	if _auth.local_slot == _slot or _slot >= Teams.PLAYERS or str(_auth.match_id) == "":
		return Vector3.INF
	var ago: float = minf(float(Tuning.get_int("net.interp_buffer_ms")) + LAG_EXTRA_MS,
			float(Tuning.get_int("weapons.compactor_lag_cap_ms")))
	var p: Vector3 = _auth.rewound_position(target, ago)
	return p if p != Vector3.ZERO else Vector3.INF


func _alive(slot: int) -> bool:
	return slot < _hulls.size() and _hulls[slot] != null and _hulls[slot].hp > 0


func _write_snapshot(state: SnapshotState) -> void:
	if grab == null or _slot >= state.cars.size():
		return
	state.set_flag(_slot, SnapshotState.Flag.COMPACTOR_ACTIVE, grab.is_busy())
	if grab.is_busy() and grab.victim_slot >= 0 and grab.victim_slot < state.cars.size():
		state.set_flag(grab.victim_slot, SnapshotState.Flag.GRABBED_IN_COMPACTOR, true)
		state.set_grabber(grab.victim_slot, _slot)


func _read_snapshot(_playout: SnapshotState, newest: SnapshotState) -> void:
	if newest == null or _auth == null or _auth.is_authority or _slot >= newest.cars.size():
		return
	var active: bool = newest.has_flag(_slot, SnapshotState.Flag.COMPACTOR_ACTIVE)
	if _slot == _auth.local_slot and _crusher != null:
		_crusher.drive_scale = Tuning.get_float("weapons.compactor_drive_scale") if active else 1.0
	var victim: int = -1
	for i: int in mini(newest.cars.size(), _cars.size()):
		if active and i != _slot and newest.has_flag(i, SnapshotState.Flag.GRABBED_IN_COMPACTOR) \
				and newest.grabber(i) == _slot:
			victim = i
	if victim != _attached:
		_detach(newest)
	elif _blend_slot >= 0:
		_blend_remote()
	if victim >= 0:
		if _attached != victim:
			_attach_from = _cars[victim].global_transform
			_attach_t = 0.0
			grab.hold_exception(_cars[victim], INF)  # same no-collision as on the Host
		_attached = victim
		_attach(victim)


func _attach(slot: int) -> void:
	var car: ChassisPhysics = _cars[slot]
	if car == null or not is_instance_valid(car) or grab == null:
		return
	if car.control_mode != ChassisPhysics.ControlMode.PUPPET:
		car.control_mode = ChassisPhysics.ControlMode.PUPPET
	var xf: Transform3D = _attach_from.interpolate_with(grab.bay_transform(), _attach_t)
	car.set_puppet_state(CarState.from_transform(xf, Vector3.ZERO, Vector3.ZERO))


## Guest: bit 5 cleared — own car back to `PREDICTED` on the newest Host state (the eject launch is
## authority-follow); a remote car starts its ease from the bay.
func _detach(newest: SnapshotState = null) -> void:
	if _attached < 0:
		return
	var car: ChassisPhysics = _cars[_attached] if _attached < _cars.size() else null
	if car != null and is_instance_valid(car) and grab != null:
		grab.hold_exception(car, Tuning.get_int("weapons.compactor_exception_ms") / 1000.0)
	if car != null and is_instance_valid(car) and _auth != null:
		if _attached == _auth.local_slot:
			car.control_mode = ChassisPhysics.ControlMode.PREDICTED
			if newest != null and _attached < newest.cars.size():
				var c: SnapshotState.Car = newest.cars[_attached]
				var cs := CarState.new()
				cs.position = c.position
				cs.rotation = c.rotation
				cs.linear_velocity = c.linear_velocity
				cs.angular_velocity = c.angular_velocity
				car.queue_correction(cs, 1.0)
			car.reset_physics_interpolation()
		else:
			_blend_slot = _attached
			_blend_from = grab.bay_transform() if grab != null else car.global_transform
			_blend_t = 0.0
	_attached = -1


## Remote car after release: from the bay to the playout pose the session just placed.
func _blend_remote() -> void:
	var car: ChassisPhysics = _cars[_blend_slot]
	_blend_t += get_physics_process_delta_time() / EJECT_BLEND_S
	if _blend_t >= 1.0 or car == null or not is_instance_valid(car):
		_blend_slot = -1
		return
	var xf: Transform3D = _blend_from.interpolate_with(car.global_transform, smoothstep(0.0, 1.0, _blend_t))
	car.set_puppet_state(CarState.from_transform(xf, Vector3.ZERO, Vector3.ZERO))
