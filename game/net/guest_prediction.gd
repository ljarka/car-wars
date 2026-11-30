## Guest client-side prediction & authority-follow reconciliation (specs/networking.md §3.2,
## ADR 0012, T-008b). Keeps a ring buffer `(input_seq -> CarState)`, blends small errors via
## `ChassisPhysics.queue_correction`, switches to extrapolated authority-follow on `external_impulse`
## or large velocity error, raises blend during/after slow-mo, and hard-snaps above `prediction_snap_m`.
## Public: `record(seq, state)`, `reconcile(car, host_car, ack_seq, newest_seq, ts_pct, now_ms)`,
## `reset()`, `last_pos_error`, `last_vel_error`, `authority_follows`, `hard_snaps`.
class_name GuestPrediction
extends RefCounted

const SIM_STEP_BASE: float = 1.0 / 60.0
const MAX_EXTRAP_TICKS: int = 20
const POS_EPSILON_M: float = 0.03
const VEL_EPSILON_MPS: float = 0.15
const AIRBORNE_Y_M: float = 0.85
const AIRBORNE_VY_MPS: float = 0.6
const GROUND_FLOOR_Y_M: float = 0.45

var last_pos_error: float = 0.0
var last_vel_error: float = 0.0
var authority_follows: int = 0
var hard_snaps: int = 0

var _history: Dictionary = {}  # seq: int -> CarState
var _seq_order: Array[int] = []
var _slowmo_until_ms: float = 0.0


func reset() -> void:
	_history.clear()
	_seq_order.clear()
	_slowmo_until_ms = 0.0
	last_pos_error = 0.0
	last_vel_error = 0.0
	authority_follows = 0
	hard_snaps = 0


func record(input_seq: int, state: CarState) -> void:
	var cap: int = maxi(10, Tuning.get_int("net.prediction_history"))
	if not _history.has(input_seq):
		_seq_order.append(input_seq)
	_history[input_seq] = state.copy()
	while _seq_order.size() > cap:
		var old_seq: int = _seq_order.pop_front()
		_history.erase(old_seq)


## Reconciles `car` (PREDICTED) against the Host's snapshot of Guest's car at `ack_seq`.
func reconcile(car: ChassisPhysics, host_car: SnapshotState.Car, ack_seq: int, newest_seq: int,
		time_scale_percent: int, now_ms: float, rtt_ms: float = 0.0) -> void:
	if car == null or host_car == null:
		return
	var host_state: CarState = _car_state_from_snapshot(host_car)
	var ts: float = clampf(float(time_scale_percent) / 100.0, 0.05, 2.0)
	if time_scale_percent != SnapshotState.TIME_SCALE_NORMAL_PERCENT:
		_slowmo_until_ms = now_ms + float(Tuning.get_int("net.slowmo_resync_ms"))

	var current: CarState = car.capture_state()
	var hist: CarState = _history.get(ack_seq, null) as CarState
	var ref_state: CarState = hist if hist != null else current
	last_pos_error = host_state.position.distance_to(ref_state.position)
	last_vel_error = host_state.linear_velocity.distance_to(ref_state.linear_velocity)

	var ext_imp: bool = ((host_car.status_flags >> SnapshotState.Flag.EXTERNAL_IMPULSE) & 1) == 1
	var vel_snap: bool = last_vel_error > Tuning.get_float("net.prediction_vel_snap_mps")
	var hard_snap: bool = last_pos_error > Tuning.get_float("net.prediction_snap_m")

	if ext_imp or vel_snap or hard_snap:
		# Extrapolate by snapshot transit age (RTT/2) + 1 tick (queue_correction replaces next tick).
		var transit_s: float = clampf(rtt_ms * 0.5 / 1000.0, 0.0, float(MAX_EXTRAP_TICKS) * SIM_STEP_BASE)
		var extrap_dt: float = (transit_s + SIM_STEP_BASE) * ts
		var target: CarState = _extrapolate_ballistic(host_state, extrap_dt)
		car.queue_correction(target, 1.0)
		if hard_snap:
			car.reset_physics_interpolation()
			hard_snaps += 1
		else:
			authority_follows += 1
		_rewrite_history_from(ack_seq, host_state, target, newest_seq)
		return

	if last_pos_error < POS_EPSILON_M and last_vel_error < VEL_EPSILON_MPS:
		return

	var blend: float = Tuning.get_float("net.prediction_blend_slowmo") \
		if now_ms <= _slowmo_until_ms else Tuning.get_float("net.prediction_blend")
	var step_dt: float = SIM_STEP_BASE * ts
	var pos_delta: Vector3 = host_state.position - ref_state.position
	var vel_delta: Vector3 = host_state.linear_velocity - ref_state.linear_velocity
	var target: CarState = current.copy()
	target.position = current.position + pos_delta + current.linear_velocity * step_dt
	target.linear_velocity = current.linear_velocity + vel_delta
	var rot_delta: Quaternion = host_state.rotation * ref_state.rotation.inverse()
	target.rotation = (rot_delta * current.rotation).normalized()
	target.angular_velocity = current.angular_velocity + (host_state.angular_velocity - ref_state.angular_velocity)
	car.queue_correction(target, blend)


func _extrapolate_ballistic(base: CarState, dt: float) -> CarState:
	var out: CarState = base.copy()
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	var airborne: bool = base.position.y > AIRBORNE_Y_M or base.linear_velocity.y > AIRBORNE_VY_MPS
	out.position = base.position + base.linear_velocity * dt
	if airborne:
		out.position.y -= 0.5 * g * dt * dt
		out.linear_velocity.y -= g * dt
		if out.position.y < GROUND_FLOOR_Y_M:
			out.position.y = GROUND_FLOOR_Y_M
			out.linear_velocity.y = maxf(0.0, out.linear_velocity.y)
	return out


func _rewrite_history_from(ack_seq: int, host_state: CarState, target: CarState,
		newest_seq: int) -> void:
	var span: float = float(maxi(1, newest_seq - ack_seq))
	for seq: int in _seq_order:
		if seq >= ack_seq:
			var t: float = clampf(float(seq - ack_seq) / span, 0.0, 1.0)
			_history[seq] = host_state.lerp_to(target, t)


static func _car_state_from_snapshot(c: SnapshotState.Car) -> CarState:
	var s: CarState = CarState.new()
	s.position = c.position
	s.rotation = c.rotation
	s.linear_velocity = c.linear_velocity
	s.angular_velocity = c.angular_velocity
	return s
