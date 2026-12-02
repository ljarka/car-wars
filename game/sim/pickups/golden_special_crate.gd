## Golden Special Crate rules (game-design §6.2, T-013): a `PickupManager` pad of kind `"special"`
## (golden crate model) that first appears `match.special_first_spawn_s` into the round, respawns
## after `match.special_respawn_s`, and refills Slot 2 to the car's max Special charges (not consumed
## when already full). Also owns the sandbox `REFILL SPECIAL` action.
## Public: `KIND`, `apply(loadout) -> bool`, `first_spawn_s()`, `respawn_s()`,
## `register_refill_action(loadout)`, `unregister_refill_action()`.
class_name GoldenSpecialCrate
extends RefCounted

const KIND: String = "special"
const ACTION_ID: String = "refill_special"


## Authority-only (the loadout guards it). Returns false (crate stays) when Slot 2 is already full.
static func apply(loadout: WeaponLoadout) -> bool:
	if loadout == null or loadout.special_charges >= loadout.special_max_charges:
		return false
	loadout.add_charges(loadout.special_max_charges)
	return true


static func first_spawn_s() -> float:
	return Tuning.get_float("match.special_first_spawn_s")


static func respawn_s() -> float:
	return Tuning.get_float("match.special_respawn_s")


## Sandbox `TUNE → REFILL SPECIAL` for `loadout` (Solo / Host only).
static func register_refill_action(loadout: WeaponLoadout) -> void:
	Tuning.register_sandbox_action(ACTION_ID, "TUNE_ACT_REFILL_SPECIAL", func() -> void:
		if is_instance_valid(loadout) and Authority.is_authority:
			loadout.add_charges(loadout.special_max_charges))


static func unregister_refill_action() -> void:
	Tuning.unregister_sandbox_action(ACTION_ID)
