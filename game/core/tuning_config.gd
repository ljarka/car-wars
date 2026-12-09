## Data-driven gameplay numbers (ADR 0009): defaults + sanitized device overrides + optional 2P
## session (Guest: defaults + Host `sim` diff). Every value is typed, clamped and quantized.
## Public: `TuningConfig.from_files(schema_path, defaults_path)`, `TuningConfig.new(schema, defaults)`,
## `validate()`, `get_value/get_float/get_int/get_bool(key)`, `set_value(key, v) -> bool`,
## `default_value(key)`, `overrides()`, `load_overrides_json(text)`, `overrides_json()`,
## `export_diff_json()`, `import_patch_json(text) -> PackedStringArray`, `reset_key/reset_tab/reset_all()`,
## `sim_schema_hash()`, `sim_defaults_hash()`, `sim_config_hash()`, `host_sim_diff()`,
## `session_config(host_diff) -> PackedStringArray`, `restore_local_overrides()`, `in_session()`,
## `is_read_only(key)`, `last_errors` (sanitize/import log), `schema` (TuningSchema), `packs`
## (`TuningPackOverlay`, ADR 0023: vehicle-pack physics, read first, outside every hash).
class_name TuningConfig
extends RefCounted

var schema: TuningSchema
var packs: TuningPackOverlay
var last_errors: PackedStringArray = PackedStringArray()
var _defaults: Dictionary = {}
var _overrides: Dictionary = {}
## Non-empty only during a 2P session: the effective `sim` values for this match.
var _session: Dictionary = {}
var _in_session: bool = false
var _raw_defaults: Dictionary = {}


func _init(schema_dict: Dictionary, defaults_dict: Dictionary) -> void:
	schema = TuningSchema.new(schema_dict)
	packs = TuningPackOverlay.new(schema)
	_raw_defaults = defaults_dict.duplicate(true)
	for key: String in schema.keys():
		var value: Variant = schema.coerce(key, defaults_dict.get(key), false)
		if value != null:
			_defaults[key] = value


static func from_files(schema_path: String, defaults_path: String) -> TuningConfig:
	var schema_dict: Variant = JSON.parse_string(FileAccess.get_file_as_string(schema_path))
	var defaults_dict: Variant = JSON.parse_string(FileAccess.get_file_as_string(defaults_path))
	if not (schema_dict is Dictionary and defaults_dict is Dictionary):
		push_error("TuningConfig: cannot parse %s / %s" % [schema_path, defaults_path])
		return TuningConfig.new({}, {})
	return TuningConfig.new(schema_dict, defaults_dict)


## Schema <-> defaults consistency problems (empty = valid).
func validate() -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	for key: String in schema.keys():
		var msg: String = schema.validate_entry(key)
		if msg != "":
			problems.append(msg)
		elif not _raw_defaults.has(key):
			problems.append("%s: no default value" % key)
		elif not _defaults.has(key):
			problems.append("%s: default has wrong type or is out of range" % key)
		elif not _defaults[key] is bool and float(_defaults[key]) != float(_raw_defaults[key]):
			problems.append("%s: default is not on the step grid" % key)
	for key: String in _raw_defaults.keys():
		if not schema.has_key(key):
			problems.append("%s: default without schema entry" % key)
	return problems


func get_value(key: String) -> Variant:
	if packs.has_key(key):
		return packs.value(key)
	if _in_session and schema.scope_of(key) == "sim":
		return _session.get(key, _defaults.get(key))
	return _overrides.get(key, _defaults.get(key))


func get_float(key: String) -> float:
	return float(get_value(key))


func get_int(key: String) -> int:
	return int(get_value(key))


func get_bool(key: String) -> bool:
	return bool(get_value(key))


func default_value(key: String) -> Variant:
	if packs.has_key(key):
		return packs.value(key)
	return _defaults.get(key)


## `sim` keys are read-only during a 2P session (ADR 0009 item 5).
func is_read_only(key: String) -> bool:
	return _in_session and schema.scope_of(key) == "sim"


## Sets a device override (quantized/clamped). Returns false for unknown/invalid/read-only keys.
func set_value(key: String, raw: Variant) -> bool:
	if is_read_only(key):
		return false
	var value: Variant = schema.coerce(key, raw)
	if value == null:
		return false
	if value == _defaults[key]:
		_overrides.erase(key)
	else:
		_overrides[key] = value
	return true


func overrides() -> Dictionary:
	return _overrides.duplicate()


