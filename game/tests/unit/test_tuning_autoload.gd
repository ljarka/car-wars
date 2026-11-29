## Tuning autoload: tuning_changed emission, debounced save on RealClock, session, sandbox actions.
extends TestCase

var _changes: Array[String] = []


func _on_changed(key: String, _value: Variant) -> void:
	_changes.append(key)


func before_each() -> void:
	_changes.clear()


func after_each() -> void:
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("end_session")
	tuning.call("reset_all")
	tuning.call("save_now")


func test_set_emits_and_saves_debounced() -> void:
	var tuning: Node = get_node("/root/Tuning")
	tuning.connect("tuning_changed", _on_changed)
	assert_true(tuning.call("set_value", "driving.boost_cost", 35.0) as bool, "set")
	assert_eq(_changes, ["driving.boost_cost"] as Array[String], "one change event")
	assert_false(tuning.call("set_value", "driving.boost_cost", 35.0) as bool and _changes.size() > 1,
			"same value emits nothing new")
	await await_process_frames(40)  # > 500 ms of virtual real time
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://tuning_overrides.json"))
	assert_eq(saved, {"driving.boost_cost": 35.0}, "overrides file written after debounce")
	tuning.disconnect("tuning_changed", _on_changed)


func test_session_emits_for_changed_sim_keys() -> void:
	var tuning: Node = get_node("/root/Tuning")
	tuning.connect("tuning_changed", _on_changed)
	var problems: PackedStringArray = tuning.call("begin_session", {"driving.boost_cost": 30.0})
	assert_eq(problems, PackedStringArray(), "session accepted")
	assert_eq(tuning.call("get_float", "driving.boost_cost"), 30.0, "host value active")
	assert_eq(_changes, ["driving.boost_cost"] as Array[String], "change emitted")
	tuning.call("end_session")
	assert_eq(tuning.call("get_float", "driving.boost_cost"), 40.0, "default back after session")
	tuning.disconnect("tuning_changed", _on_changed)


func test_sandbox_actions_registry() -> void:
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("register_sandbox_action", "test_action", "BOOT_TITLE", func() -> void: pass)
	var actions: Dictionary = tuning.call("sandbox_actions")
	assert_true(actions.has("test_action"), "registered")
	tuning.call("unregister_sandbox_action", "test_action")
	assert_false((tuning.call("sandbox_actions") as Dictionary).has("test_action"), "unregistered")
