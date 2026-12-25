## Buffered snapshot interpolator for the Guest's remote view (specs/networking.md §3.1, T-008b).
## Keyed by `sim_tick` (with monotonic `snapshot_seq` stale-drop), plays out `interp_buffer_ms`
## (default 100 ms = 6 ticks at 60 Hz) behind the newest snapshot, and extrapolates up to
## `interp_max_extrap_ms` (default 150 ms) when the buffer runs dry.
## Public: `push(snapshot) -> bool`, `advance(now_ms)`, `sample() -> SnapshotState`,
## `playout_tick() -> float`, `newest() -> SnapshotState`, `newest_seq()`, `reset()`.
class_name SnapshotInterpolator
extends RefCounted

const MAX_BUFFER: int = 32
const TICKS_PER_SECOND: float = 60.0
const HARD_DRIFT_TICKS: float = 12.0
const DRIFT_PULL_RATE: float = 4.0

var interp_buffer_ms: int = 100
var max_extrap_ms: int = 150

var _buffer: Array[SnapshotState] = []
var _newest_seq: int = -1
var _playout_tick: float = 0.0
var _initialized: bool = false
var _last_advance_ms: float = 0.0


func _init(p_buffer_ms: int = 100, p_max_extrap_ms: int = 150) -> void:
	interp_buffer_ms = maxi(0, p_buffer_ms)
	max_extrap_ms = maxi(0, p_max_extrap_ms)


func reset() -> void:
	_buffer.clear()
	_newest_seq = -1
	_playout_tick = 0.0
	_initialized = false
	_last_advance_ms = 0.0


func newest_seq() -> int:
	return _newest_seq


func playout_tick() -> float:
	return _playout_tick


func newest() -> SnapshotState:
	return _buffer[_buffer.size() - 1] if not _buffer.is_empty() else null


## Inserts a snapshot if `snapshot_seq > newest_seq`; returns false on stale/duplicate snapshots.
func push(snap: SnapshotState, now_ms: float) -> bool:
	if snap == null or snap.snapshot_seq <= _newest_seq:
		return false
	_newest_seq = snap.snapshot_seq
	_buffer.append(snap.copy())
	if _buffer.size() > MAX_BUFFER:
		_buffer.pop_front()
	var delay_ticks: float = float(interp_buffer_ms) * TICKS_PER_SECOND / 1000.0
	if not _initialized:
		_initialized = true
		_playout_tick = float(snap.sim_tick) - delay_ticks
		_last_advance_ms = now_ms
	return true


## Advances the playout head on `RealClock` (60 sim ticks / real second, even during slow-mo).
func advance(now_ms: float) -> void:
	if not _initialized or _buffer.is_empty():
		return
	var real_dt: float = maxf(0.0, (now_ms - _last_advance_ms) / 1000.0)
	_last_advance_ms = now_ms
	_playout_tick += real_dt * TICKS_PER_SECOND
	var target: float = float(newest().sim_tick) - float(interp_buffer_ms) * TICKS_PER_SECOND / 1000.0
	var drift: float = target - _playout_tick
	if absf(drift) > HARD_DRIFT_TICKS:
		_playout_tick = target
	elif absf(drift) > 0.5:
		_playout_tick += drift * minf(1.0, DRIFT_PULL_RATE * real_dt)


## Returns the interpolated (or bounded-extrapolated) `SnapshotState` at `playout_tick`.
func sample() -> SnapshotState:
	if _buffer.is_empty():
		return null
	if _buffer.size() == 1 or _playout_tick <= float(_buffer[0].sim_tick):
		return _buffer[0].copy()
	var last: SnapshotState = _buffer[_buffer.size() - 1]
	if _playout_tick >= float(last.sim_tick):
		return _extrapolate(last, _playout_tick - float(last.sim_tick))
	for i: int in range(_buffer.size() - 1):
		var a: SnapshotState = _buffer[i]
		var b: SnapshotState = _buffer[i + 1]
		if _playout_tick >= float(a.sim_tick) and _playout_tick <= float(b.sim_tick):
			var span: float = float(b.sim_tick - a.sim_tick)
			var t: float = clampf((_playout_tick - float(a.sim_tick)) / span, 0.0, 1.0) if span > 0.0 else 1.0
			return _lerp_snapshots(a, b, t)
	return last.copy()


func _extrapolate(last: SnapshotState, extra_ticks: float) -> SnapshotState:
	var out: SnapshotState = last.copy()
	var real_s: float = minf(extra_ticks / TICKS_PER_SECOND, float(max_extrap_ms) / 1000.0)
	var sim_dt: float = real_s * (float(last.time_scale_percent) / 100.0)
	if sim_dt <= 0.0:
		return out
	for c: SnapshotState.Car in out.cars:
		c.position += c.linear_velocity * sim_dt
	return out


func _lerp_snapshots(a: SnapshotState, b: SnapshotState, t: float) -> SnapshotState:
	var out: SnapshotState = b.copy()
	out.sim_tick = roundi(lerpf(float(a.sim_tick), float(b.sim_tick), t))
	for i: int in mini(a.cars.size(), out.cars.size()):
		var ca: SnapshotState.Car = a.cars[i]
		var cb: SnapshotState.Car = b.cars[i]
		var co: SnapshotState.Car = out.cars[i]
		co.position = ca.position.lerp(cb.position, t)
		co.rotation = ca.rotation.slerp(cb.rotation, t).normalized()
		co.linear_velocity = ca.linear_velocity.lerp(cb.linear_velocity, t)
		co.angular_velocity = ca.angular_velocity.lerp(cb.angular_velocity, t)
	var prev_by_id: Dictionary = {}
	for pa: SnapshotState.Projectile in a.projectiles:
		prev_by_id[pa.id] = pa
	for po: SnapshotState.Projectile in out.projectiles:
		if prev_by_id.has(po.id):
			var pa: SnapshotState.Projectile = prev_by_id[po.id]
			po.position = pa.position.lerp(po.position, t)
			po.yaw = lerp_angle(pa.yaw, po.yaw, t)
			po.pitch = lerpf(pa.pitch, po.pitch, t)
	return out
