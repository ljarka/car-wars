## Vehicle pack `manifest.json`, format 1 (ADR 0023): data only, never code.
## `{"format": 1, "id": "dune_buggy", "name": "Dune Buggy", "version": 1, "base": "bruiser",
##   "chassis": "car", "special": "spc:bass_quake", "charges": 2, "model": "model.glb",
##   "model_forward": "+z", "physics": {<the 13 vehicles.<id>.* fields>}}`
## `model_forward` is the axis the model's nose points along (glTF default `+z`).
## Public: `FORMAT`, `CHASSIS_TYPES`, `SPECIAL_NEEDS_BASE`, fields below, `vehicle_id()`
## (`pack.<id>`, `pack.<id>@peer` when `peer`), `parse(text) -> PackedStringArray` (problems; empty = valid), static
## `from_dict(data) -> PackManifest`, `to_dict()`, `valid_id(text)`, `int_of(dict, key)` (-1 if not
## an integer). Physics ranges are checked by `TuningPackOverlay`.
class_name PackManifest
extends RefCounted

const FORMAT: int = 1
const ID_PREFIX: String = "pack."
## Transient copy of the 2P opponent's pack (`PeerPack`); `@` can never be part of a pack id.
const PEER_SUFFIX: String = "@peer"
const CHASSIS_TYPES: PackedStringArray = ["car"]
const FORWARD_AXES: PackedStringArray = ["+z", "-z"]
## Specials whose presentation needs nodes only one roster car has (`Visual/CrusherJaws`).
const SPECIAL_NEEDS_BASE: Dictionary = {"spc:compactor": "crusher"}
const MAX_NAME_CHARS: int = 24

var format: int = 0
var id: String = ""
var name: String = ""
var version: int = 0
var base: String = ""
var chassis: String = ""
var special: String = ""
var charges: int = 0
var model: String = ""
var model_forward: String = "+z"
var physics: Dictionary = {}
var peer: bool = false


func vehicle_id() -> String:
	return ID_PREFIX + id + (PEER_SUFFIX if peer else "")


func parse(text: String) -> PackedStringArray:
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return PackedStringArray(["manifest: not a JSON object"])
	return _read(json.data)


static func from_dict(data: Dictionary) -> PackManifest:
	var m: PackManifest = PackManifest.new()
	m._read(data)
	return m


func to_dict() -> Dictionary:
	return {"format": format, "id": id, "name": name, "version": version, "base": base,
		"chassis": chassis, "special": special, "charges": charges, "model": model,
		"model_forward": model_forward, "physics": physics.duplicate()}


func _read(d: Dictionary) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	format = int_of(d, "format")
	id = str(d.get("id", ""))
	name = str(d.get("name", "")).strip_edges()
	version = int_of(d, "version")
	base = str(d.get("base", ""))
	chassis = str(d.get("chassis", ""))
	special = str(d.get("special", ""))
	charges = int_of(d, "charges")
	model = str(d.get("model", ""))
	model_forward = str(d.get("model_forward", "+z"))
	physics = d.get("physics", {}) if d.get("physics") is Dictionary else {}
	if format != FORMAT:
		problems.append("manifest: format must be %d" % FORMAT)
	if not valid_id(id):
		problems.append("manifest: id must be 1-32 chars of a-z, 0-9, _")
	if name.is_empty() or name.length() > MAX_NAME_CHARS:
		problems.append("manifest: name must be 1-%d chars" % MAX_NAME_CHARS)
	if version < 1:
		problems.append("manifest: version must be >= 1")
	if not VehicleRegistry.ids().has(base):
		problems.append("manifest: unknown base car '%s'" % base)
	if not CHASSIS_TYPES.has(chassis):
		problems.append("manifest: unknown chassis '%s'" % chassis)
	if not _roster_specials().has(special):
		problems.append("manifest: unknown special '%s'" % special)
	elif SPECIAL_NEEDS_BASE.has(special) and SPECIAL_NEEDS_BASE[special] != base:
		problems.append("manifest: %s needs base '%s'" % [special, SPECIAL_NEEDS_BASE[special]])
	if charges < 1 or charges > _max_roster_charges():
		problems.append("manifest: charges must be 1-%d" % _max_roster_charges())
	if not model.ends_with(".glb") or model.contains("/") or model.contains("\\") or model.begins_with("."):
		problems.append("manifest: model must be a .glb file name in the pack folder")
	if not FORWARD_AXES.has(model_forward):
		problems.append("manifest: model_forward must be +z or -z")
	if not d.get("physics") is Dictionary:
		problems.append("manifest: physics must be an object")
	return problems


static func int_of(d: Dictionary, key: String) -> int:
	var v: Variant = d.get(key)
	if (v is float or v is int) and float(v) == floorf(float(v)):
		return int(v)
	return -1


static func valid_id(value: String) -> bool:
	if value.is_empty() or value.length() > 32:
		return false
	for c: String in value:
		if not (c == "_" or (c >= "a" and c <= "z") or (c >= "0" and c <= "9")):
			return false
	return true


static func _roster_specials() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for rid: String in VehicleRegistry.ids():
		var sp: String = VehicleRegistry.special_id(rid)
		if not sp.is_empty() and not out.has(sp):
			out.append(sp)
	return out


static func _max_roster_charges() -> int:
	var hi: int = 1
	for rid: String in VehicleRegistry.ids():
		hi = maxi(hi, VehicleRegistry.special_charges(rid))
	return hi
