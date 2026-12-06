## Sim event schema (ADR 0015, specs/networking.md §4.1): the reliable `combat_event` kinds, their
## typed fields, the envelope, and type normalization. JSON turns numbers into floats and has no
## vectors, so `normalize` coerces to the declared types on both the local and the network path.
## Shared append-only file (ADR 0008): feature tasks add their kinds to `KINDS`.
## Public: `KINDS`, `CATEGORY`, `has_kind`, `normalize(kind, data)`, `validate(kind, data)`,
## `make_envelope(match_id, seq, tick, kind, data)`, `envelope_to_wire`, `parse_envelope`.
class_name SimEventSchema
extends RefCounted

const T_INT: StringName = &"int"
const T_FLOAT: StringName = &"float"
const T_BOOL: StringName = &"bool"
const T_STRING: StringName = &"string"
const T_VEC3: StringName = &"vec3"
const VEC3_SIZE: int = 3

## kind -> { field -> type }.
const KINDS: Dictionary = {
	&"hit_confirmed": {"target": T_INT, "dmg": T_INT, "hp_after": T_INT, "pos": T_VEC3,
		"source": T_STRING},
	&"boost_denied": {"player_slot": T_INT},
	&"special_denied": {"player_slot": T_INT},
	## `spawn_slots`: id of the arena spawn layout used this round.
	&"round_start": {"round_index": T_INT, "spawn_slots": T_INT},
	## `winner_slot` is `-1` for a draw.
	&"round_over": {"winner_slot": T_INT, "host_wins": T_INT, "guest_wins": T_INT,
		"match_over": T_BOOL},
	## T-007a: a Boost started (the BoostMeter owner accepted the request).
	&"boost_activated": {"player_slot": T_INT},
	## T-010: combat weapon fire and arena pickup collection.
	## `target_pos`: Sky Mortar landing point (drives the Guest's warning ring), else the aim point;
	## `proj_id`: pooled projectile id (first of a salvo), `0` for hitscan.
	&"weapon_fired": {"player_slot": T_INT, "weapon_id": T_INT, "origin": T_VEC3, "dir": T_VEC3,
		"target_pos": T_VEC3, "proj_id": T_INT},
	&"pickup_collected": {"player_slot": T_INT, "pad_index": T_INT, "kind": T_STRING,
		"weapon_id": T_INT},
	## T-011: a pooled projectile detonated (hit, ground, timeout). `owner_slot` (not `player_slot`)
	## so a Guest presents it at the interpolation playhead, never before the shell arrives.
	&"projectile_exploded": {"owner_slot": T_INT, "proj_id": T_INT, "type": T_INT, "pos": T_VEC3},
	## T-012: the Host started slow-mo (`reason`: impact|special|compactor|barrels|ko). Presentation
	## only on Guest (camera, vignette, SFX, haptics); `time_scale_percent` in snapshots is the truth.
	&"slow_mo_trigger": {"time_scale": T_FLOAT, "duration_real_ms": T_INT, "focus_pos": T_VEC3,
		"reason": T_STRING},
	## T-013 Hydraulic Compactor: `phase` grab|crush|tick|eject|cancel|whiff|release (presentation);
	## `eject_vel` is the launch velocity on `eject` (else zero).
	&"compactor_grab": {"crusher_slot": T_INT, "victim_slot": T_INT, "phase": T_STRING,
		"eject_vel": T_VEC3},
	## A destructible arena prop took non-lethal damage (presentation: flash, jolt, metallic hit SFX).
	&"prop_hit": {"prop_id": T_INT, "kind": T_STRING, "dmg": T_INT, "pos": T_VEC3},
	## A destructible arena prop blew up (authority): presentation (explosion, scorch, collider off,
	## hidden pad shown); `SnapshotState.intact_props_mask` stays the Guest's truth.
	&"prop_destroyed": {"prop_id": T_INT, "kind": T_STRING, "pos": T_VEC3},
	## A one-shot Special went off (`special` = its `REF_ID`, e.g. `spc:bass_quake`): presentation.
	&"special_fired": {"player_slot": T_INT, "special": T_STRING, "pos": T_VEC3},
	## A car fell off the arena (T-015 `FallOffZone`) and was put back at `pos` (nearest spawn).
	&"fall_off_respawn": {"player_slot": T_INT, "pos": T_VEC3},
}

