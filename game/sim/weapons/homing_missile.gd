## `wpn:homing_missile` (specs/game-design.md §6.1, T-011): fired from the roof along the car's
## heading; locks at launch when the opponent is inside the `±weapons.aim_homing_deg` cone within
## `homing_lock_range_m` with clear line of sight, then turns at `homing_turn_rate_deg`/s. Leaving
## the seeker cone (Boost + hard turn) drops the lock for good; unlocked it flies straight.
## While locked the target's `MISSILE_LOCKED_WARNING` snapshot flag is set (`ProjectilePool`).
## Hit: `homing_damage` + `homing_knockback_mps`. Smoke trail: `ProjectileView`.
## Public: `WeaponBase` interface.
extends WeaponBase

const WORLD_MASK: int = 1


func _init() -> void:
	weapon_id = WeaponRegistry.HOMING_MISSILE


func max_ammo() -> int:
	return Tuning.get_int("weapons.homing_ammo")


func cooldown_s() -> float:
	return Tuning.get_float("weapons.homing_cooldown_s")


func try_fire(ctx: Dictionary) -> bool:
	var car: ChassisPhysics = ctx.get("car") as ChassisPhysics
	var pool: ProjectilePool = ctx.get("pool") as ProjectilePool
	if car == null or not is_instance_valid(car) or pool == null:
		return false
	var slot: int = int(ctx.get("slot", 0))
	var target_slot: int = int(ctx.get("target_slot", -1))
	var fwd3: Vector3 = -car.global_basis.z
	var fwd: Vector3 = Vector3(fwd3.x, 0.0, fwd3.z).normalized()
	var origin: Vector3 = mount_origin(car, "RoofMount") + fwd * 0.6
	var range_m: float = Tuning.get_float("weapons.homing_lock_range_m")
	var aim: Vector3 = origin + fwd * range_m
	var locked: bool = false
	var target: ChassisPhysics = pool.car(target_slot)
	if target != null and pool.is_alive(target_slot):
		var tp: Vector3 = target.global_position + Vector3.UP * ProjectilePool.AIM_HEIGHT_M
		var los_q := PhysicsRayQueryParameters3D.create(origin, tp, WORLD_MASK,
				[car.get_rid(), target.get_rid()])
		var los: bool = car.get_world_3d().direct_space_state.intersect_ray(los_q).is_empty()
		locked = los and AimAssist.in_cone(origin, fwd, tp,
				Tuning.get_float("weapons.aim_homing_deg"), range_m)
		if locked:
			aim = tp
	var vel: Vector3 = fwd * Tuning.get_float("weapons.homing_speed_mps")
	var pid: int = pool.spawn(WeaponRegistry.PROJ_MISSILE, slot, origin, vel,
			{"target": target_slot, "locked": locked})
	var auth: Node = ctx.get("authority", Authority) as Node
	auth.emit(&"weapon_fired", {
		"player_slot": slot, "weapon_id": weapon_id, "origin": origin, "dir": fwd,
		"target_pos": aim, "proj_id": pid,
	})
	return true


func step_projectile(e: Dictionary, delta: float, pool: ProjectilePool) -> bool:
	return guided_step(e, delta, pool, Tuning.get_float("weapons.aim_homing_deg"),
			Tuning.get_float("weapons.homing_turn_rate_deg"), true,
			Tuning.get_int("weapons.homing_damage"), Tuning.get_float("weapons.homing_knockback_mps"),
			Tuning.get_float("weapons.homing_lifetime_s"))


func build_pod_mesh() -> Node3D:
	var tubes: Array[Vector3] = [Vector3(-0.13, 0.0, -0.05), Vector3(0.13, 0.0, -0.05)]
	return make_pod("HomingPod", Vector3(0.5, 0.2, 0.62), Color(0.62, 0.6, 0.56), tubes, 0.09, 0.66)
