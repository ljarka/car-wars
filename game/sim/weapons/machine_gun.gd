## `wpn:machine_gun` (specs/game-design.md §6.1, weapon look pass): hitscan heavy machine gun on a
## pintle at the front-right fender (`RightMount`). Same aim-assist and range as the Auto-Cannon
## (`WeaponBase.hitscan_fire`), lighter rounds, more of them (`weapons.machine_gun_*`). Hits are
## aggregated like the Auto-Cannon's. Public: `WeaponBase` interface.
extends WeaponBase

const MOUNT: String = "RightMount"
## Flash hider of `machine_gun.glb`, in `RightMount` space.
const MUZZLE: Vector3 = Vector3(0.0, 0.285, -0.9)


func _init() -> void:
	weapon_id = WeaponRegistry.MACHINE_GUN


func max_ammo() -> int:
	return Tuning.get_int("weapons.machine_gun_ammo")


func cooldown_s() -> float:
	return Tuning.get_float("weapons.machine_gun_cooldown_s")


func try_fire(ctx: Dictionary) -> bool:
	return hitscan_fire(ctx, MOUNT, MUZZLE, Tuning.get_int("weapons.machine_gun_damage"), false)


func build_pod_mesh() -> Node3D:
	return load_pod("MachineGunPod", "machine_gun.glb")
