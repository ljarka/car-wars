## Vehicle-pack physics overlay (ADR 0023 item 3): per-pack values for the `vehicles.<id>.*`
## fields, validated against the template entries `vehicles.prototype.<field>` (same type, min,
## max, step), never part of the schema, so `sim_schema_hash` / `sim_defaults_hash` stay unchanged.
## Owned by `TuningConfig` (`packs`); `TuningConfig.get_value` reads it first.
## Public: `TEMPLATE`, `fields()`, `register(id, physics) -> PackedStringArray` (all-or-nothing),
## `unregister(id)`, `has(id)`, `ids()`, `has_key(key)`, `value(key)`, `pack_hash(id)`.
class_name TuningPackOverlay
extends RefCounted

const TEMPLATE: String = "prototype"

var _schema: TuningSchema
## Full key (`vehicles.<id>.<field>`) -> coerced value.
var _values: Dictionary = {}
## Pack id -> true.
var _ids: Dictionary = {}


func _init(schema: TuningSchema) -> void:
	_schema = schema


## The per-vehicle field names (`max_speed`, `mass_kg`, ...), sorted.
func fields() -> PackedStringArray:
	var prefix: String = "vehicles.%s." % TEMPLATE
	var out: PackedStringArray = PackedStringArray()
	for key: String in _schema.keys():
		if key.begins_with(prefix):
			out.append(key.substr(prefix.length()))
	return out


## Registers (or replaces) the values of pack vehicle `id` (e.g. `pack.dune_buggy`). Every field
## must be present, of the right type and inside the template range; otherwise nothing changes.
func register(id: String, physics: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	if id.is_empty() or _schema.has_key("vehicles.%s.%s" % [id, "mass_kg"]):
		problems.append("pack physics: id '%s' clashes with a roster car" % id)
		return problems
	var staged: Dictionary = {}
	for field: String in fields():
		if not physics.has(field):
			problems.append("pack physics: missing %s" % field)
			continue
		var value: Variant = _schema.coerce("vehicles.%s.%s" % [TEMPLATE, field], physics[field], false)
		if value == null:
			problems.append("pack physics: invalid or out-of-range %s" % field)
		else:
			staged["vehicles.%s.%s" % [id, field]] = value
	for field: Variant in physics.keys():
		if not fields().has(str(field)):
			problems.append("pack physics: unknown field %s" % str(field))
	if problems.is_empty():
		unregister(id)
		_values.merge(staged)
		_ids[id] = true
	return problems


func unregister(id: String) -> void:
	if not _ids.has(id):
		return
	_ids.erase(id)
	for field: String in fields():
		_values.erase("vehicles.%s.%s" % [id, field])


func has(id: String) -> bool:
	return _ids.has(id)


func ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(_ids.keys())
	out.sort()
	return out


func has_key(key: String) -> bool:
	return _values.has(key)


func value(key: String) -> Variant:
	return _values.get(key)


## Canonical hash of one pack's values (same float format as the tuning hashes); "" if unknown.
func pack_hash(id: String) -> String:
	if not _ids.has(id):
		return ""
	var lines: PackedStringArray = PackedStringArray([id])
	for field: String in fields():
		lines.append("%s=%s" % [field, TuningSchema.format_value(_values["vehicles.%s.%s" % [id, field]])])
	return "\n".join(lines).sha256_text()
