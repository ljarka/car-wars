## Autoload `FlightLog`: owns the `FlightRecorder` ring (docs/debug-protocol.md §3) and feeds it
## from `Authority.sim_event` (+ stale-event drops as `[NET]`), engine errors/warnings (`[ERR]`,
## via an engine `Logger`) and the input controller's gestures (`[INP]`, `attach_input`).
## Timestamps: RealClock ms + physics tick. Read by the `DBG` overlay / `COPY FOR AI` (T-006b).
## Public: `recorder: FlightRecorder`, `note(category, text)`, `attach_input(controller)`.
extends Node


## Engine logger forwarding errors and warnings to the ring (may run on any thread).
class ErrorHook:
	extends Logger
	var target: FlightRecorder

	func _init(recorder: FlightRecorder) -> void:
		target = recorder

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind: String = "warning" if error_type == ERROR_TYPE_WARNING else "error"
		var text: String = rationale if rationale != "" else code
		target.record(FlightRecorder.Category.ERR, "%s %s (%s:%d %s)" % [kind, text,
			file.get_file(), line, function], int(RealClock.now_ms()), Engine.get_physics_frames())

	func _log_message(_message: String, _error: bool) -> void:
		pass


var recorder: FlightRecorder = FlightRecorder.new()
var _error_hook: ErrorHook


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Authority.sim_event.connect(_on_sim_event)
	Authority.stale_event_dropped.connect(_on_stale_event)
	_error_hook = ErrorHook.new(recorder)
	OS.add_logger(_error_hook)


func _exit_tree() -> void:
	if _error_hook != null:
		OS.remove_logger(_error_hook)
		_error_hook = null


func note(category: FlightRecorder.Category, text: String) -> void:
	recorder.record(category, text, int(RealClock.now_ms()), Engine.get_physics_frames())


## Records `[INP]` lines for a `PlayerInputController`'s `gesture_recognized(kind)` signal.
func attach_input(controller: Node) -> void:
	var on_gesture: Callable = _on_gesture
	if controller.has_signal(&"gesture_recognized") \
			and not controller.is_connected(&"gesture_recognized", on_gesture):
		controller.connect(&"gesture_recognized", on_gesture)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"weapon_fired" and WeaponRegistry.is_hitscan(int(data.get("weapon_id", 0))):
		return  # rapid-fire MG/Auto-Cannon shots would flood the 150-entry ring in <7 s
	recorder.record_sim_event(kind, data, int(RealClock.now_ms()), Engine.get_physics_frames())


func _on_stale_event(envelope: Dictionary) -> void:
	note(FlightRecorder.Category.NET, "stale_event_drop kind=%s seq=%d match=%s" % [envelope["kind"],
		envelope["event_seq"], envelope["match_id"]])


func _on_gesture(kind: StringName) -> void:
	note(FlightRecorder.Category.INP, "gesture %s" % kind)
