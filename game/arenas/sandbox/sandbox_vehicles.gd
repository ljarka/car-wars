## Sandbox vehicle select (T-013): the roster car each slot drives (`VehicleRegistry` ids). `TUNE →
## CAR: PROTOTYPE / CRUSHER` cycles the player's car and reloads the sandbox; the target stays the
## prototype. Also wires the Golden Crate's `REFILL SPECIAL` to the player's loadout.
## Public (static): `player_vehicle`, `vehicle_id(slot)`, `cycle()`, `attach(sandbox)`, `detach()`.
class_name SandboxVehicles
extends RefCounted

const ACTION_ID: String = "player_car"

static var player_vehicle: String = VehicleRegistry.PROTOTYPE
static var target_vehicle: String = VehicleRegistry.PROTOTYPE


static func vehicle_id(slot: int) -> String:
	return player_vehicle if slot == Sandbox.PLAYER_SLOT else target_vehicle


## Next roster car for the player (wraps around).
static func cycle() -> String:
	var ids: PackedStringArray = VehicleRegistry.ids()
	player_vehicle = ids[(ids.find(player_vehicle) + 1) % ids.size()]
	return player_vehicle


static func attach(sandbox: Sandbox) -> void:
	Tuning.register_sandbox_action(ACTION_ID, "TUNE_ACT_PLAYER_CAR", func() -> void:
		cycle()
		sandbox.get_tree().reload_current_scene.call_deferred())
	GoldenSpecialCrate.register_refill_action(sandbox.combat.loadouts[Sandbox.PLAYER_SLOT])


static func detach() -> void:
	Tuning.unregister_sandbox_action(ACTION_ID)
	GoldenSpecialCrate.unregister_refill_action()
