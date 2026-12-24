## Tuning schema rules (ADR 0009): key metadata, scopes, type coercion, step quantization and the
## canonical strings behind the 2P compatibility hashes. Pure data helper used by TuningConfig.
## Public: `TuningSchema.new(schema_dict)`, `has_key()`, `keys()`, `entry()`, `category_of()`,
## `scope_of()`, `coerce(key, raw) -> Variant` (null when invalid), `canonical_schema(scope)`,
## `canonical_values(values, scope)`, `format_value()`, `validate_entry()`.
class_name TuningSchema
extends RefCounted

const SIM_CATEGORIES: PackedStringArray = ["driving", "vehicles", "weapons", "slowmo", "match", "train"]
const LOCAL_CATEGORIES: PackedStringArray = ["controls", "camera", "haptics", "net", "audio", "bot",
	"vfx", "facecam", "packs"]
const TYPES: PackedStringArray = ["float", "int", "bool"]
## Fixed float formatting for hashes (identical text on every platform).
const HASH_FLOAT_FORMAT: String = "%.6f"

var _entries: Dictionary = {}


func _init(schema: Dictionary) -> void:
	_entries = schema.duplicate(true)


func has_key(key: String) -> bool:
	return _entries.has(key)


func keys() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(_entries.keys())
	out.sort()
	return out


func entry(key: String) -> Dictionary:
	return _entries.get(key, {})


func category_of(key: String) -> String:
	return key.get_slice(".", 0)


## "sim", "local", or "" for an unknown category.
func scope_of(key: String) -> String:
	var category: String = category_of(key)
	if SIM_CATEGORIES.has(category):
		return "sim"
	if LOCAL_CATEGORIES.has(category):
		return "local"
	return ""


## Problems with one schema entry ("" when valid).
func validate_entry(key: String) -> String:
	var e: Dictionary = entry(key)
	if scope_of(key) == "" or key.get_slice_count(".") < 2:
		return "%s: unknown category" % key
	var type: String = str(e.get("type", ""))
	if not TYPES.has(type):
		return "%s: type must be float|int|bool" % key
	for label: String in ["label_en", "label_pl"]:
		if str(e.get(label, "")) == "":
			return "%s: missing %s" % [key, label]
	if type == "bool":
		return ""
	for field: String in ["min", "max", "step"]:
		if not (e.get(field) is float or e.get(field) is int):
			return "%s: numeric %s required" % [key, field]
	if float(e["min"]) > float(e["max"]) or float(e["step"]) <= 0.0:
		return "%s: needs min <= max and step > 0" % key
	if type == "int" and (not _is_integral(float(e["step"])) or not _is_integral(float(e["min"]))):
		return "%s: int keys need integral min/step" % key
	return ""


## Converts a raw (JSON) value to the key's type, clamped and quantized to `step`.
## Returns null for unknown keys, wrong types and non-integral ints. `clamp_value = false`
## rejects out-of-range values instead of clamping them (strict patch import).
func coerce(key: String, raw: Variant, clamp_value: bool = true) -> Variant:
	if not has_key(key):
		return null
	var e: Dictionary = _entries[key]
	var type: String = str(e["type"])
	if type == "bool":
		return raw if raw is bool else null
	if not (raw is float or raw is int):
		return null
	var value: float = float(raw)
	if is_nan(value) or is_inf(value):
		return null
	var lo: float = float(e["min"])
	var hi: float = float(e["max"])
	if not clamp_value and (value < lo or value > hi):
		return null
	value = quantize(clampf(value, lo, hi), lo, float(e["step"]))
	if type == "int":
		if not _is_integral(float(raw)):
			return null
		return int(roundf(value))
	return value


## Snaps to `lo + k * step`, then rounds to the step's decimals so the result is the double
## closest to the decimal grid value (0 + 20 * 0.1 would otherwise be 2.0000000000000004).
static func quantize(value: float, lo: float, step: float) -> float:
	var k: float = roundf((value - lo) / step)
	var scale: float = pow(10.0, step_decimals(step))
	return roundf((lo + k * step) * scale) / scale


## Canonical schema text for one scope ("" = all): sorted, fixed float format, no labels.
func canonical_schema(scope: String) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for key: String in keys():
		if scope != "" and scope_of(key) != scope:
			continue
		var e: Dictionary = _entries[key]
		var type: String = str(e["type"])
		if type == "bool":
			lines.append("%s|bool" % key)
		else:
			lines.append("%s|%s|%s|%s|%s" % [key, type, format_value(float(e["min"])),
					format_value(float(e["max"])), format_value(float(e["step"]))])
	return "\n".join(lines)


## Canonical "key=value" text of `values` restricted to `scope`, sorted by key.
func canonical_values(values: Dictionary, scope: String) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for key: String in keys():
		if scope != "" and scope_of(key) != scope:
			continue
		lines.append("%s=%s" % [key, format_value(values.get(key))])
	return "\n".join(lines)


static func format_value(value: Variant) -> String:
	if value is bool:
		return "true" if value else "false"
	if value is int:
		return str(value)
	if value is float:
		return HASH_FLOAT_FORMAT % value
	return "null"


static func _is_integral(value: float) -> bool:
	return is_equal_approx(value, roundf(value))
