## TuningPanel (T-007b): rows match the schema, an edit shows up as exactly one diff key, paste is
## all-or-nothing and quantizes, RESET ALL clears, sandbox bar follows registrations, `sim` rows
## are read-only in a 2P session.
extends TestCase

const KEY: String = "camera.distance_m"
const SIM_KEY: String = "driving.lateral_grip"

var _panel: CanvasLayer
var _tuning: Node


func before_each() -> void:
	_panel = get_node("/root/TuningPanel")
	_tuning = get_node("/root/Tuning")
	_tuning.call("reset_all")
	_panel.call("open")


func after_each() -> void:
	_panel.call("close")
	if Tuning.config.in_session():
		_tuning.call("end_session")
	_tuning.call("unregister_sandbox_action", "test_action")
	_tuning.call("reset_all")
	_tuning.call("save_now")


func test_rows_match_schema_and_tabs_are_translated() -> void:
	var keys: PackedStringArray = Tuning.config.schema.keys()
	assert_eq(_panel.call("row_count"), keys.size(), "one row per schema key (debug build)")
	for key: String in keys:
		var tab_key: String = "TUNE_TAB_" + Tuning.config.schema.category_of(key).to_upper()
		assert_true(tr(tab_key) != tab_key, "%s has a translation" % tab_key)


func test_edit_shows_exactly_that_key_in_the_diff() -> void:
	var r: Control = _panel.call("row", KEY)
	(r.get_node("Plus") as Button).pressed.emit()
	var patch: Dictionary = JSON.parse_string(_panel.call("copy_diff_json"))
	assert_eq(int(patch["car_wars_tuning_patch"]), 1, "envelope marker")
	assert_eq(patch["sim_schema_hash"], Tuning.config.sim_schema_hash(), "schema hash")
	var changes: Dictionary = patch["changes"]
	assert_eq(changes.keys(), [KEY], "only the edited key")
	var step: float = float(Tuning.config.schema.entry(KEY)["step"])
	assert_near(float(changes[KEY]), float(Tuning.config.default_value(KEY)) + step, 1e-9, "one step")
	assert_eq((r.get_node("Modified") as CanvasItem).modulate.a, 1.0, "amber * shown")
	(r.get_node("Reset") as Button).pressed.emit()
	assert_eq(Tuning.config.overrides().size(), 0, "row reset clears it")


func test_paste_rejects_bad_patches_all_or_nothing() -> void:
	var bad: PackedStringArray = _panel.call("paste_json",
		JSON.stringify({"car_wars_tuning_patch": 1, "changes": {KEY: 7.0, "nope.key": 1.0}}))
	assert_eq(bad.size(), 1, "unknown key reported")
	assert_eq(Tuning.config.overrides().size(), 0, "valid key not applied either")
	var range_bad: PackedStringArray = _panel.call("paste_json", JSON.stringify({KEY: 1e6}))
	assert_eq(range_bad.size(), 1, "out of range rejected")
	assert_eq((_panel.call("paste_json", "not json") as PackedStringArray).size(), 1, "garbage")
	assert_eq(Tuning.config.overrides().size(), 0, "still nothing applied")


func test_paste_quantizes_excess_precision() -> void:
	var entry: Dictionary = Tuning.config.schema.entry(SIM_KEY)
	var raw: float = float(entry["min"]) + 3.3333333 * float(entry["step"])
	var ok: PackedStringArray = _panel.call("paste_json",
		JSON.stringify({"car_wars_tuning_patch": 1, "changes": {SIM_KEY: raw}}))
	assert_eq(ok.size(), 0, "patch accepted")
	var expected: float = TuningSchema.quantize(raw, float(entry["min"]), float(entry["step"]))
	assert_eq(Tuning.get_value(SIM_KEY), expected, "quantized to the step")


func test_reset_all_clears() -> void:
	Tuning.set_value(KEY, 8.0)
	Tuning.set_value("controls.tilt_invert", true)
	_panel.get_node("Safe/Drawer/Box/Actions/ResetAll").emit_signal("pressed")
	assert_eq(Tuning.config.overrides().size(), 0, "no overrides left")
	var r: Control = _panel.call("row", KEY)
	assert_eq((r.get_node("Modified") as CanvasItem).modulate.a, 0.0, "row not marked")


func test_sandbox_bar_follows_registrations() -> void:
	var bar: Node = _panel.get_node("Safe/Drawer/Box/SandboxBar/Buttons")
	await await_process_frames(1)
	assert_true((bar.get_node("cycle_weapon") as Button).disabled, "unregistered slot disabled")
	var calls: Array[int] = []
	_tuning.call("register_sandbox_action", "test_action", "TUNE_ACT_REFILL_BOOST",
		func() -> void: calls.append(1))
	await await_process_frames(1)
	assert_false((bar.get_node("test_action") as Button).disabled, "registered action enabled")
	assert_true(_panel.call("press_sandbox", "test_action") as bool, "pressed")
	assert_eq(calls.size(), 1, "callback ran")


func test_sim_rows_read_only_in_2p_session() -> void:
	_tuning.call("begin_session", {})
	_panel.call("open")
	var sim_row: Control = _panel.call("row", SIM_KEY)
	var local_row: Control = _panel.call("row", KEY)
	assert_false((sim_row.get_node("Slider") as Range).editable, "sim slider locked")
	assert_true((sim_row.get_node("Plus") as Button).disabled, "sim + locked")
	assert_true((local_row.get_node("Slider") as Range).editable, "local stays editable")
	assert_false((_panel.get_node("Safe/Drawer/Box/SandboxBar") as Control).visible, "bar hidden")
