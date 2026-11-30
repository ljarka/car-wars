## HapticsDirector: priority guard on real time, strength scaling, master off.
extends TestCase

var _calls: Array[PackedInt32Array] = []
var _director: Node
var _old_sink: Callable


func before_each() -> void:
	_calls.clear()
	_director = get_node("/root/HapticsDirector")
	_old_sink = _director.get("sink")
	_director.set("sink", func(_t: PackedInt32Array, amps: PackedInt32Array) -> void: _calls.append(amps))


func after_each() -> void:
	_director.set("sink", _old_sink)
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("reset_all")
	tuning.call("save_now")
	await await_process_frames(30)


func test_priority_guard() -> void:
	assert_true(_director.call("play", &"ram_thud") as bool, "ram plays")
	assert_false(_director.call("play", &"gear_tick") as bool, "weaker tick blocked while ram runs")
	assert_true(_director.call("play", &"ram_thud") as bool, "equal priority may restart")
	await await_process_frames(12)  # 200 ms real time > 140 ms ram
	assert_true(_director.call("play", &"gear_tick") as bool, "tick plays after the ram ended")
	assert_eq(_calls.size(), 3, "three waveforms sent")


func test_strength_scaling_and_master_off() -> void:
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("set_value", "haptics.master_strength", 0.5)
	_director.call("play", &"ram_thud")
	assert_eq(_calls[0], PackedInt32Array([0, 128, 50]), "255 * 1.0 * 0.5 -> 128")
	await await_process_frames(12)
	tuning.call("set_value", "haptics.gesture_tick_strength", 0.0)
	assert_false(_director.call("play", &"gear_tick") as bool, "category strength 0 -> silent")
	tuning.call("set_value", "haptics.master_strength", 0.0)
	assert_false(_director.call("play", &"ram_thud") as bool, "master off -> silent")
	assert_eq(_calls.size(), 1, "only the first call reached the sink")
