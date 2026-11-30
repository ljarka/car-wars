## FlightRecorder ring wraparound + Markdown snippet; FlightLog and HapticsDirector both react to
## one `Authority.emit`; engine errors land in `[ERR]`.
extends TestCase

const EXTRA: int = 7

var _haptic_calls: Array[PackedInt32Array] = []
var _old_sink: Callable


func before_each() -> void:
	get_node("/root/Authority").call("reset")
	_haptic_calls.clear()
	var haptics: Node = get_node("/root/HapticsDirector")
	_old_sink = haptics.get("sink")
	haptics.set("sink",
		func(_t: PackedInt32Array, amps: PackedInt32Array) -> void: _haptic_calls.append(amps))


func after_each() -> void:
	get_node("/root/HapticsDirector").set("sink", _old_sink)
	get_node("/root/Authority").call("reset")


func test_ring_wraps_and_keeps_newest() -> void:
	var r: FlightRecorder = FlightRecorder.new()
	for i: int in FlightRecorder.CAPACITY + EXTRA:
		r.record(FlightRecorder.Category.PHY, "e%d" % i, i, i)
	assert_eq(r.count(), FlightRecorder.CAPACITY, "count capped")
	assert_eq(r.total_recorded(), FlightRecorder.CAPACITY + EXTRA, "total keeps counting")
	var all: Array[Dictionary] = r.entries()
	assert_eq(all[0]["text"], "e%d" % EXTRA, "oldest surviving entry")
	assert_eq(all[-1]["text"], "e%d" % (FlightRecorder.CAPACITY + EXTRA - 1), "newest last")
	var last3: Array[Dictionary] = r.entries(3)
	assert_eq(last3.size(), 3, "entries(3)")
	assert_eq(last3[2]["text"], all[-1]["text"], "entries(n) ends at the newest")
	r.clear()
	assert_eq(r.entries().size(), 0, "cleared")


func test_markdown_report_with_canonical_ids() -> void:
	var r: FlightRecorder = FlightRecorder.new()
	r.record(FlightRecorder.Category.INP, "SwipeUp -> throttle=DRIVE", 41110, 2466)
	r.record_sim_event(&"hit_confirmed", {"target": 1, "dmg": 30, "hp_after": 60,
		"pos": Vector3(1, 0.5, -2), "source": "wpn:sky_mortar"}, 41845, 2510)
	assert_eq(r.format_line(r.entries()[0]), "[00:41.110] [INP] SwipeUp -> throttle=DRIVE",
		"line format")
	var md: String = r.format_markdown_report("Weapon/Special", {"version": "0.1.0",
		"commit": "a1b2c3d", "package": "io.carwars.game", "screen": "ui:battle",
		"arena": "arena:rooftop_helipad", "mode": "SOLO", "sim_schema_hash": "9b7a12ff",
		"players": [{"label": "P1", "veh": "veh:crusher", "details": "`hp=128/165`"}]})
	assert_true(md.begins_with("### Car Wars Diagnostic Report\n"), "title")
	for needle: String in ["`ui:battle` / `arena:rooftop_helipad`", "**Category:** `Weapon/Special`",
			"- **P1 (`veh:crusher`):** `hp=128/165`", "`sim_schema_hash=9b7a…`",
			"  - `[00:41.845] [WPN] hit_confirmed dmg=30 hp_after=60 pos=(1.0, 0.5, -2.0) " +
			"source=wpn:sky_mortar target=1`", "- **Events (last 20):**", "**Device:** ?"]:
		assert_true(md.contains(needle), "report contains %s\n%s" % [needle, md])


func test_emit_reaches_recorder_and_haptics() -> void:
	var recorder: FlightRecorder = get_node("/root/FlightLog").get("recorder")
	var before: int = recorder.total_recorded()
	var ok: bool = get_node("/root/Authority").call("emit", &"hit_confirmed", {"target": 0,
		"dmg": 20, "hp_after": 80, "pos": Vector3.ZERO, "source": "ram"})
	assert_true(ok, "emitted")
	assert_eq(recorder.total_recorded(), before + 1, "FlightLog recorded it")
	var last: Dictionary = recorder.entries(1)[0]
	assert_eq(last["tag"], "WPN", "category from schema")
	assert_true(str(last["text"]).begins_with("hit_confirmed "), "event text")
	assert_eq(_haptic_calls.size(), 1, "HapticsDirector played the ram thud")
	assert_eq(get_node("/root/HapticsDirector").get("last_effect"), &"ram_thud", "ram effect")


func test_denied_event_for_other_slot_is_silent() -> void:
	await await_process_frames(12)  # let a previous effect's real-time window expire
	get_node("/root/Authority").call("emit", &"boost_denied", {"player_slot": 1})
	assert_eq(_haptic_calls.size(), 0, "opponent's denial does not vibrate this phone")
	get_node("/root/Authority").call("emit", &"boost_denied", {"player_slot": 0})
	assert_eq(_haptic_calls.size(), 1, "own denial blips")


func test_engine_error_lands_in_err() -> void:
	var recorder: FlightRecorder = get_node("/root/FlightLog").get("recorder")
	TestLog.expect_errors_begin()
	push_error("flight recorder probe")
	TestLog.expect_errors_end(1)
	var last: Dictionary = recorder.entries(1)[0]
	assert_eq(last["tag"], "ERR", "error category")
	assert_true(str(last["text"]).contains("flight recorder probe"), "error text recorded")
