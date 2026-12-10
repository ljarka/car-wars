## Sandbox vehicle select (T-013): the roster car each slot drives (`VehicleRegistry` ids). `TUNE →
## NEXT CAR ▸` cycles the player's car and reloads the sandbox; the target stays the
## prototype. Also wires the Golden Crate's `REFILL SPECIAL` to the player's loadout.
## Public (static): `player_vehicle`, `vehicle_id(slot)`, `cycle()`, `attach(sandbox)`, `detach()`.
class_name SandboxVehicles
extends RefCounted

const ACTION_ID: String = "player_car"

static var player_vehicle: String = VehicleRegistry.PROTOTYPE
static var target_vehicle: String = VehicleRegistry.PROTOTYPE
static var _bot: BotBrain = null
static var _prev_driver: Object = null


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
	Tuning.register_sandbox_action("toggle_bot", "TUNE_ACT_TOGGLE_BOT", func() -> void:
		if _bot == null:
			_bot = BotBrain.new()
			_bot.setup(Sandbox.TARGET_SLOT, sandbox.get_car(Sandbox.PLAYER_SLOT),
					sandbox.combat, SandboxWorld.waypoints(), BotBrain.Difficulty.NORMAL, 1)
		if sandbox.get_driver(Sandbox.TARGET_SLOT) != _bot:
			_prev_driver = sandbox.get_driver(Sandbox.TARGET_SLOT)
			sandbox.set_car_driver(Sandbox.TARGET_SLOT, _bot)
		else:
			sandbox.set_car_driver(Sandbox.TARGET_SLOT, _prev_driver))
	GoldenSpecialCrate.register_refill_action(sandbox.combat.loadouts[Sandbox.PLAYER_SLOT])


static func detach() -> void:
	Tuning.unregister_sandbox_action(ACTION_ID)
	Tuning.unregister_sandbox_action("toggle_bot")
	if _bot != null:
		_bot.teardown()
		_bot = null
	_prev_driver = null
	GoldenSpecialCrate.unregister_refill_action()
