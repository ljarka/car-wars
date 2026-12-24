## Timetable of the Frost Pass train (T-058): a pure function of the clock, so Host and Guest (or
## Solo) get the same train from the same time and nothing is replicated. A train runs along X at
## Z = 0 from tunnel to tunnel once per cycle, at the end of it; the direction alternates.
## `at(t_s)` fills: `running`, `warning` (bells and lamps, also while running), `dir` (+1 = towards
## +X), `nose_x`, `speed`, `pass_index`. Public: `ENTRY_X`, `LENGTH_M`, `at(t_s)`, `cycle_s()`,
## `first_warning_s()`, `eta_s(x)` / `clear_s(x)` (seconds until the nose reaches / the tail leaves x).
class_name TrainSchedule
extends RefCounted

## The nose starts and the tail ends here: just behind the dark back wall of a tunnel portal.
const ENTRY_X: float = 85.0
## Engine with tender 15.4 m + eight 9 m wagons.
const LENGTH_M: float = 87.4
const TICKS_PER_SECOND: float = 60.0
const GAP_S: float = 0.5

var running: bool = false
var warning: bool = false
var dir: float = 1.0
var nose_x: float = -ENTRY_X
var speed: float = 0.0
var pass_index: int = 0

var _start_in_s: float = INF


func at(t_s: float) -> TrainSchedule:
	speed = Tuning.get_float("train.speed_mps")
	var cycle: float = cycle_s()
	pass_index = floori(t_s / cycle)
	dir = 1.0 if posmod(pass_index, 2) == 0 else -1.0
	var start: float = cycle - _travel_s() - GAP_S
	var since: float = t_s - float(pass_index) * cycle - start
	_start_in_s = -since
	running = since >= 0.0 and since < _travel_s()
	warning = running or (since < 0.0 and since >= -Tuning.get_float("train.warning_s"))
	nose_x = dir * (-ENTRY_X + maxf(since, 0.0) * speed)
	return self


## Never shorter than one warning + one pass, whatever the tuning says.
func cycle_s() -> float:
	return maxf(Tuning.get_float("train.interval_s"),
			Tuning.get_float("train.warning_s") + _travel_s() + 2.0 * GAP_S)


func first_warning_s() -> float:
	return cycle_s() - _travel_s() - GAP_S - Tuning.get_float("train.warning_s")


func eta_s(x: float) -> float:
	return _start_in_s + (ENTRY_X + dir * x) / _speed()


func clear_s(x: float) -> float:
	return eta_s(x) + LENGTH_M / _speed()


func _travel_s() -> float:
	return (2.0 * ENTRY_X + LENGTH_M) / _speed()


func _speed() -> float:
	return maxf(Tuning.get_float("train.speed_mps"), 1.0)
