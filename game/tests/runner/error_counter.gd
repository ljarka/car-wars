## Engine Logger that counts every error the engine reports (push_error, script runtime errors,
## parse errors, shader errors) so the runner can fail a test even when the engine only prints
## the error and keeps running (ADR 0006 item 3). Warnings are counted separately (`warnings()`):
## the scene load check fails on them too (a broken parent path is only a WARNING).
## Public: `total()`, `unexpected()`, `warnings()`, `begin_window()`, `end_window() -> int`.
class_name ErrorCounter
extends Logger

var _mutex: Mutex = Mutex.new()
var _total: int = 0
var _unexpected: int = 0
var _in_window: bool = false
var _window: int = 0
var _warnings: int = 0


func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	_mutex.lock()
	if error_type == ERROR_TYPE_WARNING:
		_warnings += 1
		_mutex.unlock()
		return
	_total += 1
	if _in_window:
		_window += 1
	else:
		_unexpected += 1
	_mutex.unlock()


func _log_message(_message: String, _error: bool) -> void:
	pass


func total() -> int:
	_mutex.lock()
	var value: int = _total
	_mutex.unlock()
	return value


func unexpected() -> int:
	_mutex.lock()
	var value: int = _unexpected
	_mutex.unlock()
	return value


func warnings() -> int:
	_mutex.lock()
	var value: int = _warnings
	_mutex.unlock()
	return value


func begin_window() -> void:
	_mutex.lock()
	_in_window = true
	_window = 0
	_mutex.unlock()


## Closes the expected-error window and returns how many errors it caught.
func end_window() -> int:
	_mutex.lock()
	_in_window = false
	var value: int = _window
	_mutex.unlock()
	return value
