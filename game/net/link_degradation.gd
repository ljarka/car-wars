## Adaptive Nearby degradation ladder (specs/networking.md §5.1, T-024).
## Pure `RefCounted` driven by `RealClock.now_ms()`. Tracks rolling RTT samples (p95) and fast-path
## send drop rate. When pressure exceeds `net.nearby_degrade_drop_pct` or `net.nearby_degrade_rtt_ms`
## for `net.nearby_degrade_hold_s`, steps down:
##   stage 0: normal (default rate, 16 projectiles)
##   stage 1: rate capped at 20 Hz, 16 projectiles
##   stage 2: rate capped at 20 Hz, 8 projectiles
##   stage 3: rate capped at 15 Hz, 4 projectiles
## Recovery climbs back one stage after `net.nearby_recover_hold_s` of healthy link.
## Public: `stage`, `peer_stage`, `effective_stage()`, `is_degraded()`, `record_rtt(ms)`,
## `record_send(ok)`, `set_peer_stage(s)`, `step(now_ms)`, `effective_rate_hz(base_hz)`,
## `effective_projectile_cap()`, `rtt_p95_ms()`, `drop_pct()`, `diagnostics()`, `reset()`,
## signal `stage_changed(effective_stage, prev_effective, reason)`.
class_name LinkDegradation
extends RefCounted

signal stage_changed(new_stage: int, prev_stage: int, reason: String)

const MAX_STAGE: int = 3
const RTT_WINDOW: int = 30
const SEND_WINDOW: int = 30
const RATE_CAPS: PackedInt32Array = [0, 20, 20, 15]
const PROJ_CAPS: PackedInt32Array = [16, 16, 8, 4]
## Extra round-trip framing delay added by our own 20/15 Hz throttle vs 30 Hz baseline.
const CADENCE_OVERHEAD_MS: PackedFloat32Array = [0.0, 34.0, 34.0, 68.0]

var stage: int = 0
var peer_stage: int = 0
var max_stage_reached: int = 0
var degrade_count: int = 0
var recover_count: int = 0
var total_sends: int = 0
var total_drops: int = 0

var degrade_drop_pct: float = 5.0
var degrade_rtt_ms: float = 150.0
var degrade_hold_ms: float = 2000.0
var recover_hold_ms: float = 6000.0

var _rtt_samples: PackedFloat32Array = PackedFloat32Array()
var _send_results: PackedByteArray = PackedByteArray()  # 1 = ok, 0 = dropped
var _pressure_since_ms: float = -1.0
var _healthy_since_ms: float = -1.0
var _last_effective: int = 0


func configure_from_tuning() -> void:
	if Tuning == null:
		return
	degrade_drop_pct = Tuning.get_float("net.nearby_degrade_drop_pct")
	degrade_rtt_ms = Tuning.get_float("net.nearby_degrade_rtt_ms")
	degrade_hold_ms = Tuning.get_float("net.nearby_degrade_hold_s") * 1000.0
	recover_hold_ms = Tuning.get_float("net.nearby_recover_hold_s") * 1000.0


func reset() -> void:
	stage = 0
	peer_stage = 0
	max_stage_reached = 0
	degrade_count = 0
	recover_count = 0
	total_sends = 0
	total_drops = 0
	_rtt_samples.clear()
	_send_results.clear()
	_pressure_since_ms = -1.0
	_healthy_since_ms = -1.0
	_last_effective = 0


func record_rtt(sample_ms: float) -> void:
	var val: float = maxf(0.0, sample_ms)
	_rtt_samples.append(val)
	if _rtt_samples.size() > RTT_WINDOW:
		_rtt_samples = _rtt_samples.slice(_rtt_samples.size() - RTT_WINDOW)


func record_send(ok: bool) -> void:
	total_sends += 1
	if not ok:
		total_drops += 1
	_send_results.append(1 if ok else 0)
	if _send_results.size() > SEND_WINDOW:
		_send_results = _send_results.slice(_send_results.size() - SEND_WINDOW)


func set_peer_stage(new_peer_stage: int) -> void:
	peer_stage = clampi(new_peer_stage, 0, MAX_STAGE)
	_check_effective_change("peer_stage")


func rtt_p95_ms() -> float:
	if _rtt_samples.is_empty():
		return 0.0
	var sorted: Array[float] = []
	for v: float in _rtt_samples:
		sorted.append(v)
	sorted.sort()
	var idx: int = clampi(int(ceil(float(sorted.size()) * 0.95)) - 1, 0, sorted.size() - 1)
	return sorted[idx]


func drop_pct() -> float:
	if _send_results.is_empty():
		return 0.0
	var drops: int = 0
	for b: int in _send_results:
		if b == 0:
			drops += 1
	return 100.0 * float(drops) / float(_send_results.size())


func effective_stage() -> int:
	return maxi(stage, peer_stage)


func is_degraded() -> bool:
	return effective_stage() > 0


func effective_rate_hz(base_hz: int) -> int:
	var cap: int = RATE_CAPS[effective_stage()]
	return mini(base_hz, cap) if cap > 0 else base_hz


func effective_projectile_cap() -> int:
	return PROJ_CAPS[effective_stage()]


func step(now_ms: float) -> int:
	var p95: float = rtt_p95_ms()
	var effective_p95: float = maxf(0.0, p95 - CADENCE_OVERHEAD_MS[stage])
	var drops: float = drop_pct()
	var pressured: bool = (not _send_results.is_empty() and drops > degrade_drop_pct) \
		or (not _rtt_samples.is_empty() and effective_p95 > degrade_rtt_ms)
	if pressured:
		_healthy_since_ms = -1.0
		if _pressure_since_ms < 0.0:
			_pressure_since_ms = now_ms
		elif stage < MAX_STAGE and now_ms - _pressure_since_ms >= degrade_hold_ms:
			stage += 1
			degrade_count += 1
			max_stage_reached = maxi(max_stage_reached, stage)
			_pressure_since_ms = now_ms
			_check_effective_change("pressure_rtt_%.0f_drop_%.1f" % [p95, drops])
	else:
		_pressure_since_ms = -1.0
		if stage > 0:
			if _healthy_since_ms < 0.0:
				_healthy_since_ms = now_ms
			elif now_ms - _healthy_since_ms >= recover_hold_ms:
				stage -= 1
				recover_count += 1
				_healthy_since_ms = now_ms
				_check_effective_change("recovered")
		else:
			_healthy_since_ms = -1.0
	return effective_stage()


func diagnostics() -> Dictionary:
	return {
		"stage": effective_stage(),
		"local_stage": stage,
		"peer_stage": peer_stage,
		"max_stage": max_stage_reached,
		"degrade_count": degrade_count,
		"recover_count": recover_count,
		"rtt_p95_ms": snappedf(rtt_p95_ms(), 0.1),
		"drop_pct": snappedf(drop_pct(), 0.1),
		"total_drops": total_drops,
	}


func _check_effective_change(reason: String) -> void:
	var eff: int = effective_stage()
	if eff == _last_effective:
		return
	var prev: int = _last_effective
	_last_effective = eff
	max_stage_reached = maxi(max_stage_reached, eff)
	stage_changed.emit(eff, prev, reason)
