## `wpn:mine` (specs/game-design.md §6.1, T-010): drops a Proximity Mine behind the car into
## `ProjectilePool` (`0.6 s` arm on `SimClock`, `3.8 m` trigger, `25 s` lifetime, max 3 active per
## player, `30 dmg` + skyward launch).
## Public: `WeaponBase` interface.
class_name ProximityMineWeapon
extends WeaponBase

const WORLD_MASK: int = 1
const DROP_BEHIND_M: float = 2.2


func _init() -> void:
	weapon_id = WeaponRegistry.MINE


func max_ammo() -> int:
	return Tuning.get_int("weapons.mine_ammo")


func cooldown_s() -> float:
	return Tuning.get_float("weapons.mine_cooldown_s")


func try_fire(ctx: Dictionary) -> bool:
	var car: ChassisPhysics = ctx.get("car") as ChassisPhysics
	var pool: ProjectilePool = ctx.get("pool") as ProjectilePool
	if car == null or not is_instance_valid(car) or pool == null:
		return false
	var slot: int = int(ctx.get("slot", 0))
	var back: Vector3 = car.global_basis.z.normalized()
	var drop_pos: Vector3 = car.global_position + back * DROP_BEHIND_M
	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var ground_q := PhysicsRayQueryParameters3D.create(
			drop_pos + Vector3.UP * 1.5, drop_pos + Vector3.DOWN * 4.0, WORLD_MASK, [car.get_rid()])
	var hit: Dictionary = space.intersect_ray(ground_q)
	if not hit.is_empty():
		drop_pos = (hit["position"] as Vector3) + Vector3.UP * 0.14
	var mine_id: int = pool.spawn_mine(slot, drop_pos)
	var auth: Node = ctx.get("authority", Authority) as Node
	auth.emit(&"weapon_fired", {
		"player_slot": slot, "weapon_id": weapon_id, "origin": drop_pos, "dir": back,
		"target_pos": drop_pos, "proj_id": mine_id,
	})
	return true


func build_pod_mesh() -> Node3D:
	return load_pod("MinePod", "mine_dropper.glb")
