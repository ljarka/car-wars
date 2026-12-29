## Who dealt a hit (T-067): `hit_confirmed` names only the target and the weapon, so presentation
## remembers who last fired what. A duel needs no memory: every enemy hit comes from the other car.
## In co-op several cars may fire the same weapon; the shot aimed closest to the hit wins.
## Presentation only (never gameplay): works on Host and Guest without a new network field.
## Public: `note(kind, data)` (feed every sim event), `attacker(hit, cars) -> int` (-1 = arena or
## unknown), `is_combat(source)`, `reset()`.
class_name HitAttribution
extends RefCounted

const COMPACTOR: String = "compactor"
const RAM: String = "ram"

## Per-source map of `{slot: int -> aim: Vector3}` so rapid fire on one weapon never evicts a mine
## or mortar placed earlier in the round.
var _shots: Dictionary = {}


func reset() -> void:
	_shots.clear()


func note(kind: StringName, data: Dictionary) -> void:
	match kind:
		&"weapon_fired":
			_remember(int(data.get("player_slot", -1)),
					WeaponRegistry.weapon_ref(int(data.get("weapon_id", 0))),
					data.get("target_pos", Vector3.ZERO) as Vector3)
		&"special_fired":
			_remember(int(data.get("player_slot", -1)), str(data.get("special", "")),
					data.get("pos", Vector3.ZERO) as Vector3)
		&"compactor_grab":
			_remember(int(data.get("crusher_slot", -1)), COMPACTOR, Vector3.ZERO)
		&"round_start":
			reset()


## Hits by a car's weapon or Special; not rams, barrels, trains, falls or sudden death.
static func is_combat(source: String) -> bool:
	return source.begins_with("wpn:") or source.begins_with("spc:") or source == COMPACTOR


func attacker(hit: Dictionary, cars: int) -> int:
	var target: int = int(hit.get("target", -1))
	var source: String = str(hit.get("source", ""))
	if target < 0 or not is_combat(source):
		return -1
	if not Teams.is_coop(cars):
		return 1 - target
	var by_slot: Dictionary = _shots.get(source, {}) as Dictionary
	var pos: Vector3 = hit.get("pos", Vector3.ZERO) as Vector3
	var best: int = -1
	var best_d: float = INF
	for slot_v: Variant in by_slot.keys():
		var slot: int = int(slot_v)
		if Teams.team_of(slot, cars) == Teams.team_of(target, cars):
			continue
		var d: float = (by_slot[slot] as Vector3).distance_to(pos)
		if d < best_d:
			best_d = d
			best = slot
	return best


func _remember(slot: int, source: String, aim: Vector3) -> void:
	if slot < 0 or source.is_empty():
		return
	if not _shots.has(source):
		_shots[source] = {}
	(_shots[source] as Dictionary)[slot] = aim
