## Plug-in registry of Standard Weapons and projectile wire types (ADR 0008, T-010).
## Stable `u8` IDs are never reused once assigned (specs/networking.md §4.2).
## Public (static): weapon ID constants, projectile type constants, `standard_ids()`,
## `next_standard_id(cur)`, `weapon_ref(id)`, `label_key(id)`, `mount_name(id)`, `create(id)`.
class_name WeaponRegistry
extends RefCounted

const NONE: int = 0
const AUTOCANNON: int = 1
const MINE: int = 2
# Reserved for T-011:
const SKY_MORTAR: int = 3
const HOMING_MISSILE: int = 4
const ROCKET_SALVO: int = 5

const PROJ_NONE: int = 0
const PROJ_MINE: int = 1

const _REFS: Dictionary = {
	NONE: "",
	AUTOCANNON: "wpn:autocannon",
	MINE: "wpn:mine",
}

const _LABELS: Dictionary = {
	NONE: "HUD_EMPTY",
	AUTOCANNON: "WPN_AUTOCANNON",
	MINE: "WPN_MINE",
}

const _MOUNTS: Dictionary = {
	AUTOCANNON: "HoodMount",
	MINE: "RoofMount",
}


static func standard_ids() -> PackedInt32Array:
	return PackedInt32Array([AUTOCANNON, MINE])


static func next_standard_id(current_id: int) -> int:
	var ids: PackedInt32Array = standard_ids()
	if ids.is_empty():
		return NONE
	var idx: int = ids.find(current_id)
	return ids[(idx + 1) % ids.size()]


static func weapon_ref(id: int) -> String:
	return str(_REFS.get(id, ""))


static func label_key(id: int) -> String:
	return str(_LABELS.get(id, "HUD_EMPTY"))


static func mount_name(id: int) -> String:
	return str(_MOUNTS.get(id, "HoodMount"))


const _SCRIPTS: Dictionary = {
	AUTOCANNON: "res://sim/weapons/autocannon.gd",
	MINE: "res://sim/weapons/proximity_mine.gd",
}


static func create(id: int) -> WeaponBase:
	var path: String = str(_SCRIPTS.get(id, ""))
	if path.is_empty():
		return null
	var script: Script = load(path) as Script
	return script.new() as WeaponBase if script != null else null
