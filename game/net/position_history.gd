## Per-slot position ring buffer for Host lag-compensated rewind (`Authority.rewound_position`,
## specs/networking.md §3.5, T-008b). Stores `(time_ms, position)` samples on `RealClock` and
## linearly interpolates between the two samples bracketing `latest_ms - ago_ms`.
## Public: `record(slot, pos, now_ms)`, `sample(slot, ago_ms) -> Vector3`, `clear()`.
class_name PositionHistory
extends RefCounted

const MAX_SAMPLES: int = 36  # ~600 ms at 60 Hz

var _slots: Dictionary = {}  # slot: int -> Array[Dictionary{t: float, p: Vector3}]


func record(slot: int, pos: Vector3, now_ms: float) -> void:
	if not _slots.has(slot):
		_slots[slot] = []
	var buf: Array = _slots[slot]
	buf.append({"t": now_ms, "p": pos})
	if buf.size() > MAX_SAMPLES:
		buf.pop_front()


func sample(slot: int, ago_ms: float) -> Vector3:
	if not _slots.has(slot):
		return Vector3.ZERO
	var buf: Array = _slots[slot]
	if buf.is_empty():
		return Vector3.ZERO
	var latest: Dictionary = buf[buf.size() - 1]
	if ago_ms <= 0.0 or buf.size() == 1:
		return latest["p"] as Vector3
	var target_ms: float = float(latest["t"]) - ago_ms
	var oldest: Dictionary = buf[0]
	if target_ms <= float(oldest["t"]):
		return oldest["p"] as Vector3
	for i: int in range(buf.size() - 1, 0, -1):
		var b: Dictionary = buf[i]
		var a: Dictionary = buf[i - 1]
		var ta: float = float(a["t"])
		var tb: float = float(b["t"])
		if target_ms >= ta and target_ms <= tb:
			var span: float = tb - ta
			var frac: float = clampf((target_ms - ta) / span, 0.0, 1.0) if span > 1e-6 else 1.0
			return (a["p"] as Vector3).lerp(b["p"] as Vector3, frac)
	return latest["p"] as Vector3


func clear() -> void:
	_slots.clear()
