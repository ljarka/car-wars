## Base class of every test file (`tests/{unit,sim,net_real,smoke}/test_*.gd`). The runner adds the
## test node to the tree, calls every `test_*` method (coroutines are awaited) and fails a method
## that records a failure, reports an unexpected engine error, or exceeds `tick_budget` frames.
## Public: `tick_budget`, `before_each()`, `after_each()`, `assert_true/false/eq/near()`, `fail()`,
## `await_physics_frames(n)`, `await_process_frames(n)`, `failures`.
class_name TestCase
extends Node

## Max frames one test method may take (each frame = 1/60 s under --fixed-fps 60).
var tick_budget: int = 600
var failures: PackedStringArray = PackedStringArray()


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func fail(message: String) -> void:
	failures.append(message)


func assert_true(condition: bool, message: String = "expected true") -> bool:
	if not condition:
		fail(message)
	return condition


func assert_false(condition: bool, message: String = "expected false") -> bool:
	return assert_true(not condition, message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> bool:
	var ok: bool = typeof(actual) == typeof(expected) and actual == expected
	if not ok:
		fail("%s expected <%s> got <%s>" % [message, str(expected), str(actual)])
	return ok


func assert_near(actual: float, expected: float, tolerance: float, message: String = "") -> bool:
	var ok: bool = absf(actual - expected) <= tolerance
	if not ok:
		fail("%s expected %.9f ± %.9f got %.9f" % [message, expected, tolerance, actual])
	return ok


func await_physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func await_process_frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame
