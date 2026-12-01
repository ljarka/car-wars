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
	var root := Node3D.new()
	root.name = "MinePod"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.22, 0.2)
	mat.metallic = 0.5
	mat.roughness = 0.45
	var rack := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(0.5, 0.14, 0.42)
	rmesh.material = mat
	rack.mesh = rmesh
	rack.layers = CAR_RENDER_LAYER
	root.add_child(rack)
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(1.0, 0.35, 0.08)
	accent.emission_enabled = true
	accent.emission = Color(1.0, 0.3, 0.05)
	accent.emission_energy_multiplier = 1.5
	var disc := MeshInstance3D.new()
	var dmesh := CylinderMesh.new()
	dmesh.top_radius = 0.18
	dmesh.bottom_radius = 0.2
	dmesh.height = 0.08
	dmesh.material = accent
	disc.mesh = dmesh
	disc.position = Vector3(0.0, 0.09, 0.0)
	disc.layers = CAR_RENDER_LAYER
	root.add_child(disc)
	return root
