## `wpn:autocannon` (specs/game-design.md §6.1, T-010): hitscan twin gatling (one ray per shot,
## `±15°` aim-assist, `45 m` range, `3 dmg`, `0.12 s` cooldown, 40 rounds). Aggregates `hit_confirmed`
## via `DamageHull.queue_aggregated_damage`. Cosmetic tracers are rendered by `ProjectileView`.
## Public: `WeaponBase` interface.
class_name AutoCannonWeapon
extends WeaponBase

const WORLD_MASK: int = 1
const HIT_MASK: int = 1 | 2 | 4  # world | vehicles | props
## Muzzle brakes of the twin barrels of `autocannon.glb`, in `HoodMount` space.
const MUZZLE: Vector3 = Vector3(0.0, 0.22, -0.95)


func _init() -> void:
	weapon_id = WeaponRegistry.AUTOCANNON


func max_ammo() -> int:
	return Tuning.get_int("weapons.autocannon_ammo")


func cooldown_s() -> float:
	return Tuning.get_float("weapons.autocannon_cooldown_s")


func try_fire(ctx: Dictionary) -> bool:
	var car: ChassisPhysics = ctx.get("car") as ChassisPhysics
	if car == null or not is_instance_valid(car):
		return false
	var slot: int = int(ctx.get("slot", 0))
	var mount: Node3D = car.get_node_or_null("HoodMount") as Node3D
	var origin: Vector3 = mount.global_transform * MUZZLE if mount != null \
		else car.global_position - car.global_basis.z * 1.3 + Vector3.UP * 0.35
	var fwd: Vector3 = (-car.global_basis.z).normalized()
	var dir: Vector3 = fwd
	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var target_car: ChassisPhysics = ctx.get("target_car") as ChassisPhysics
	if target_car != null and is_instance_valid(target_car):
		var target_pos: Vector3 = target_car.global_position + Vector3.UP * 0.3
		var los_q := PhysicsRayQueryParameters3D.create(origin, target_pos, WORLD_MASK,
				[car.get_rid(), target_car.get_rid()])
		var has_los: bool = space.intersect_ray(los_q).is_empty()
		dir = AimAssist.ballistic_direction(origin, fwd, target_pos, Tuning.config, has_los)
	var range_m: float = Tuning.get_float("weapons.aim_ballistic_range_m")
	var shot_q := PhysicsRayQueryParameters3D.create(origin, origin + dir * range_m, HIT_MASK,
			[car.get_rid()])
	var hit: Dictionary = space.intersect_ray(shot_q)
	var auth: Node = ctx.get("authority", Authority) as Node
	auth.emit(&"weapon_fired", {
		"player_slot": slot, "weapon_id": weapon_id, "origin": origin, "dir": dir,
		"target_pos": origin + dir * range_m, "proj_id": 0,
	})
	if not hit.is_empty():
		var collider: Object = hit.get("collider")
		var target_hull: DamageHull = ctx.get("target_hull") as DamageHull
		if collider == target_car and target_hull != null:
			target_hull.queue_aggregated_damage(
					Tuning.get_int("weapons.autocannon_damage"),
					WeaponRegistry.weapon_ref(weapon_id), hit["position"] as Vector3)
	return true


func build_pod_mesh() -> Node3D:
	return load_pod("AutoCannonPod", "autocannon.glb")