## kind -> FlightRecorder category tag (docs/debug-protocol.md §3).
const CATEGORY: Dictionary = {
	&"hit_confirmed": "WPN",
	&"boost_denied": "WPN",
	&"special_denied": "WPN",
	&"round_start": "PHY",
	&"round_over": "PHY",
	&"boost_activated": "PHY",
	&"weapon_fired": "WPN",
	&"pickup_collected": "WPN",
	&"projectile_exploded": "WPN",
	&"slow_mo_trigger": "VFX",
	&"compactor_grab": "WPN",
	&"prop_hit": "WPN",
	&"prop_destroyed": "WPN",
	&"special_fired": "WPN",
	&"fall_off_respawn": "PHY",
}

const ENVELOPE_FIELDS: PackedStringArray = ["match_id", "event_seq", "sim_tick", "kind", "data"]


static func has_kind(kind: StringName) -> bool:
	return KINDS.has(kind)


## Returns a new Dictionary with every declared field coerced to its type. Unknown fields are
## dropped, missing ones stay missing (`validate` reports both).
static func normalize(kind: StringName, data: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	if not KINDS.has(kind):
		return data.duplicate(true)
	var fields: Dictionary = KINDS[kind]
	for field: String in fields:
		if data.has(field):
			out[field] = _coerce(fields[field], data[field])
	return out


## Strict check of already-normalized data. Empty result = valid.
static func validate(kind: StringName, data: Dictionary) -> PackedStringArray:
	var errors: PackedStringArray = PackedStringArray()
	if not KINDS.has(kind):
		errors.append("unknown sim event kind '%s'" % kind)
		return errors
	var fields: Dictionary = KINDS[kind]
	for field: String in fields:
		if not data.has(field):
			errors.append("%s: missing field '%s'" % [kind, field])
		elif not _is_type(fields[field], data[field]):
			errors.append("%s.%s: expected %s, got %s" % [kind, field, fields[field],
				type_string(typeof(data[field]))])
	for field: Variant in data:
		if not fields.has(field):
			errors.append("%s: unexpected field '%s'" % [kind, str(field)])
	return errors


## Envelope with normalized `data` (local types: Vector3, int, ...).
static func make_envelope(match_id: String, event_seq: int, sim_tick: int, kind: StringName,
		data: Dictionary) -> Dictionary:
	return {"match_id": match_id, "event_seq": event_seq, "sim_tick": sim_tick,
		"kind": String(kind), "data": normalize(kind, data)}


## JSON-safe copy of an envelope (`vec3` -> `[x, y, z]`).
static func envelope_to_wire(envelope: Dictionary) -> Dictionary:
	var wire: Dictionary = envelope.duplicate(true)
	var data: Dictionary = wire["data"]
	for field: Variant in data:
		var value: Variant = data[field]
		if value is Vector3:
			var v: Vector3 = value
			data[field] = [v.x, v.y, v.z]
	return wire


## Envelope from parsed JSON: header ints restored, `data` normalized. Empty on a malformed input.
static func parse_envelope(wire: Dictionary) -> Dictionary:
	for field: String in ENVELOPE_FIELDS:
		if not wire.has(field):
			return {}
	if not wire["data"] is Dictionary:
		return {}
	var kind: StringName = StringName(str(wire["kind"]))
	return {"match_id": str(wire["match_id"]), "event_seq": _coerce(T_INT, wire["event_seq"]),
		"sim_tick": _coerce(T_INT, wire["sim_tick"]), "kind": String(kind),
		"data": normalize(kind, wire["data"])}


static func _coerce(type: StringName, value: Variant) -> Variant:
	match type:
		T_INT:
			if value is float:
				return roundi(value)
			if value is int or value is bool:
				return int(value)
		T_FLOAT:
			if value is int or value is float:
				return float(value)
		T_BOOL:
			if value is bool or value is int or value is float:
				return bool(value)
		T_STRING:
			if value is String or value is StringName:
				return str(value)
		T_VEC3:
			if value is Vector3:
				return value
			if (value is Array or value is PackedFloat32Array or value is PackedFloat64Array) \
					and value.size() == VEC3_SIZE:
				return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return value


static func _is_type(type: StringName, value: Variant) -> bool:
	match type:
		T_INT:
			return value is int
		T_FLOAT:
			return value is float and is_finite(value)
		T_BOOL:
			return value is bool
		T_STRING:
			return value is String
		T_VEC3:
			return value is Vector3 and (value as Vector3).is_finite()
	return false
