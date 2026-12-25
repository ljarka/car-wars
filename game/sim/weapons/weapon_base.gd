## Abstract base for Standard Weapons (ADR 0008 plug-in registry, T-010/T-011).
## Public: `weapon_id`, `max_ammo() -> int`, `cooldown_s() -> float`, `try_fire(ctx) -> bool`,
## `step_projectile(entry, delta, pool) -> bool`, `build_pod_mesh() -> Node3D`; helpers for
## subclasses: `mount_origin(car, mount, muzzle)`, `load_pod(name, glb)`, `hitscan_fire(...)`,
## `guided_step(...)`.
class_name WeaponBase
extends RefCounted

const CAR_RENDER_LAYER: int = 2
const POD_DIR: String = "res://assets/generated/weapons/"
const HITSCAN_WORLD_MASK: int = 1
const HITSCAN_HIT_MASK: int = 1 | 2 | 4  # world | vehicles | props

var weapon_id: int = 0


func max_ammo() -> int:
	return 0


func cooldown_s() -> float:
	return 0.5


## Executes one shot on the authority. `ctx` keys: `slot`, `car`, `target_car`, `target_hull`,
## `target_slot`, `pool` (`ProjectilePool`), `authority`, `enemies` (car -> hull, T-059).
func try_fire(_ctx: Dictionary) -> bool:
	return false


## Flies one pooled projectile of this weapon for `delta` sim seconds (authority only). Returns
## true when the projectile is finished (the pool removes it); call `pool.detonate` to show a blast.
func step_projectile(_e: Dictionary, _delta: float, _pool: ProjectilePool) -> bool:
	return true


## Cosmetic weapon pod attached to `HoodMount` or `RoofMount` while equipped.
func build_pod_mesh() -> Node3D:
	return Node3D.new()


## World position of `mount` on `car` (fallback: above the car's nose / roof). `muzzle` is the
## pod's muzzle in mount space (model content of the generated pod), so shots leave the barrel.
static func mount_origin(car: ChassisPhysics, mount: String, muzzle: Vector3 = Vector3.ZERO) -> Vector3:
	var m: Node3D = car.get_node_or_null(mount) as Node3D
	if m != null:
		return m.global_transform * muzzle
	var nose: float = 1.3 if mount == "HoodMount" else 0.0
	return car.global_position - car.global_basis.z * nose + Vector3.UP * 0.9


## Shared missile / rocket flight: while `e.locked` and the target stays inside `seeker_deg` of
## the heading, turn toward it at `turn_rate_deg`/s (`sticky`: leaving the cone drops the lock
## for good — a Boost + hard turn shakes a Homing Missile). Then a swept move: car -> damage +
## knockback, world -> blast, `life_s` -> air burst. Returns true when finished.
func guided_step(e: Dictionary, delta: float, pool: ProjectilePool, seeker_deg: float,
		turn_rate_deg: float, sticky: bool, dmg: int, knock_mps: float, life_s: float) -> bool:
	var age: float = float(e["age_s"]) + delta
	e["age_s"] = age
	var pos: Vector3 = e["position"] as Vector3
	var vel: Vector3 = e["vel"] as Vector3
	var target: ChassisPhysics = pool.car(int(e["target"]))
	if bool(e["locked"]) and target != null and pool.is_alive(int(e["target"])):
		var to_t: Vector3 = (target.global_position + Vector3.UP * ProjectilePool.AIM_HEIGHT_M - pos)
		var dir: Vector3 = vel.normalized()
		var ang: float = dir.angle_to(to_t.normalized())
		if ang > deg_to_rad(seeker_deg):
			if sticky:
				e["locked"] = false
		elif ang > 1e-4:
			var t: float = minf(1.0, deg_to_rad(turn_rate_deg) * delta / ang)
			vel = dir.slerp(to_t.normalized(), t) * vel.length()
	elif sticky:
		e["locked"] = false
	e["vel"] = vel
	var res: Dictionary = pool.sweep(pos, pos + vel * delta, int(e["owner"]))
	e["position"] = res["pos"]
	if int(res["car"]) >= 0:
		var push: Vector3 = vel.normalized() * knock_mps + Vector3.UP * knock_mps * 0.35
		pool.hit_car(int(res["car"]), dmg, str(e.get("source", WeaponRegistry.weapon_ref(weapon_id))),
				res["pos"] as Vector3, push)
	if bool(res["hit"]) or age >= life_s:
		pool.detonate(e, res["pos"] as Vector3)
		return true
	return false


