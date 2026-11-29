## AndroidBridge desktop/headless no-op path (T-002): every call is safe and returns neutral values.
extends TestCase


func test_autoload_registered() -> void:
	assert_true(get_node_or_null("/root/AndroidBridge") != null, "AndroidBridge autoload exists")


func test_noop_on_desktop() -> void:
	var bridge: Node = get_node("/root/AndroidBridge")
	assert_false(bridge.call("is_available") as bool, "no plugin on desktop")
	assert_eq(bridge.call("plugin_version"), "", "version")
	assert_false(bridge.call("has_vibrator") as bool, "vibrator")
	assert_false(bridge.call("vibrate_waveform", PackedInt32Array([0, 40]),
			PackedInt32Array([0, 200]), -1) as bool, "vibrate")
	bridge.call("cancel_vibration")
	assert_false(bridge.call("acquire_multicast_lock") as bool, "multicast lock")
	bridge.call("release_multicast_lock")
	assert_eq(bridge.call("display_rotation"), -1, "rotation")
	var dir: String = bridge.call("external_files_dir")
	assert_true(dir != "" and DirAccess.dir_exists_absolute(dir), "files dir exists: %s" % dir)
