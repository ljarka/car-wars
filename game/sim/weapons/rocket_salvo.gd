## `wpn:rocket_salvo` (specs/game-design.md §6.1 & §2.3, T-011): one shot = a pack of
## `rocket_salvo_count` fast rockets from the hood, aim-assisted like ballistic weapons (`±15°`,
## `45 m`, LOS) and fanned by `rocket_salvo_spread_deg`. Each rocket micro-homes (non-sticky) at
## `rocket_salvo_turn_rate_deg`/s while the opponent is inside `±rocket_salvo_homing_deg`.
## Hit: `rocket_salvo_damage` each + `rocket_salvo_knockback_mps`. Ammo counts salvos. Entry keys
## `damage`, `seeker_deg`, `turn_deg`, `source` override the tuning (Viper's Swarm Storm, T-014).
## Public: `WeaponBase` interface.
extends WeaponBase

const WORLD_MASK: int = 1
## Front of the middle tube row of `rocket_salvo.glb`, in `HoodMount` space.
const MUZZLE: Vector3 = Vector3(0.0, 0.36, -0.19)
const SIDE_OFFSET_M: float = 0.14


func _init() -> void:
	weapon_id = WeaponRegistry.ROCKET_SALVO


func max_ammo() -> int:
	return Tuning.get_int("weapons.rocket_salvo_ammo")


func cooldown_s() -> float:
	return Tuning.get_float("weapons.rocket_salvo_cooldown_s")


func try_fire(ctx: Dictionary) -> bool:
	var car: ChassisPhysics = ctx.get("car") as ChassisPhysics
	var pool: ProjectilePool = ctx.get("pool") as ProjectilePool
	if car == null or not is_instance_valid(car) or pool == null:
		return false
	var slot: int = int(ctx.get("slot", 0))
	var target_slot: int = int(ctx.get("target_slot", -1))
	var fwd3: Vector3 = -car.global_basis.z
	var fwd: Vector3 = Vector3(fwd3.x, 0.0, fwd3.z).normalized()
	var origin: Vector3 = mount_origin(car, "HoodMount", MUZZLE)
	var dir: Vector3 = fwd
	var target: ChassisPhysics = pool.car(target_slot)
	if target != null and pool.is_alive(target_slot):
		var tp: Vector3 = target.global_position + Vector3.UP * ProjectilePool.AIM_HEIGHT_M
		var los_q := PhysicsRayQueryParameters3D.create(origin, tp, WORLD_MASK,
				[car.get_rid(), target.get_rid()])
		var los: bool = car.get_world_3d().direct_space_state.intersect_ray(los_q).is_empty()
		dir = AimAssist.ballistic_direction(origin, fwd, tp, Tuning.config, los)
	var n: int = maxi(1, Tuning.get_int("weapons.rocket_salvo_count"))
	var spread: float = deg_to_rad(Tuning.get_float("weapons.rocket_salvo_spread_deg"))
	var speed: float = Tuning.get_float("weapons.rocket_salvo_speed_mps")
	var side: Vector3 = fwd.cross(Vector3.UP).normalized()
	var first_id: int = 0
	for i: int in n:
		var k: float = float(i) - float(n - 1) * 0.5
		var rdir: Vector3 = dir.rotated(Vector3.UP, k * spread)
		var pid: int = pool.spawn(WeaponRegistry.PROJ_ROCKET, slot, origin + side * k * SIDE_OFFSET_M,
				rdir * speed, {"target": target_slot, "locked": true})
		if first_id == 0:
			first_id = pid
	var auth: Node = ctx.get("authority", Authority) as Node
	auth.emit(&"weapon_fired", {
		"player_slot": slot, "weapon_id": weapon_id, "origin": origin, "dir": dir,
		"target_pos": origin + dir * Tuning.get_float("weapons.aim_ballistic_range_m"),
		"proj_id": first_id,
	})
	return true


func step_projectile(e: Dictionary, delta: float, pool: ProjectilePool) -> bool:
	return guided_step(e, delta, pool,
			float(e.get("seeker_deg", Tuning.get_float("weapons.rocket_salvo_homing_deg"))),
			float(e.get("turn_deg", Tuning.get_float("weapons.rocket_salvo_turn_rate_deg"))), false,
			int(e.get("damage", Tuning.get_int("weapons.rocket_salvo_damage"))),
			Tuning.get_float("weapons.rocket_salvo_knockback_mps"),
			Tuning.get_float("weapons.rocket_salvo_lifetime_s"))


func build_pod_mesh() -> Node3D:
	return load_pod("RocketSalvoPod", "rocket_salvo.glb")
