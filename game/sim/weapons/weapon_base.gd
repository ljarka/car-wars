## Abstract base for Standard Weapons (ADR 0008 plug-in registry, T-010).
## Public: `weapon_id`, `max_ammo() -> int`, `cooldown_s() -> float`, `try_fire(ctx) -> bool`,
## `build_pod_mesh() -> Node3D`.
class_name WeaponBase
extends RefCounted

var weapon_id: int = 0


func max_ammo() -> int:
	return 0


func cooldown_s() -> float:
	return 0.5


## Executes one shot on the authority. `ctx` keys: `slot`, `car`, `target_car`, `target_hull`,
## `pool` (`ProjectilePool`), `world` (`Node3D`), `sim_clock` (`SimClock`).
func try_fire(_ctx: Dictionary) -> bool:
	return false


## Cosmetic weapon pod attached to `HoodMount` or `RoofMount` while equipped.
func build_pod_mesh() -> Node3D:
	return Node3D.new()
