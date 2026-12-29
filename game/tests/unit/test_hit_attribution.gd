## Unit tests for `HitAttribution` (T-067): per-(slot, source) tracking ensures rapid co-op fire
## from other weapons never evicts slow weapons like Land Mines or Sky Mortars.
extends TestCase


func _fire(slot: int, weapon_id: int, aim: Vector3) -> Dictionary:
	return {"player_slot": slot, "weapon_id": weapon_id, "origin": Vector3.ZERO,
		"dir": Vector3.FORWARD, "target_pos": aim, "proj_id": 0}


func _hit(target: int, weapon_id: int, pos: Vector3) -> Dictionary:
	return {"target": target, "dmg": 20, "hp_after": 40, "pos": pos,
		"source": WeaponRegistry.weapon_ref(weapon_id)}


func test_mine_and_mortar_survive_rapid_other_weapon_fire() -> void:
	var who := HitAttribution.new()
	who.note(&"weapon_fired", _fire(0, WeaponRegistry.MINE, Vector3(12, 0, 4)))
	who.note(&"weapon_fired", _fire(1, WeaponRegistry.SKY_MORTAR, Vector3(-8, 0, 6)))
	for i: int in 100:
		who.note(&"weapon_fired", _fire(i % 4, WeaponRegistry.MACHINE_GUN, Vector3(float(i), 0, 0)))
		who.note(&"weapon_fired", _fire((i + 1) % 4, WeaponRegistry.AUTOCANNON, Vector3(0, 0, float(i))))
	assert_eq(who.attacker(_hit(2, WeaponRegistry.MINE, Vector3(12, 0, 4)), 4), 0,
		"mine attribution survives 100 rapid shots from other weapons")
	assert_eq(who.attacker(_hit(3, WeaponRegistry.SKY_MORTAR, Vector3(-8, 0, 6)), 4), 1,
		"sky mortar attribution survives 100 rapid shots from other weapons")
	who.note(&"round_start", {})
	assert_eq(who.attacker(_hit(2, WeaponRegistry.MINE, Vector3(12, 0, 4)), 4), -1,
		"round_start clears attribution")
