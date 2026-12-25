## What the two phones play (T-059): a duel, or co-op — both players against two bots. The Host
## picks it with the arena; `lobby_state` shows it to the Guest and `match_start` carries the bots'
## cars (their presence = co-op). Bots only drive on the Host, so only it needs `difficulty`.
## Public: `coop`, `difficulty`, `BOT_COUNT`, `to_wire()`, `read(msg)`,
## `bot_cars(host_car, guest_car, seed) -> PackedStringArray` (empty in a duel),
## static `bots_of(match_start) -> PackedStringArray`, `valid_bots(value) -> bool`.
class_name LobbyMode
extends RefCounted

const BOT_COUNT: int = Teams.MAX_CARS - Teams.PLAYERS
const LEVEL_KEYS: PackedStringArray = ["BOT_EASY", "BOT_NORMAL", "BOT_HARD"]

var coop: bool = false
var difficulty: int = BotBrain.Difficulty.NORMAL


func to_wire() -> Dictionary:
	return {"coop": coop, "bot_level": difficulty}


func read(msg: Dictionary) -> void:
	coop = bool(msg.get("coop", false))
	difficulty = clampi(int(msg.get("bot_level", difficulty)), 0, LEVEL_KEYS.size() - 1)


## Two different roster cars, preferring ones no player drives.
func bot_cars(host_car: String, guest_car: String, seed_val: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not coop:
		return out
	var pool: Array[String] = []
	for id: String in VehicleRegistry.ids():
		if id != host_car and id != guest_car:
			pool.append(id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	for _i: int in BOT_COUNT:
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out


static func bots_of(match_start: Dictionary) -> PackedStringArray:
	return PackedStringArray(match_start.get("bots", []) as Array)


## Wire check: exactly `BOT_COUNT` cars this build ships.
static func valid_bots(value: Variant) -> bool:
	if not value is Array or (value as Array).size() != BOT_COUNT:
		return false
	return (value as Array).all(func(v: Variant) -> bool:
		return v is String and VehicleRegistry.has(str(v)) and not VehicleRegistry.is_pack(str(v)))
