## DebugOverlay: F3 / 3-finger toggles, report rotation keeps 20, snippet has canonical IDs.
extends TestCase

const TEST_DIR: String = "user://test_bug_reports"
const EXPORTS: int = 25

var _overlay: CanvasLayer


func before_each() -> void:
	_overlay = get_node("/root/DebugOverlay")
	_overlay.visible = false
	_overlay.set("report_dir_override", TEST_DIR)
	_clean()


func after_each() -> void:
	_overlay.visible = false
	_overlay.set("report_dir_override", "")
	_overlay.set("extra_snapshot", Callable())
	_clean()
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("reset_all")
	tuning.call("save_now")


func test_f3_toggles() -> void:
	var press: InputEventAction = InputEventAction.new()
	press.action = &"toggle_debug"
	press.pressed = true
	_overlay.call("handle_input", press)
	assert_true(_overlay.visible, "F3 shows the overlay")
	_overlay.call("handle_input", press)
	assert_false(_overlay.visible, "F3 hides it again")


func test_three_finger_tap_needs_debug_gestures() -> void:
	var tuning: Node = get_node("/root/Tuning")
	tuning.call("set_value", "controls.debug_gestures", false)
	_tap_three()
	assert_false(_overlay.visible, "gesture ignored while controls.debug_gestures is off")
	tuning.call("set_value", "controls.debug_gestures", true)
	_tap_three()
	assert_true(_overlay.visible, "3-finger tap toggles when enabled")


func test_report_rotation_keeps_newest_20() -> void:
	var first: Dictionary = {}
	var last: Dictionary = {}
	for i: int in EXPORTS:
		last = _overlay.call("export_report")
		if i == 0:
			first = last
	var md: int = 0
	for f: String in DirAccess.get_files_at(TEST_DIR):
		if f.ends_with(".md"):
			md += 1
	assert_eq(md, 20, "newest 20 reports kept")
	assert_false(FileAccess.file_exists(first["md_path"]), "oldest report deleted")
	assert_true(FileAccess.file_exists(last["md_path"]), "newest report kept")
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		assert_eq(DisplayServer.clipboard_get(), last["markdown"], "snippet copied to the clipboard")


func test_snippet_contains_canonical_ids() -> void:
	_overlay.set("extra_snapshot", func() -> Dictionary: return {"arena": "arena:sandbox",
		"players": [{"label": "P1", "veh": "veh:prototype", "details": "`hp=100/100`"}]})
	_overlay.set("category", "Weapon/Special")
	get_node("/root/Authority").call("emit", &"boost_denied", {"player_slot": 1})
	var md: String = _overlay.call("build_markdown")
	for needle: String in ["### Car Wars Diagnostic Report", "/ `arena:sandbox`",
			"**Category:** `Weapon/Special`", "- **P1 (`veh:prototype`):**", "[WPN] boost_denied",
			"`ui:", "**Mode:** `SOLO`", "`controller=none`"]:
		assert_true(md.contains(needle), "snippet contains %s\n%s" % [needle, md])


func _tap_three() -> void:
	for i: int in 3:
		var down: InputEventScreenTouch = InputEventScreenTouch.new()
		down.index = i
		down.pressed = true
		_overlay.call("handle_input", down)
	for i: int in 3:
		var up: InputEventScreenTouch = InputEventScreenTouch.new()
		up.index = i
		_overlay.call("handle_input", up)


func _clean() -> void:
	if not DirAccess.dir_exists_absolute(TEST_DIR):
		return
	for f: String in DirAccess.get_files_at(TEST_DIR):
		DirAccess.remove_absolute(TEST_DIR + "/" + f)
	DirAccess.remove_absolute(TEST_DIR)
