## Expected-error markers for tests that provoke engine errors on purpose (ADR 0006 item 3).
## `expect_errors_begin()` / `expect_errors_end(n)` print marker lines to stderr (verify.sh ignores
## error lines between them) and count the errors in-process; a count different from `n` is a
## test failure collected by the runner via `take_failures()`.
class_name TestLog
extends RefCounted

const BEGIN_MARKER: String = "@@CARWARS_EXPECT_ERRORS_BEGIN@@"
const END_MARKER: String = "@@CARWARS_EXPECT_ERRORS_END@@"

static var counter: ErrorCounter = null
static var _failures: PackedStringArray = PackedStringArray()
static var _open: bool = false


static func expect_errors_begin() -> void:
	if _open:
		_failures.append("expect_errors_begin() called twice without end")
	_open = true
	if counter != null:
		counter.begin_window()
	printerr(BEGIN_MARKER)


## Returns true when exactly `expected` errors were reported since `expect_errors_begin()`.
static func expect_errors_end(expected: int) -> bool:
	printerr(END_MARKER)
	if not _open:
		_failures.append("expect_errors_end() without begin")
		return false
	_open = false
	var got: int = counter.end_window() if counter != null else expected
	if got != expected:
		_failures.append("expected %d engine error(s), got %d" % [expected, got])
		return false
	return true


## Runner hook: returns and clears the collected failures (also closes a dangling window).
static func take_failures() -> PackedStringArray:
	if _open:
		expect_errors_end(-1)
	var out: PackedStringArray = _failures
	_failures = PackedStringArray()
	return out
