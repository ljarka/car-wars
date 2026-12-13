## KayKit Platformer Pack collider specs and knockable `RigidBody3D` props (cones & beach balls).
## Keeps `ArenaDecor` well under the 300-line cap (ADR 0008).
## Public (static): `is_knockable(path) -> bool`, `spawn_knockable(holder, d)`, `colliders(stem) -> Array`.
class_name KaykitProps
extends RefCounted

const LAYER_WORLD: int = 1
const LAYER_VEHICLES: int = 2
const LAYER_PROPS: int = 4


static func is_knockable(path: String) -> bool:
	if not path.contains("kaykit_platformer/"):
		return false
	var stem: String = path.get_file().get_basename()
	return stem.begins_with("cone_") or stem.begins_with("ball_")


static func spawn_knockable(holder: Node3D, d: Dictionary) -> void:
	var path: String = str(d["scene"])
	var res: PackedScene = load(path) as PackedScene
	if res == null:
		return
	var pos: Vector3 = LayoutSchema.vec3(d["pos"])
	var raw_sc: Variant = d.get("scale", 1.0)
	var sc: Vector3 = LayoutSchema.vec3(raw_sc) if raw_sc is Array else Vector3.ONE * float(raw_sc)
	var is_ball: bool = path.get_file().get_basename().begins_with("ball_")
	var body := RigidBody3D.new()
	body.collision_layer = LAYER_PROPS
	body.collision_mask = LAYER_WORLD | LAYER_VEHICLES | LAYER_PROPS
	body.mass = 12.0 if is_ball else 5.0
	body.linear_damp = 0.6 if is_ball else 0.3
	body.angular_damp = 0.5 if is_ball else 0.3
	body.rotation_degrees.y = float(d.get("yaw_deg", 0.0))
	var col := CollisionShape3D.new()
	var vis: Node3D = res.instantiate() as Node3D
	vis.scale = sc
	if is_ball:
		body.position = pos
		var sph := SphereShape3D.new()
		sph.radius = maxf(sc.x, sc.z)
		col.shape = sph
	else:
		var half_h: float = 0.325 * sc.y
		body.position = pos + Vector3(0.0, half_h, 0.0)
		body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		body.center_of_mass = Vector3(0.0, -0.18 * sc.y, 0.0)
		vis.position = Vector3(0.0, -half_h, 0.0)
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.25 * maxf(sc.x, sc.z)
		cyl.height = 0.65 * sc.y
		col.shape = cyl
	body.add_child(col)
	body.add_child(vis)
	holder.add_child(body)


## Exact local-space colliders measured from `kaykit_platformer/*.gltf` AABBs (all 4 colours).
## Arches / finish gantries / U-pipes get solid legs so the middle stays drivable while posts are solid.
static func colliders(stem: String) -> Array:
	if stem.begins_with("arch_wide"):
		return [["box", Vector3(0.65, 3.8, 0.75), Vector3(-2.55, 1.9, 0.0)],
			["box", Vector3(0.65, 3.8, 0.75), Vector3(2.55, 1.9, 0.0)]]
	if stem.begins_with("arch_tall"):
		return [["box", Vector3(0.65, 4.7, 0.75), Vector3(-1.55, 2.35, 0.0)],
			["box", Vector3(0.65, 4.7, 0.75), Vector3(1.55, 2.35, 0.0)]]
	if stem == "signage_finish_wide":
		return [["box", Vector3(0.5, 4.2, 0.5), Vector3(-4.45, 2.1, 0.05)],
			["box", Vector3(0.5, 4.2, 0.5), Vector3(4.45, 2.1, 0.05)]]
	if stem.begins_with("pipe_180"):
		return [["cyl", 1.0, 2.8, Vector3(0.0, 1.4, 0.0)], ["cyl", 1.0, 2.8, Vector3(0.0, 1.4, 4.0)]]
	const SINGLE: Array = [
		["railing_straight_padded", "box", Vector3(2.0, 1.2, 0.6), Vector3(0.0, 0.6, -0.8)],
		["railing_corner_padded", "box", Vector3(2.1, 1.2, 2.1), Vector3(-0.05, 0.6, -0.05)],
		["barrier_4x1x2", "box", Vector3(4.0, 2.0, 1.0), Vector3(0.0, 1.0, 0.0)],
		["platform_decorative_2x2x2", "box", Vector3(2.0, 2.0, 2.0), Vector3(0.0, 1.0, 0.0)],
		["pipe_end", "cyl", 1.2, 1.0, Vector3(0.0, 0.5, 0.0)],
		["pipe_straight", "cyl", 1.0, 2.0, Vector3(0.0, 1.0, 0.0)],
		["chest_large", "box", Vector3(1.85, 0.8, 2.11), Vector3(0.0, 0.24, 0.32)],
		["chest", "box", Vector3(1.2, 0.89, 1.68), Vector3(0.0, 0.25, 0.25)],
		["flag_", "cyl", 0.3, 2.5, Vector3(0.0, 1.25, 0.0)],
		["signage_arrow_stand", "box", Vector3(1.0, 2.0, 0.4), Vector3(0.0, 1.0, 0.08)],
		["signage_arrows_", "box", Vector3(5.4, 1.5, 0.68), Vector3(0.0, 0.75, 0.07)],
		["pillar_2x2x8", "box", Vector3(1.6, 8.0, 1.6), Vector3(0.0, 4.0, 0.0)],
		["structure_B", "box", Vector3(2.0, 1.1, 2.0), Vector3(0.0, 0.55, 0.0)],
		["structure_C", "box", Vector3(1.8, 2.0, 1.8), Vector3(0.0, 1.0, 0.0)],
		["safetynet_6x2x1", "box", Vector3(6.0, 1.0, 2.0), Vector3(0.0, 0.5, 0.0)],
		["hammer_large", "cyl", 0.55, 4.0, Vector3(0.0, 2.0, 0.0)],
		["cannon_base", "box", Vector3(2.6, 2.5, 2.4), Vector3(0.0, 1.25, 0.3)],
		["lever_floor_base", "box", Vector3(0.8, 1.4, 1.2), Vector3(0.0, 0.6, 0.0)],
		["bomb_A", "cyl", 0.4, 1.0, Vector3(0.0, 0.1, 0.0)],
	]
	for p: Array in SINGLE:
		if stem.begins_with(str(p[0])):
			return [p.slice(1)]
	return []
