## Autoload `Tuning` (ADR 0009): wraps the project TuningConfig (defaults + sanitized device
## overrides), emits `tuning_changed(key, value)` on every effective change and saves overrides
## debounced on RealClock. Gameplay code reads numbers only through here (zero magic numbers).
## Public: `config`, signal `tuning_changed(key, value)`, signal `sandbox_actions_changed`,
## `get_value/get_float/get_int/get_bool(key)`, `set_value(key, v) -> bool`,
## `import_patch_json(text) -> PackedStringArray`, `export_diff_json()`, `reset_tab(cat)`,
## `reset_all()`, `begin_session(host_diff) -> PackedStringArray`, `end_session()`,
## `register_sandbox_action(id, label_key, callable)`, `unregister_sandbox_action(id)`,
## `sandbox_actions() -> Dictionary` (id -> {label_key, callable}), `save_now()`.
extends Node

signal tuning_changed(key: String, value: Variant)
signal sandbox_actions_changed

const SCHEMA_PATH: String = "res://config/tuning_schema.json"
const DEFAULTS_PATH: String = "res://config/default_tuning.json"
const OVERRIDES_PATH: String = "user://tuning_overrides.json"
## Real-time debounce for writing the overrides file (not a gameplay number).
const SAVE_DEBOUNCE_MS: float = 500.0

var config: TuningConfig
var _save_due_ms: float = -1.0
var _sandbox_actions: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	config = TuningConfig.from_files(SCHEMA_PATH, DEFAULTS_PATH)
	for problem: String in config.validate():
		push_error("tuning schema/defaults: %s" % problem)
	if FileAccess.file_exists(OVERRIDES_PATH):
		config.load_overrides_json(FileAccess.get_file_as_string(OVERRIDES_PATH))
		for problem: String in config.last_errors:
			printerr("[ERR] tuning ", problem)
		if not config.last_errors.is_empty():
			_schedule_save()


func _process(_delta: float) -> void:
	if _save_due_ms >= 0.0 and RealClock.now_ms() >= _save_due_ms:
		save_now()


func get_value(key: String) -> Variant:
	return config.get_value(key)


func get_float(key: String) -> float:
	return config.get_float(key)


func get_int(key: String) -> int:
	return config.get_int(key)


func get_bool(key: String) -> bool:
	return config.get_bool(key)


func set_value(key: String, value: Variant) -> bool:
	var mutation: Callable = func() -> bool: return config.set_value(key, value)
	return _apply(mutation)


func import_patch_json(text: String) -> PackedStringArray:
	var result: Dictionary = {"problems": PackedStringArray()}
	var mutation: Callable = func() -> bool:
		result["problems"] = config.import_patch_json(text)
		return (result["problems"] as PackedStringArray).is_empty()
	_apply(mutation)
	return result["problems"]


func export_diff_json() -> String:
	return config.export_diff_json()


func reset_tab(category: String) -> void:
	var mutation: Callable = func() -> bool:
		config.reset_tab(category)
		return true
	_apply(mutation)


func reset_all() -> void:
	var mutation: Callable = func() -> bool:
		config.reset_all()
		return true
	_apply(mutation)


## 2P Guest: session `sim` config = defaults + Host diff (nothing saved).
func begin_session(host_diff: Dictionary) -> PackedStringArray:
	var result: Dictionary = {"problems": PackedStringArray()}
	var mutation: Callable = func() -> bool:
		result["problems"] = config.session_config(host_diff)
		return (result["problems"] as PackedStringArray).is_empty()
	_apply(mutation, false)
	return result["problems"]


func end_session() -> void:
	var mutation: Callable = func() -> bool:
		config.restore_local_overrides()
		return true
	_apply(mutation, false)


## Solo sandbox bar buttons (T-007b), added by features as they land (T-010, T-013).
func register_sandbox_action(id: String, label_key: String, callable: Callable) -> void:
	_sandbox_actions[id] = {"label_key": label_key, "callable": callable}
	sandbox_actions_changed.emit()


func unregister_sandbox_action(id: String) -> void:
	if _sandbox_actions.erase(id):
		sandbox_actions_changed.emit()


func sandbox_actions() -> Dictionary:
	return _sandbox_actions.duplicate()


func save_now() -> void:
	_save_due_ms = -1.0
	var file: FileAccess = FileAccess.open(OVERRIDES_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Tuning: cannot write %s" % OVERRIDES_PATH)
		return
	file.store_string(config.overrides_json())
	file.close()


## Runs a mutation, then emits tuning_changed for every key whose effective value changed and
## (unless `save` is false) schedules a debounced save. Returns the mutation's result.
func _apply(mutation: Callable, save: bool = true) -> bool:
	var before: Dictionary = _effective()
	var ok: bool = mutation.call()
	var after: Dictionary = _effective()
	for key: String in config.schema.keys():
		if before[key] != after[key]:
			tuning_changed.emit(key, after[key])
	if ok and save:
		_schedule_save()
	return ok


func _effective() -> Dictionary:
	var out: Dictionary = {}
	for key: String in config.schema.keys():
		out[key] = config.get_value(key)
	return out


func _schedule_save() -> void:
	_save_due_ms = RealClock.now_ms() + SAVE_DEBOUNCE_MS
