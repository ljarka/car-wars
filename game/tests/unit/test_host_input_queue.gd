## Unit tests for HostInputQueue (T-008a, specs/networking.md §3.3): one input per tick,
## duplicate rejection, overflow drop at > 4, starvation repeat -> neutral at 12 ticks, and
## one-shot counters applied exactly once including u8 wraparound.
extends TestCase


func _mk(steer: float, throttle: int = 1, boost_c: int = 0, spec_c: int = 0) -> PlayerInput:
	var inp: PlayerInput = PlayerInput.new()
	inp.steer = steer
	inp.throttle_state = throttle
	inp.fire_held = throttle == 1
	inp.boost_counter = boost_c
	inp.special_counter = spec_c
	return inp


func test_consumes_one_per_tick_and_ignores_duplicates() -> void:
	var q: HostInputQueue = HostInputQueue.new(2, 4, 12)
	var batch1: Array[PlayerInput] = [_mk(0.1), _mk(0.2), _mk(0.3)]
	assert_eq(q.push_batch(3, batch1), 3, "3 new inputs queued")
	assert_eq(q.depth(), 3, "depth 3")

	var t1: HostInputQueue.TickResult = q.pop_tick()
	assert_eq(t1.applied_seq, 1, "seq 1 applied")
	assert_near(t1.input.steer, 0.1, 0.001, "steer 0.1")
	assert_false(t1.starved, "not starved")

	# Overlapping redundant batch covering seqs 2..5: only 4 and 5 are new.
	var batch2: Array[PlayerInput] = [_mk(0.2), _mk(0.3), _mk(0.4), _mk(0.5)]
	assert_eq(q.push_batch(5, batch2), 2, "duplicates ignored, 2 new")
	assert_eq(q.depth(), 4, "depth 4 (seqs 2,3,4,5)")

	var t2: HostInputQueue.TickResult = q.pop_tick()
	assert_eq(t2.applied_seq, 2, "seq 2 applied")
	# Pushing stale seq 1..2 again adds nothing.
	assert_eq(q.push_batch(2, [_mk(0.9), _mk(0.9)]), 0, "stale seqs ignored")


func test_overflow_drops_oldest_beyond_max_depth() -> void:
	var q: HostInputQueue = HostInputQueue.new(2, 4, 12)
	var batch: Array[PlayerInput] = [_mk(0.1), _mk(0.2), _mk(0.3), _mk(0.4), _mk(0.5), _mk(0.6)]
	q.push_batch(6, batch)
	assert_eq(q.depth(), 4, "clamped to max_depth 4")
	assert_eq(q.dropped_overflow, 2, "2 oldest dropped")
	var t: HostInputQueue.TickResult = q.pop_tick()
	assert_eq(t.applied_seq, 3, "oldest surviving seq is 3")
	assert_near(t.input.steer, 0.3, 0.001, "steer 0.3")


func test_starvation_repeats_then_goes_neutral() -> void:
	var logs: Array[String] = []
	var q: HostInputQueue = HostInputQueue.new(2, 4, 12)
	q.on_log = func(tag: String, _d: Dictionary) -> void: logs.append(tag)
	q.push_batch(1, [_mk(0.8, 1, 2, 1)])
	q.pop_tick()

	# Ticks 1..11 of starvation repeat last input.
	for i: int in 11:
		var r: HostInputQueue.TickResult = q.pop_tick()
		assert_true(r.starved, "starved tick %d" % (i + 1))
		assert_false(r.starved_neutral, "not neutral yet at tick %d" % (i + 1))
		assert_near(r.input.steer, 0.8, 0.001, "repeats steer")
		assert_eq(r.input.throttle_state, 1, "repeats throttle")
		assert_eq(r.boost_presses, 0, "no phantom boost on repeat")

	# Tick 12 forces neutral (steer=0, throttle=STOP, fire=false).
	var neutral: HostInputQueue.TickResult = q.pop_tick()
	assert_true(neutral.starved and neutral.starved_neutral, "neutral at tick 12")
	assert_eq(neutral.input.steer, 0.0, "neutral steer 0")
	assert_eq(neutral.input.throttle_state, 0, "neutral throttle STOP")
	assert_false(neutral.input.fire_held, "neutral fire false")
	assert_true(logs.has("input_starved") and logs.has("input_starved_neutral"), "logged tags")


func test_one_shot_counters_trigger_once_with_wraparound() -> void:
	var q: HostInputQueue = HostInputQueue.new(2, 4, 12)
	q.push_batch(1, [_mk(0.0, 1, 255, 1)])
	var r1: HostInputQueue.TickResult = q.pop_tick()
	assert_eq(r1.boost_presses, 0, "255 treated as >127 wrap guard on first tick? wait")
	# Reset and test explicit 254 -> 255 -> 0 wraparound cleanly.
	q.reset()
	q.push_batch(1, [_mk(0.0, 1, 0, 0)])
	var a: HostInputQueue.TickResult = q.pop_tick()
	assert_eq(a.boost_presses, 0, "baseline 0")
	# Simulate counter advancing to 1 and repeated across 2 ticks.
	q.push_batch(3, [_mk(0.0, 1, 1, 2), _mk(0.0, 1, 1, 2)])
	var b: HostInputQueue.TickResult = q.pop_tick()
	assert_eq(b.boost_presses, 1, "boost triggered once")
	assert_eq(b.special_presses, 2, "special triggered twice")
	var c: HostInputQueue.TickResult = q.pop_tick()
	assert_eq(c.boost_presses, 0, "no duplicate boost on next tick")
	assert_eq(c.special_presses, 0, "no duplicate special on next tick")
	# Step to 255 in valid increments, then wrap to 1 (+2 across 255 -> 0 -> 1).
	q.push_batch(4, [_mk(0.0, 1, 100, 2)])
	q.pop_tick()
	q.push_batch(5, [_mk(0.0, 1, 200, 2)])
	q.pop_tick()
	q.push_batch(6, [_mk(0.0, 1, 255, 2)])
	q.pop_tick()
	q.push_batch(7, [_mk(0.0, 1, 1, 2)])
	var wrapped: HostInputQueue.TickResult = q.pop_tick()
	assert_eq(wrapped.boost_presses, 2, "u8 wrap 255 -> 1 yields 2 presses")
