## Host jitter queue for Guest inputs (specs/networking.md §3.3, ADR 0012).
## Pure `RefCounted`: buffers batched Guest inputs, consumes exactly one per physics tick, ignores
## duplicates (`seq <= last_applied_seq`), drops oldest when depth > `max_depth` (default 4),
## repeats last input on starvation and falls back to neutral after `starved_neutral_ticks`
## (default 12). One-shot counters (`boost_counter`, `special_counter`) trigger exactly once per
## u8 increment.
## Public: `push_batch(newest_seq, inputs)`, `pop_tick() -> TickResult`, `depth()`,
## `last_applied_seq`, `starved_ticks`, `dropped_overflow`, `reset()`.
class_name HostInputQueue
extends RefCounted


class TickResult:
	extends RefCounted
	var input: PlayerInput = PlayerInput.new()
	var applied_seq: int = 0
	var starved: bool = false
	var starved_neutral: bool = false
	var boost_presses: int = 0
	var special_presses: int = 0


var target_depth: int = 2
var max_depth: int = 4
var starved_neutral_ticks: int = 12
var last_applied_seq: int = 0
var starved_ticks: int = 0
var dropped_overflow: int = 0
var on_log: Callable = Callable()

var _queue: Dictionary = {}  # seq: int -> PlayerInput
var _last_input: PlayerInput = PlayerInput.new()
var _last_boost_counter: int = 0
var _last_special_counter: int = 0
var _has_applied_any: bool = false
var _primed: bool = false


func _init(p_target_depth: int = 2, p_max_depth: int = 4, p_starved_neutral: int = 12) -> void:
	target_depth = maxi(1, p_target_depth)
	max_depth = maxi(target_depth, p_max_depth)
	starved_neutral_ticks = maxi(1, p_starved_neutral)


func depth() -> int:
	return _queue.size()


func reset() -> void:
	_queue.clear()
	_last_input = PlayerInput.new()
	last_applied_seq = 0
	starved_ticks = 0
	dropped_overflow = 0
	_last_boost_counter = 0
	_last_special_counter = 0
	_has_applied_any = false
	_primed = false


## Inserts batched inputs covering `newest_seq - inputs.size() + 1 .. newest_seq`.
## Returns how many new (non-duplicate) entries were accepted.
func push_batch(newest_seq: int, inputs: Array[PlayerInput]) -> int:
	var n: int = inputs.size()
	if n == 0 or newest_seq <= 0:
		return 0
	var added: int = 0
	var first_seq: int = newest_seq - n + 1
	for i: int in n:
		var seq: int = first_seq + i
		if seq <= 0 or seq <= last_applied_seq or _queue.has(seq):
			continue
		_queue[seq] = inputs[i].copy()
		added += 1
	if not _primed and _queue.size() >= target_depth:
		_primed = true
	while _queue.size() > max_depth:
		var oldest: int = _lowest_seq()
		_queue.erase(oldest)
		last_applied_seq = maxi(last_applied_seq, oldest)
		dropped_overflow += 1
	return added


## Consumes exactly one input for the current physics tick.
func pop_tick() -> TickResult:
	var res: TickResult = TickResult.new()
	if _queue.is_empty():
		res.starved = true
		starved_ticks += 1
		if starved_ticks >= starved_neutral_ticks:
			res.starved_neutral = true
			res.input = _neutral_input()
			_log("input_starved_neutral", {"ticks": starved_ticks})
		else:
			res.input = _last_input.copy()
			_log("input_starved", {"ticks": starved_ticks})
		res.applied_seq = last_applied_seq
		return res
	var seq: int = _lowest_seq()
	var inp: PlayerInput = _queue[seq]
	_queue.erase(seq)
	starved_ticks = 0
	last_applied_seq = seq
	res.applied_seq = seq
	res.input = inp.copy()
	if _has_applied_any:
		res.boost_presses = _u8_delta(inp.boost_counter, _last_boost_counter)
		res.special_presses = _u8_delta(inp.special_counter, _last_special_counter)
	else:
		res.boost_presses = _u8_delta(inp.boost_counter, 0)
		res.special_presses = _u8_delta(inp.special_counter, 0)
		_has_applied_any = true
	_last_boost_counter = inp.boost_counter & 0xFF
	_last_special_counter = inp.special_counter & 0xFF
	_last_input = inp.copy()
	return res


func _lowest_seq() -> int:
	var lowest: int = 0x7FFFFFFF
	for k: Variant in _queue:
		var seq: int = int(k)
		if seq < lowest:
			lowest = seq
	return lowest


func _neutral_input() -> PlayerInput:
	var n: PlayerInput = PlayerInput.new()
	n.steer = 0.0
	n.throttle_state = 0
	n.fire_held = false
	n.boost_counter = _last_boost_counter
	n.special_counter = _last_special_counter
	return n


static func _u8_delta(current: int, previous: int) -> int:
	var diff: int = (current - previous) & 0xFF
	return diff if diff < 128 else 0


func _log(tag: String, data: Dictionary) -> void:
	if on_log.is_valid():
		on_log.call(tag, data)
