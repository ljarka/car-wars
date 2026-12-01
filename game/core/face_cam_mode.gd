## Pure mode state machine for the circular Face-Cam PiP HUD (ADR 0020).
## Cycles `SELF -> OPPONENT -> OFF` in 2P and `SELF <-> OFF` in Solo via horizontal swipe.
## Public: `Mode`, `mode`, `opponent_available`, `cycle(direction)`,
## `set_opponent_available(available)`, `is_active()`, `label_key()`, `player_slot()`.
class_name FaceCamMode
extends RefCounted

enum Mode {
	SELF,
	OPPONENT,
	OFF,
}

var mode: Mode = Mode.SELF
var opponent_available: bool = false


func _init(initial_mode: Mode = Mode.SELF, has_opponent: bool = false) -> void:
	opponent_available = has_opponent
	mode = initial_mode
	if mode == Mode.OPPONENT and not opponent_available:
		mode = Mode.SELF


## Cycles mode by `direction` (`+1` = swipe right / next, `-1` = swipe left / prev).
func cycle(direction: int) -> Mode:
	var order: Array[Mode] = _order()
	var idx: int = order.find(mode)
	if idx < 0:
		idx = 0
	var step: int = 1 if direction >= 0 else -1
	var next_idx: int = posmod(idx + step, order.size())
	mode = order[next_idx]
	return mode


func set_opponent_available(available: bool) -> void:
	opponent_available = available
	if not opponent_available and mode == Mode.OPPONENT:
		mode = Mode.SELF


func is_active() -> bool:
	return mode != Mode.OFF


func label_key() -> String:
	match mode:
		Mode.SELF:
			return "FACECAM_YOU"
		Mode.OPPONENT:
			return "FACECAM_OPPONENT"
		_:
			return "FACECAM_OFF"


## Player slot shown by the widget (`0` = local, `1` = opponent, `-1` = off).
func player_slot() -> int:
	match mode:
		Mode.SELF:
			return 0
		Mode.OPPONENT:
			return 1
		_:
			return -1


func _order() -> Array[Mode]:
	if opponent_available:
		return [Mode.SELF, Mode.OPPONENT, Mode.OFF]
	return [Mode.SELF, Mode.OFF]
