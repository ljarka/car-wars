## Team rules (T-059): a 2-car match is a duel (every slot is its own team, as before); with more
## cars the two players (slots 0 = Host, 1 = Guest) fight together against the bots (slots 2+).
## Team 0 = Host / both players, team 1 = Guest / the bots, so `host_wins` / `guest_wins` and the
## round rules keep their meaning. Allies never hurt each other. Pure queries, no state.
## Public (static): `PLAYERS`, `MAX_CARS`, `is_coop(count)`, `team_of(slot, count)`,
## `are_allies(a, b, count)`, `team_hp(team, hulls) -> Vector2i(hp, max_hp)`,
## `aim_target(slot, cars, hulls)`, `nearest_enemy(slot, cars, hulls, current)`,
## `ally_slot(slot, count)`, `spawn_points(base, count)`.
class_name Teams
extends RefCounted

const PLAYERS: int = 2
const MAX_CARS: int = 4
## Half the gap between two teammates lined up on one arena spawn.
const SPAWN_SIDE_M: float = 2.6
## `aim_target`: an enemy straight behind counts as this many times farther than one ahead.
const BEHIND_PENALTY: float = 3.0
## `nearest_enemy`: the current target / the bot's own opposite number look this much closer, so
## bots neither flip-flop nor all gang up on one player.
const KEEP_TARGET: float = 0.7
const OWN_TARGET: float = 0.8


static func is_coop(count: int) -> bool:
	return count > PLAYERS


static func team_of(slot: int, count: int) -> int:
	if not is_coop(count):
		return slot
	return 0 if slot < PLAYERS else 1


## Different cars of the same team (a car is not its own ally).
static func are_allies(a: int, b: int, count: int) -> bool:
	return a != b and a >= 0 and b >= 0 and team_of(a, count) == team_of(b, count)


## The other player of a player's slot in co-op, else -1.
static func ally_slot(slot: int, count: int) -> int:
	return 1 - slot if is_coop(count) and slot >= 0 and slot < PLAYERS else -1


static func team_hp(team: int, hulls: Array[DamageHull]) -> Vector2i:
	var sum: Vector2i = Vector2i.ZERO
	for i: int in hulls.size():
		if team_of(i, hulls.size()) == team:
			sum += Vector2i(hulls[i].hp, hulls[i].max_hp)
	return sum


## The enemy the weapons of `slot` aim at: near and in front wins. Duel: always the other car.
static func aim_target(slot: int, cars: Array[ChassisPhysics], hulls: Array[DamageHull]) -> int:
	if not is_coop(cars.size()):
		return 1 - slot if cars.size() >= PLAYERS else -1
	var fwd: Vector3 = -cars[slot].global_basis.z
	return _best_enemy(slot, cars, hulls, func(_i: int, to: Vector3) -> float:
		var facing: float = fwd.dot(to.normalized())  # 1 ahead .. -1 behind
		return lerpf(BEHIND_PENALTY, 1.0, (facing + 1.0) * 0.5))


## The enemy a bot in `slot` drives after (`current` = its target so far, -1 none).
static func nearest_enemy(slot: int, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		current: int = -1) -> int:
	return _best_enemy(slot, cars, hulls, func(i: int, _to: Vector3) -> float:
		return (KEEP_TARGET if i == current else 1.0) * (OWN_TARGET if i == slot - PLAYERS else 1.0))


## Arena spawns for `count` cars: a duel uses them as they are; in co-op the players line up side by
## side on the Host's spawn and the bots on the Guest's.
static func spawn_points(base: Array[Transform3D], count: int) -> Array[Transform3D]:
	if not is_coop(count) or base.size() < PLAYERS:
		return base
	var out: Array[Transform3D] = []
	for slot: int in count:
		var side: float = -SPAWN_SIDE_M if slot % 2 == 0 else SPAWN_SIDE_M
		out.append(base[team_of(slot, count)].translated_local(Vector3(side, 0.0, 0.0)))
	return out


## Lowest distance * `weight.call(slot, offset)` over live enemies; -1 when all are wrecked.
static func _best_enemy(slot: int, cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		weight: Callable) -> int:
	var best: int = -1
	var best_cost: float = INF
	for i: int in cars.size():
		if i == slot or are_allies(slot, i, cars.size()) or not is_instance_valid(cars[i]) \
				or (i < hulls.size() and not hulls[i].is_alive()):
			continue
		var to: Vector3 = cars[i].global_position - cars[slot].global_position
		var cost: float = to.length() * float(weight.call(i, to))
		if cost < best_cost:
			best_cost = cost
			best = i
	return best