## Shared hitscan shot (Auto-Cannon, Machine Gun): one ray from the pod `muzzle` on `mount` with
## `±aim_ballistic_deg` aim-assist toward `target_car` (when in line of sight), `aim_ballistic_range_m`
## range; emits `weapon_fired` (cosmetic tracer) and queues aggregated `damage` on a car hit.
func hitscan_fire(ctx: Dictionary, mount_name: String, muzzle: Vector3, damage: int,
		use_aim_assist: bool = true) -> bool:
	var car: ChassisPhysics = ctx.get("car") as ChassisPhysics
	if car == null or not is_instance_valid(car):
		return false
	var slot: int = int(ctx.get("slot", 0))
	var mg_m: Node3D = car.find_child("mg_muzzle", true, false) as Node3D \
		if mount_name == "RightMount" else null
	var mount: Node3D = car.get_node_or_null(mount_name) as Node3D
	var origin: Vector3 = mg_m.global_position if mg_m != null else (
		mount.global_transform * muzzle if mount != null \
		else car.global_position - car.global_basis.z * 1.3 + Vector3.UP * 0.35)
	var up: Vector3 = car.global_basis.y.normalized()
	var body_h: float = Tuning.get_float("vehicles.%s.body_height_m" % car.vehicle_id)
	# Bumper-level ray height (~0.6-0.8 m above ground) so tall cars (Crusher) hit low cars & barrels.
	var ray_from: Vector3 = car.global_position + up * (0.18 - body_h * 0.5)
	var fwd: Vector3 = (-car.global_basis.z).normalized()
	var dir: Vector3 = fwd
	var space: PhysicsDirectSpaceState3D = car.get_world_3d().direct_space_state
	var target_car: ChassisPhysics = ctx.get("target_car") as ChassisPhysics
	if use_aim_assist and target_car != null and is_instance_valid(target_car):
		var target_pos: Vector3 = target_car.global_position + Vector3.UP * 0.1
		var los_q := PhysicsRayQueryParameters3D.create(ray_from, target_pos, HITSCAN_WORLD_MASK,
				[car.get_rid(), target_car.get_rid()])
		var has_los: bool = space.intersect_ray(los_q).is_empty()
		dir = AimAssist.ballistic_direction(ray_from, fwd, target_pos, Tuning.config, has_los)
	var range_m: float = Tuning.get_float("weapons.aim_ballistic_range_m")
	var enemies: Dictionary = ctx.get("enemies", {target_car: ctx.get("target_hull")})
	var muzzle_from: Vector3 = origin - up * (origin - ray_from).dot(up)
	var hit: Dictionary = _best_hitscan(space, ray_from, muzzle_from, dir, range_m, car.get_rid(), enemies)
	var end_pos: Vector3 = (hit["position"] as Vector3) if not hit.is_empty() \
		else (origin + dir * range_m)
	var auth: Node = ctx.get("authority", Authority) as Node
	auth.emit(&"weapon_fired", {
		"player_slot": slot, "weapon_id": weapon_id, "origin": origin, "dir": dir,
		"target_pos": end_pos, "proj_id": 0,
	})
	if not hit.is_empty():
		var col: Object = hit.get("collider")
		var target_hull: DamageHull = enemies.get(col) as DamageHull
		if target_hull != null:
			target_hull.queue_aggregated_damage(damage, WeaponRegistry.weapon_ref(weapon_id),
					hit["position"] as Vector3)
		elif col != null and col.has_method(&"apply_prop_damage"):
			col.call(&"apply_prop_damage", damage, WeaponRegistry.weapon_ref(weapon_id))
	return true


## Casts from both the gun muzzle line and the car centreline (at bumper height) so tracers from
## offset fender mounts never visually pass through barrels or narrow targets.
static func _best_hitscan(space: PhysicsDirectSpaceState3D, center_from: Vector3,
		muzzle_from: Vector3, dir: Vector3, range_m: float, self_rid: RID,
		enemies: Dictionary) -> Dictionary:
	var c_q := PhysicsRayQueryParameters3D.create(center_from, center_from + dir * range_m,
			HITSCAN_HIT_MASK, [self_rid])
	c_q.hit_from_inside = true
	var c_hit: Dictionary = space.intersect_ray(c_q)
	if _is_damageable_hit(c_hit, enemies):
		return c_hit
	if muzzle_from.distance_squared_to(center_from) > 0.01:
		var m_q := PhysicsRayQueryParameters3D.create(muzzle_from, muzzle_from + dir * range_m,
				HITSCAN_HIT_MASK, [self_rid])
		m_q.hit_from_inside = true
		var m_hit: Dictionary = space.intersect_ray(m_q)
		if _is_damageable_hit(m_hit, enemies):
			return m_hit
	return c_hit


static func _is_damageable_hit(hit: Dictionary, enemies: Dictionary) -> bool:
	if hit.is_empty():
		return false
	var col: Object = hit.get("collider")
	return col != null and (enemies.has(col) or col.has_method(&"apply_prop_damage"))


## Pod helper: instances a generated weapon pod (`assets/generated/weapons/<file>.glb`, built by
## `tools/assets/weapons`; base plate at y = 0 rests on the mount, barrels face -Z) on the car
## render layer (the blob-shadow decal never lands on it).
## A pod whose model has a `spin` node also gets a `PodSpinner` child named `Spinner`.
static func load_pod(pod_name: String, glb_file: String) -> Node3D:
	var scene: PackedScene = load(POD_DIR + glb_file) as PackedScene
	var root: Node3D = scene.instantiate() as Node3D if scene != null else Node3D.new()
	root.name = pod_name
	_set_layers(root)
	if root.find_child("spin", true, false) != null:
		var spinner := PodSpinner.new()
		spinner.name = "Spinner"
		root.add_child(spinner)
	return root


static func _set_layers(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = CAR_RENDER_LAYER
	for child: Node in node.get_children():
		_set_layers(child)
