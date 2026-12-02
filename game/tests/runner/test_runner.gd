## Scene-based test runner (ADR 0006). Start:
##   godot --headless --path game --fixed-fps 60 res://tests/runner/test_runner.tscn -- --unit
## Args: `--unit` `--sim` `--net-real` `--smoke` (tiers; default `--unit`), `--skip-load` (skip
## the load-all check), `--filter=<substr>` (test file path filter).
## In every tier but `--net-real` (all run with `--fixed-fps`) RealClock runs virtually (+1000/60 ms per frame) so real-time timers advance
## deterministically (specs/game-design.md §3); the `--net-real` tier keeps the wall clock.
## Prints `[PASS]`/`[FAIL]` lines and a final `CARWARS_RUNNER_DONE failures=N` line (verify.sh
## requires it) and exits with `get_tree().quit(1 if failures else 0)`.
extends Node

const TIER_DIRS: Dictionary = {
	"--unit": "res://tests/unit/",
	"--sim": "res://tests/sim/",
	"--net-real": "res://tests/net_real/",
	"--smoke": "res://tests/smoke/",
}
## Hard wall-clock cap per test method, independent of the frame budget.
const WALL_LIMIT_MS: int = 60000

var _counter: ErrorCounter = ErrorCounter.new()
var _failures: int = 0
var _passes: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.add_logger(_counter)
	TestLog.counter = _counter
	LoadChecker.counter = _counter
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var tiers: PackedStringArray = PackedStringArray()
	var filter: String = ""
	for arg: String in args:
		if TIER_DIRS.has(arg):
			tiers.append(arg)
		elif arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")
		elif arg != "--skip-load":
			_report_fail("runner", "unknown argument %s" % arg)
	if tiers.is_empty():
		tiers.append("--unit")
	# verify.sh runs every tier with --fixed-fps except --net-real (wall clock, real sockets).
	RealClock.set_virtual(not tiers.has("--net-real"))
	await get_tree().process_frame
	if not args.has("--skip-load"):
		for problem: String in LoadChecker.run_all():
			_report_fail("load", problem)
	for tier: String in tiers:
		var dir: String = TIER_DIRS[tier]
		for path: String in LoadChecker.find_files(PackedStringArray(["gd"]), dir):
			if path.get_file().begins_with("test_") and (filter == "" or path.contains(filter)):
				await _run_file(path)
	print("TESTS: %d passed, %d failed" % [_passes, _failures])
	print("CARWARS_RUNNER_DONE failures=%d" % _failures)
	OS.remove_logger(_counter)
	get_tree().quit(1 if _failures > 0 else 0)


func _process(_delta: float) -> void:
	RealClock.step_virtual_frame()


func _run_file(path: String) -> void:
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate():
		_report_fail(path, "cannot load test script")
		return
	var test: TestCase = script.new() as TestCase
	if test == null:
		_report_fail(path, "does not extend TestCase")
		return
	test.name = path.get_file().get_basename()
	add_child(test)
	var methods: PackedStringArray = PackedStringArray()
	for info: Dictionary in script.get_script_method_list():
		var method: String = info["name"]
		if method.begins_with("test_") and not methods.has(method):
			methods.append(method)
	if methods.is_empty():
		_report_fail(path, "no test_* methods")
	for method: String in methods:
		await _run_method(test, path, method)
	test.queue_free()
	await get_tree().process_frame


func _run_method(test: TestCase, path: String, method: String) -> void:
	var id: String = "%s::%s" % [path.trim_prefix("res://"), method]
	test.failures = PackedStringArray()
	var errors_before: int = _counter.unexpected()
	var state: Dictionary = {"done": false}
	await _invoke(test, "before_each", {"done": false})
	_invoke(test, method, state)
	var frames: int = 0
	var started: int = Time.get_ticks_msec()
	while not state["done"]:
		await get_tree().process_frame
		frames += 1
		if frames > test.tick_budget or Time.get_ticks_msec() - started > WALL_LIMIT_MS:
			_reset_engine_state()
			_report_fail(id, "exceeded tick budget (%d frames); aborting run" % test.tick_budget)
			print("CARWARS_RUNNER_DONE failures=%d" % _failures)
			get_tree().quit(1)
			return
	await _invoke(test, "after_each", {"done": false})  # hooks may be coroutines
	_reset_engine_state()
	var problems: PackedStringArray = test.failures
	problems.append_array(TestLog.take_failures())
	var unexpected: int = _counter.unexpected() - errors_before
	if unexpected > 0:
		problems.append("%d unexpected engine error(s)" % unexpected)
	if problems.is_empty():
		_passes += 1
		print("[PASS] %s (%d frames)" % [id, frames])
	else:
		for problem: String in problems:
			_report_fail(id, problem)


func _invoke(test: TestCase, method: String, state: Dictionary) -> void:
	await test.call(method)
	state["done"] = true


func _reset_engine_state() -> void:
	SlowMoDirector.cancel(&"test_reset")
	Engine.time_scale = 1.0
	get_tree().paused = false


func _report_fail(id: String, message: String) -> void:
	_failures += 1
	print("[FAIL] %s: %s" % [id, message])
