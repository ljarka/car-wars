## Real (unscaled) time for gesture windows, slow-mo durations, network timing, countdowns, UI and
## debounces (specs/game-design.md §3, ADR 0012). Reads `Time.get_ticks_msec()` in production;
## the test runner switches it to a deterministic virtual clock under `--fixed-fps 60`, stepped by
## `1000.0 / 60.0 ms` per frame, so fast-forwarded tests advance real-time timers cleanly.
## Public (static): `now_ms() -> float`, `set_virtual(enabled, start_ms := 0.0)`,
## `is_virtual()`, `advance_virtual(ms)`, `step_virtual_frame()`, `VIRTUAL_FRAME_MS`.
class_name RealClock
extends RefCounted

const VIRTUAL_FRAME_MS: float = 1000.0 / 60.0

static var _virtual: bool = false
static var _virtual_ms: float = 0.0


static func now_ms() -> float:
	return _virtual_ms if _virtual else float(Time.get_ticks_msec())


static func set_virtual(enabled: bool, start_ms: float = 0.0) -> void:
	_virtual = enabled
	_virtual_ms = start_ms


static func is_virtual() -> bool:
	return _virtual


static func advance_virtual(ms: float) -> void:
	if _virtual:
		_virtual_ms += ms


## Called once per rendered frame by the test runner in virtual mode.
static func step_virtual_frame() -> void:
	advance_virtual(VIRTUAL_FRAME_MS)