## Replaces overrides from saved JSON, sanitizing: unknown / wrong-type entries dropped, values
## clamped + quantized, entries equal to the default removed. Problems land in `last_errors`.
func load_overrides_json(text: String) -> void:
	last_errors = PackedStringArray()
	_overrides.clear()
	if text.strip_edges() == "":
		return
	var parsed: Variant = _parse(text)
	if not parsed is Dictionary:
		last_errors.append("overrides: not a JSON object, ignored")
		return
	var data: Dictionary = parsed
	for key: String in data.keys():
		var value: Variant = schema.coerce(key, data[key])
		if value == null:
			last_errors.append("overrides: dropped %s" % key)
			continue
		var raw: Variant = data[key]
		if not raw is bool and float(value) != float(raw):
			last_errors.append("overrides: %s adjusted to %s" % [key, str(value)])
		if value != _defaults[key]:
			_overrides[key] = value


## Saved overrides file content (sorted keys, full float precision).
func overrides_json() -> String:
	return _to_json(_overrides)


## `COPY DIFF JSON`: only keys that differ from the defaults.
func export_diff_json() -> String:
	return _to_json(_overrides)


## `PASTE JSON`: all-or-nothing. Any unknown key, wrong type, out-of-range value or read-only
## key rejects the whole patch (returned problems); otherwise every value is applied.
func import_patch_json(text: String) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var parsed: Variant = _parse(text)
	if not parsed is Dictionary:
		problems.append("patch: not a JSON object")
		return problems
	var data: Dictionary = parsed
	var staged: Dictionary = {}
	for key: String in data.keys():
		if not schema.has_key(key):
			problems.append("patch: unknown key %s" % key)
		elif is_read_only(key):
			problems.append("patch: %s is read-only in a 2P session" % key)
		else:
			var value: Variant = schema.coerce(key, data[key], false)
			if value == null:
				problems.append("patch: invalid value for %s" % key)
			else:
				staged[key] = value
	if problems.is_empty():
		for key: String in staged.keys():
			set_value(key, staged[key])
	last_errors = problems
	return problems


func reset_key(key: String) -> void:
	if not is_read_only(key):
		_overrides.erase(key)


## `RESET TAB`: drops the overrides of one category (e.g. "driving").
func reset_tab(category: String) -> void:
	for key: String in _overrides.keys():
		if schema.category_of(key) == category:
			reset_key(key)


func reset_all() -> void:
	for key: String in _overrides.keys():
		reset_key(key)


func sim_schema_hash() -> String:
	return schema.canonical_schema("sim").sha256_text()


func sim_defaults_hash() -> String:
	return schema.canonical_values(_defaults, "sim").sha256_text()


## Hash of the effective `sim` values (Host sends it in match_start; Guest verifies).
func sim_config_hash() -> String:
	var effective: Dictionary = {}
	for key: String in schema.keys():
		effective[key] = get_value(key)
	return schema.canonical_values(effective, "sim").sha256_text()


## Host side: its `sim`-scope overrides (match_start.tuning_diff).
func host_sim_diff() -> Dictionary:
	var diff: Dictionary = {}
	for key: String in _overrides.keys():
		if schema.scope_of(key) == "sim":
			diff[key] = _overrides[key]
	return diff


## Guest side: session `sim` config = defaults + Host diff (own `sim` overrides ignored, nothing
## saved; `local` overrides keep applying). All-or-nothing; returns problems.
func session_config(host_diff: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var session: Dictionary = {}
	for key: String in host_diff.keys():
		var value: Variant = schema.coerce(str(key), host_diff[key], false)
		if schema.scope_of(str(key)) != "sim" or value == null:
			problems.append("session: invalid sim key %s" % str(key))
		else:
			session[key] = value
	if problems.is_empty():
		_session = session
		_in_session = true
	return problems


func in_session() -> bool:
	return _in_session


## Ends the 2P session: the device's own `sim` overrides apply again (ADR 0009).
func restore_local_overrides() -> void:
	_session = {}
	_in_session = false


## Parses without engine error output (a broken user file is reported via `last_errors`).
static func _parse(text: String) -> Variant:
	var json: JSON = JSON.new()
	return json.data if json.parse(text) == OK else null


func _to_json(values: Dictionary) -> String:
	var sorted: Dictionary = {}
	var keys: Array = values.keys()
	keys.sort()
	for key: Variant in keys:
		sorted[key] = values[key]
	return JSON.stringify(sorted, "  ", false, true)
