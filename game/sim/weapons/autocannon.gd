## `wpn:autocannon` (specs/game-design.md §6.1, T-010): hitscan rotary gatling on the left fender
## (`LeftMount`; one ray per shot, `±15°` aim-assist, `45 m` range, `3 dmg`, `0.12 s` cooldown,
## 40 rounds). Aggregates `hit_confirmed`
## via `DamageHull.queue_aggregated_damage`. Cosmetic tracers are rendered by `ProjectileView`; the
## barrel cluster spins on `weapon_fired` (`PodSpinner`).
## Public: `WeaponBase` interface.
class_name AutoCannonWeapon
extends WeaponBase

const MOUNT: String = "LeftMount"
## Front of the spinning barrel cluster of `autocannon.glb`, in `LeftMount` space.
const MUZZLE: Vector3 = Vector3(-0.144, 0.204, -0.67)


func _init() -> void:
	weapon_id = WeaponRegistry.AUTOCANNON


func max_ammo() -> int:
	return Tuning.get_int("weapons.autocannon_ammo")


func cooldown_s() -> float:
	return Tuning.get_float("weapons.autocannon_cooldown_s")


func try_fire(ctx: Dictionary) -> bool:
	return hitscan_fire(ctx, MOUNT, MUZZLE, Tuning.get_int("weapons.autocannon_damage"))


func build_pod_mesh() -> Node3D:
	return load_pod("AutoCannonPod", "autocannon.glb")
