## Guest estimate of the Host's world clock (T-037, T-058): sim ticks scaled by slow-mo, so timed
## props (`CarLift`, `Train`) slow down with everything else. Nothing extra is on the wire: between
## two snapshots the Host's clock moved by the round timer while a round runs (exact, also across
## lost packets), else by the tick difference times the mean time scale.
## Public: `ticks` (-1 = unknown), `reset()`, `advance(scale)` per physics tick,
## `observe(snapshot, rtt_ms)`.
class_name WorldClock
extends RefCounted

const TICKS_PER_SECOND: float = 60.0
## Snap when off by more than this, else pull in by `GAIN` per snapshot.
const SNAP_TICKS: float = 30.0
const GAIN: float = 0.08
const MAX_STEP_TICKS: float = 0.5
const ROUND_PHASES: PackedInt32Array = [MatchController.Phase.FIGHTING, MatchController.Phase.SUDDEN_DEATH]

var ticks: float = -1.0

var _host_ticks: float = 0.0
var _last: SnapshotState = null


func reset() -> void:
	ticks = -1.0
	_host_ticks = 0.0
	_last = null


func advance(scale: float) -> void:
	if ticks >= 0.0:
		ticks += scale


## The snapshot left the Host ~RTT/2 ago and the Guest's car runs ~RTT/2 ahead of the Host, so the
## Guest's present is about one RTT past the snapshot. Snaps on a big error, else eases in.
func observe(snap: SnapshotState, rtt_ms: float) -> void:
	if _last == null:
		_host_ticks = float(snap.sim_tick)
	else:
		_host_ticks += _elapsed(_last, snap)
	_last = snap
	var scale: float = float(snap.time_scale_percent) / 100.0
	var target: float = _host_ticks + rtt_ms * 0.001 * TICKS_PER_SECOND * scale
	var err: float = target - ticks
	if ticks < 0.0 or absf(err) > SNAP_TICKS:
		ticks = target
	else:
		ticks += clampf(err * GAIN, -MAX_STEP_TICKS, MAX_STEP_TICKS)


static func _elapsed(a: SnapshotState, b: SnapshotState) -> float:
	var round_ms: int = a.round_time_ms - b.round_time_ms
	if a.match_phase == b.match_phase and a.round_index == b.round_index and round_ms > 0 \
			and ROUND_PHASES.has(b.match_phase):
		return float(round_ms) * 0.001 * TICKS_PER_SECOND
	return float(b.sim_tick - a.sim_tick) * float(a.time_scale_percent + b.time_scale_percent) / 200.0
