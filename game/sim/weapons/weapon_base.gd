## Abstract base for Standard Weapons (ADR 0008 plug-in registry, T-010/T-011).
## Public: `weapon_id`, `max_ammo() -> int`, `cooldown_s() -> float`, `try_fire(ctx) -> bool`,
## `step_projectile(entry, delta, pool) -> bool`, `build_pod_mesh() -> Node3D`; helpers for
## subclasses: `mount_origin(car, mount)`, `guided_step(...)`.
class_name WeaponBase
extends RefCounted

const CAR_RENDER_LAYER: int = 2

var weapon_id: int = 0


func max_ammo() -> int:
	return 0


func cooldown_s() -> float:
	return 0.5


## Executes one shot on the authority. `ctx` keys: `slot`, `car`, `target_car`, `target_hull`,
## `target_slot`, `pool` (`ProjectilePool`), `authority`.
func try_fire(_ctx: Dictionary) -> bool:
	return false


## Flies one pooled projectile of this weapon for `delta` sim seconds (authority only). Returns
## true when the projectile is finished (the pool removes it); call `pool.detonate` to show a blast.
func step_projectile(_e: Dictionary, _delta: float, _pool: ProjectilePool) -> bool:
	return true


## Cosmetic weapon pod attached to `HoodMount` or `RoofMount` while equipped.
func build_pod_mesh() -> Node3D:
	return Node3D.new()


## World position of `mount` on `car` (fallback: above the car's nose / roof).
static func mount_origin(car: ChassisPhysics, mount: String) -> Vector3:
	var m: Node3D = car.get_node_or_null(mount) as Node3D
	if m != null:
		return m.global_position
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
		pool.hit_car(int(res["car"]), dmg, WeaponRegistry.weapon_ref(weapon_id),
				res["pos"] as Vector3, push)
	if bool(res["hit"]) or age >= life_s:
		pool.detonate(e, res["pos"] as Vector3)
		return true
	return false


## Pod helper: a box (+ optional tubes) mesh tree on the car render layer.
static func make_pod(pod_name: String, size: Vector3, color: Color, tubes: Array[Vector3],
		tube_radius: float, tube_len: float) -> Node3D:
	var root := Node3D.new()
	root.name = pod_name
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.6
	mat.roughness = 0.4
	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = size
	bmesh.material = mat
	body.mesh = bmesh
	body.layers = CAR_RENDER_LAYER
	root.add_child(body)
	var tmesh := CylinderMesh.new()
	tmesh.top_radius = tube_radius
	tmesh.bottom_radius = tube_radius
	tmesh.height = tube_len
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = color.darkened(0.45)
	tmesh.material = tmat
	for offset: Vector3 in tubes:
		var tube := MeshInstance3D.new()
		tube.mesh = tmesh
		tube.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		tube.position = offset
		tube.layers = CAR_RENDER_LAYER
		root.add_child(tube)
	return root
