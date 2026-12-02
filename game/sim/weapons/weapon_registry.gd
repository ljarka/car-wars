## Plug-in registry of Standard Weapons and projectile wire types (ADR 0008, T-010).
## Stable `u8` IDs are never reused once assigned (specs/networking.md §4.2).
## Public (static): weapon ID constants, projectile type constants, `standard_ids()`,
## `next_standard_id(cur)`, `weapon_ref(id)`, `label_key(id)`, `mount_name(id)`, `is_hitscan(id)`,
## `create(id)`,
## `weapon_for_projectile(type)`, `projectile_priority(type)` (snapshot cap order, networking §3).
class_name WeaponRegistry
extends RefCounted

const NONE: int = 0
const AUTOCANNON: int = 1
const MINE: int = 2
const SKY_MORTAR: int = 3
const HOMING_MISSILE: int = 4
const ROCKET_SALVO: int = 5
const MACHINE_GUN: int = 6
## Always-available primary weapon with infinite ammo (never dropped by `?` crates).
const DEFAULT_WEAPON: int = MACHINE_GUN

const PROJ_NONE: int = 0
const PROJ_MINE: int = 1
const PROJ_SHELL: int = 2
const PROJ_MISSILE: int = 3
const PROJ_ROCKET: int = 4

## Projectile type -> owning weapon id (its `step_projectile` flies it).
const _PROJ_WEAPON: Dictionary = {
	PROJ_MINE: MINE, PROJ_SHELL: SKY_MORTAR, PROJ_MISSILE: HOMING_MISSILE, PROJ_ROCKET: ROCKET_SALVO,
}
## Lower = kept first when more than `SnapshotState.MAX_PROJECTILES` exist.
const _PROJ_PRIORITY: Dictionary = {PROJ_MINE: 0, PROJ_MISSILE: 1, PROJ_SHELL: 2, PROJ_ROCKET: 3}

const _REFS: Dictionary = {
	NONE: "",
	AUTOCANNON: "wpn:autocannon",
	MINE: "wpn:mine",
	SKY_MORTAR: "wpn:sky_mortar",
	HOMING_MISSILE: "wpn:homing_missile",
	ROCKET_SALVO: "wpn:rocket_salvo",
	MACHINE_GUN: "wpn:machine_gun",
}

const _LABELS: Dictionary = {
	NONE: "HUD_EMPTY",
	AUTOCANNON: "WPN_AUTOCANNON",
	MINE: "WPN_MINE",
	SKY_MORTAR: "WPN_SKY_MORTAR",
	HOMING_MISSILE: "WPN_HOMING_MISSILE",
	ROCKET_SALVO: "WPN_ROCKET_SALVO",
	MACHINE_GUN: "WPN_MACHINE_GUN",
}

## Car marker each pod bolts onto (every car defines all five on its own body surface).
const _MOUNTS: Dictionary = {
	AUTOCANNON: "LeftMount",
	MINE: "TrunkMount",
	SKY_MORTAR: "TrunkMount",
	HOMING_MISSILE: "RoofMount",
	ROCKET_SALVO: "HoodMount",
	MACHINE_GUN: "RightMount",
}
## Hitscan weapons (no pooled projectile; `ProjectileView` draws a tracer per `weapon_fired`).
const _HITSCAN: Array[int] = [AUTOCANNON, MACHINE_GUN]


static func standard_ids() -> PackedInt32Array:
	return PackedInt32Array([AUTOCANNON, MINE, SKY_MORTAR, HOMING_MISSILE, ROCKET_SALVO, MACHINE_GUN])


## Secondary weapons dropped by `?` crates (excludes the infinite default Machine Gun).
static func crate_ids() -> PackedInt32Array:
	return PackedInt32Array([AUTOCANNON, MINE, SKY_MORTAR, HOMING_MISSILE, ROCKET_SALVO])


static func is_infinite(id: int) -> bool:
	return id == DEFAULT_WEAPON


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


static func is_hitscan(id: int) -> bool:
	return _HITSCAN.has(id)


const _SCRIPTS: Dictionary = {
	AUTOCANNON: "res://sim/weapons/autocannon.gd",
	MINE: "res://sim/weapons/proximity_mine.gd",
	SKY_MORTAR: "res://sim/weapons/sky_mortar.gd",
	HOMING_MISSILE: "res://sim/weapons/homing_missile.gd",
	ROCKET_SALVO: "res://sim/weapons/rocket_salvo.gd",
	MACHINE_GUN: "res://sim/weapons/machine_gun.gd",
}


static func create(id: int) -> WeaponBase:
	var path: String = str(_SCRIPTS.get(id, ""))
	if path.is_empty():
		return null
	var script: Script = load(path) as Script
	return script.new() as WeaponBase if script != null else null


static func weapon_for_projectile(proj_type: int) -> int:
	return int(_PROJ_WEAPON.get(proj_type, NONE))


static func projectile_priority(proj_type: int) -> int:
	return int(_PROJ_PRIORITY.get(proj_type, 9))
