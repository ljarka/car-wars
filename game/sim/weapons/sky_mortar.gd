## `wpn:sky_mortar` (specs/game-design.md §6.1, T-011): a shell from the trunk rises to
## `sky_mortar_apex_m` and falls on the opponent's **predicted** position (lead from velocity) plus
## uniform scatter in a `sky_mortar_scatter_m` disc (`ProjectilePool.rng`, match seed). The landing
## point travels in `weapon_fired.target_pos`, so Host and Guest both draw the warning ring
## (`OrdnanceFx`) `sky_mortar_warning_s` before impact. Blast: `sky_mortar_damage` + upward
## `sky_mortar_blast_impulse` to every car within `sky_mortar_blast_radius_m`. Maths: `MortarMath`.
## Public: `WeaponBase` interface.
extends WeaponBase

const WORLD_MASK: int = 1
## Mouth of the upright tube of `sky_mortar.glb`, in `TrunkMount` space.
const MUZZLE: Vector3 = Vector3(0.0, 0.50, -0.027)
const NO_TARGET_RANGE_M: float = 25.0


func _init() -> void:
	weapon_id = WeaponRegistry.SKY_MORTAR


func max_ammo() -> int:
	return Tuning.get_int("weapons.sky_mortar_ammo")


func cooldown_s() -> float:
	return Tuning.get_float("weapons.sky_mortar_cooldown_s")


func try_fire(ctx: Dictionary) -> bool:
	var car: ChassisPhysics = ctx.get("car") as ChassisPhysics
	var pool: ProjectilePool = ctx.get("pool") as ProjectilePool
	if car == null or not is_instance_valid(car) or pool == null:
		return false
	var slot: int = int(ctx.get("slot", 0))
	var target_slot: int = int(ctx.get("target_slot", -1))
	var origin: Vector3 = mount_origin(car, "TrunkMount", MUZZLE)
	var flight: float = Tuning.get_float("weapons.sky_mortar_flight_s")
	var target: ChassisPhysics = pool.car(target_slot)
	var scatter_vec: Vector3 = Vector3.ZERO
	var has_target: bool = target != null and pool.is_alive(target_slot) and _flat_dist(
			car.global_position, target.global_position) <= Tuning.get_float("weapons.sky_mortar_range_m")
	var land: Vector3
	if has_target:
		scatter_vec = MortarMath.scatter(pool.rng, Tuning.get_float("weapons.sky_mortar_scatter_m"))
		land = MortarMath.predict(target.global_position, target.linear_velocity, flight) + scatter_vec
	else:
		var fwd: Vector3 = -car.global_basis.z
		land = car.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * NO_TARGET_RANGE_M
	land = _ground(car, land)
	var pid: int = pool.spawn(WeaponRegistry.PROJ_SHELL, slot, origin, Vector3.UP, {
		"origin": origin, "land": land, "flight": flight,
		"apex": Tuning.get_float("weapons.sky_mortar_apex_m"),
		"target_slot": target_slot, "has_target": has_target, "scatter": scatter_vec,
		"warning_s": Tuning.get_float("weapons.sky_mortar_warning_s"),
	})
	var auth: Node = ctx.get("authority", Authority) as Node
	auth.emit(&"weapon_fired", {
		"player_slot": slot, "weapon_id": weapon_id, "origin": origin, "dir": Vector3.UP,
		"target_pos": land, "proj_id": pid,
	})
	return true


func step_projectile(e: Dictionary, delta: float, pool: ProjectilePool) -> bool:
	var age: float = float(e["age_s"]) + delta
	e["age_s"] = age
	var flight: float = float(e["flight"])
	var lock_at: float = maxf(0.0, flight - float(e.get("warning_s", 0.55)))
	if bool(e.get("has_target", false)) and age < lock_at:
		var t_slot: int = int(e.get("target_slot", -1))
		var target: ChassisPhysics = pool.car(t_slot)
		if target != null and pool.is_alive(t_slot):
			var desired: Vector3 = MortarMath.predict(target.global_position,
					target.linear_velocity, maxf(0.0, flight - age)) + (e["scatter"] as Vector3)
			desired = _ground(target, desired)
			e["land"] = (e["land"] as Vector3).lerp(desired, clampf(delta * 10.0, 0.0, 1.0))
	var prev: Vector3 = e["position"] as Vector3
	var next: Vector3 = MortarMath.shell_position(e["origin"] as Vector3, e["land"] as Vector3,
			float(e["apex"]), age, flight)
	e["vel"] = (next - prev) / maxf(delta, 1e-4)
	if age > flight * 0.5:  # falling: a roof, pillar or car in the way sets it off early
		var res: Dictionary = pool.sweep(prev, next, -1)
		if bool(res["hit"]):
			_explode(e, pool, res["pos"] as Vector3)
			return true
	e["position"] = next
	if age >= flight:
		_explode(e, pool, e["land"] as Vector3)
		return true
	return false


func build_pod_mesh() -> Node3D:
	return load_pod("SkyMortarPod", "sky_mortar.glb")


func _explode(e: Dictionary, pool: ProjectilePool, pos: Vector3) -> void:
	pool.blast(pos, Tuning.get_float("weapons.sky_mortar_blast_radius_m"),
			Tuning.get_int("weapons.sky_mortar_damage"), WeaponRegistry.weapon_ref(weapon_id),
			Tuning.get_float("weapons.sky_mortar_blast_impulse"), int(e["owner"]))
	pool.detonate(e, pos)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Drops `p` onto the arena floor (world layer) so the ring and blast sit on the ground.
static func _ground(car: ChassisPhysics, p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 12.0, p + Vector3.DOWN * 12.0,
			WORLD_MASK, [car.get_rid()])
	var hit: Dictionary = car.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector3) if not hit.is_empty() else Vector3(p.x, 0.0, p.z)
