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
## Older shots are forgotten: longer than the slowest weapon needs (a mine can lie for 25 s).
const MEMORY: int = 48

## Newest last: `{"slot": int, "source": String, "aim": Vector3}`.
var _shots: Array[Dictionary] = []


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
	var pos: Vector3 = hit.get("pos", Vector3.ZERO) as Vector3
	var best: int = -1
	var best_d: float = INF
	var seen: Dictionary = {}
	for i: int in range(_shots.size() - 1, -1, -1):
		var s: Dictionary = _shots[i]
		var slot: int = int(s["slot"])
		if str(s["source"]) != source or seen.has(slot) \
				or Teams.team_of(slot, cars) == Teams.team_of(target, cars):
			continue
		seen[slot] = true  # only the newest shot of each car
		var d: float = (s["aim"] as Vector3).distance_to(pos)
		if d < best_d:
			best_d = d
			best = slot
	return best


func _remember(slot: int, source: String, aim: Vector3) -> void:
	_shots.append({"slot": slot, "source": source, "aim": aim})
	if _shots.size() > MEMORY:
		_shots.pop_front()
