## Arena scenery placement, playable-area colliders, visual ground roads/markings, and rooftop
## helipad corner beacons (split from `ArenaBuilder` to stay well under the 300-line cap).
## Public (static): `place_scenery(root, items, anim)`, `build_roads(root, roads)`,
## `add_rooftop_beacons(root, anim)`.
class_name ArenaDecor
extends RefCounted

const LAYER_WORLD: int = 1
const PLAYABLE_COLLIDER_BOUND_M: float = 84.0
const NOISE_TEX: String = "res://assets/generated/textures/surface_noise.png"
const ROAD_SHADER: String = "res://assets/look/road_surface.gdshader"
## Road strip heights over the ground: lift + idx * step, capped below `PickupPad.BASE_HEIGHT_M`.
const ROAD_LIFT_M: float = 0.008
const ROAD_STEP_M: float = 0.0022
const ROAD_MAX_M: float = 0.038
## Primitive colliders (local-space before `node.scale`) for solid playable-area scenery.
const SCENERY_COLLIDERS: Dictionary = {
	"farm_kit/silo.glb": ["cyl", 2.4, 14.0, Vector3(0.0, 7.0, 0.0)],
	"farm_kit/windmill.glb": ["cyl", 1.35, 12.5, Vector3(0.0, 6.25, 0.0)],
	"foliage/oak_tree.glb": ["cyl", 0.65, 5.5, Vector3(0.0, 2.75, 0.0)],
	"foliage/pine_tree.glb": ["cyl", 0.55, 6.0, Vector3(0.0, 3.0, 0.0)],
	"quaternius_trees/oak_a.glb": ["cyl", 0.55, 5.5, Vector3(0.0, 2.75, 0.0)],
	"quaternius_trees/oak_b.glb": ["cyl", 0.55, 5.5, Vector3(0.0, 2.75, 0.0)],
	"quaternius_trees/birch_a.glb": ["cyl", 0.45, 5.5, Vector3(0.0, 2.75, 0.0)],
	"quaternius_trees/pine_a.glb": ["cyl", 0.50, 6.0, Vector3(0.0, 3.0, 0.0)],
	"quaternius_trees/pine_b.glb": ["cyl", 0.50, 6.0, Vector3(0.0, 3.0, 0.0)],
	"jagobo_elms/elm_a.glb": ["cyl", 0.50, 6.0, Vector3(0.0, 3.0, 0.0)],
	"jagobo_elms/elm_b.glb": ["cyl", 0.55, 6.5, Vector3(0.0, 3.25, 0.0)],
	"foliage/joshua_tree.glb": ["cyl", 0.5, 5.0, Vector3(0.0, 2.5, 0.0)],
	"arena_kit/saguaro_a.glb": ["cyl", 0.38, 5.5, Vector3(0.0, 2.75, 0.0)],
	"arena_kit/saguaro_b.glb": ["cyl", 0.38, 6.0, Vector3(0.0, 3.0, 0.0)],
	"arena_kit/saguaro_c.glb": ["cyl", 0.38, 5.0, Vector3(0.0, 2.5, 0.0)],
	"arena_kit/billboard.glb": ["box", Vector3(9.2, 8.0, 1.4), Vector3(0.0, 4.0, 0.3)],
	"kenney_racing-kit/billboard.glb": ["box", Vector3(1.0, 1.0, 0.45), Vector3(0.44, 0.5, -0.2)],
	"kenney_racing-kit/lightPostLarge.glb": ["cyl", 0.12, 0.8, Vector3(0.0, 0.4, 0.03)],
	"kenney_racing-kit/lightPostModern.glb": ["cyl", 0.08, 0.78, Vector3(0.0, 0.39, 0.05)],
	"kenney_racing-kit/radarEquipment.glb": ["box", Vector3(0.6, 0.55, 0.42), Vector3(0.45, 0.275, -0.41)],
	"kenney_city-kit-industrial/water-tower.glb": ["cyl", 0.85, 2.3, Vector3(0.0, 1.15, 0.0)],
	"warsaw_kit/block_tall.glb": ["box", Vector3(12.0, 29.9, 34.0), Vector3(0.0, 14.95, 0.0)],
	"warsaw_kit/basketball_hoop.glb": ["cyl", 0.15, 3.2, Vector3(0.0, 1.6, 0.0)],
	"warsaw_kit/swing_set.glb": ["box", Vector3(3.9, 2.4, 1.9), Vector3(0.0, 1.2, 0.0)],
	"warsaw_kit/slide.glb": ["box", Vector3(1.5, 2.9, 5.2), Vector3(0.0, 1.45, -1.0)],
	"warsaw_kit/lamp_post.glb": ["cyl", 0.12, 6.0, Vector3(0.0, 3.0, 0.0)],
	"sketchfab_cars/car_01.glb": ["box", Vector3(1.81, 1.72, 4.20), Vector3(0.0, 0.86, 0.0)],
	"sketchfab_cars/car_02.glb": ["box", Vector3(2.41, 1.96, 4.75), Vector3(0.0, 0.98, 0.0)],
	"sketchfab_cars/car_03.glb": ["box", Vector3(1.81, 1.42, 4.55), Vector3(0.0, 0.71, 0.0)],
	"sketchfab_cars/car_04.glb": ["box", Vector3(1.91, 1.32, 4.50), Vector3(0.0, 0.66, 0.0)],
	"sketchfab_cars/car_05.glb": ["box", Vector3(2.50, 1.76, 4.65), Vector3(0.0, 0.88, 0.0)],
	"kenney_car-kit/sedan.glb": ["box", Vector3(1.5, 1.4, 2.55), Vector3(0.0, 0.4, 0.0)],
	"kenney_car-kit/suv.glb": ["box", Vector3(1.5, 1.4, 2.55), Vector3(0.0, 0.4, 0.07)],
	"kenney_car-kit/hatchback-sports.glb": ["box", Vector3(1.3, 1.25, 2.85), Vector3(0.0, 0.33, 0.0)],
	"kenney_car-kit/van.glb": ["box", Vector3(1.5, 1.45, 2.75), Vector3(0.0, 0.43, -0.12)],
	"kenney_car-kit/taxi.glb": ["box", Vector3(1.5, 1.65, 2.75), Vector3(0.0, 0.53, 0.0)],
}


static func place_scenery(root: Node3D, items: Array, anim: SceneryAnimator, bound_m: float = PLAYABLE_COLLIDER_BOUND_M) -> void:
	var holder := Node3D.new()
	holder.name = "Scenery"
	root.add_child(holder)
	SceneryBatcher.place_batched(
		holder, items, anim, _is_light_scenery, _is_detail_scenery, _disable_shadows
	)
	for it: Variant in items:
		var d: Dictionary = it
		var path: String = str(d["scene"])
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		if absf(pos.x) <= bound_m and absf(pos.z) <= bound_m:
			var yaw_deg: float = float(d.get("yaw_deg", 0.0))
			var sc_raw: Variant = d.get("scale", 1.0)
			var sc: Vector3 = LayoutSchema.vec3(sc_raw) if sc_raw is Array else Vector3.ONE * float(sc_raw)
			_add_scenery_collider(holder, path, pos, yaw_deg, sc)


static func build_roads(root: Node3D, roads: Array) -> void:
	if roads.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "Roads"
	root.add_child(holder)
	var mats: Dictionary = _road_materials()
	var idx: int = 0
	for r: Variant in roads:
		var d: Dictionary = r
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		var sz: Array = d["size"]
		var style: String = str(d.get("style", "dirt"))
		var mi := MeshInstance3D.new()
		mi.name = "Road%d" % idx
		var quad := PlaneMesh.new()
		quad.size = Vector2(float(sz[0]), float(sz[1]))
		mi.mesh = quad
		mi.material_override = mats.get(style, mats["dirt"]) as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Distinct height per strip prevents coplanar z-fighting at intersections & far camera range.
		# All strips stay below `PickupPad.BASE_HEIGHT_M` (pads on roads flickered when equal).
		mi.position = pos + Vector3.UP * minf(ROAD_LIFT_M + float(idx) * ROAD_STEP_M, ROAD_MAX_M)
		mi.rotation_degrees.y = float(d.get("yaw_deg", 0.0))
		holder.add_child(mi)
		idx += 1


static func add_rooftop_beacons(root: Node3D, anim: SceneryAnimator) -> void:
	var holder := Node3D.new()
	holder.name = "HelipadBeacons"
	root.add_child(holder)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.12)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.08)
	mat.emission_energy_multiplier = 2.0
	if anim != null:
		anim.add_beacon_mat(mat)
	for sx: float in [-13.5, 13.5]:
		for sz: float in [-13.5, 13.5]:
			var lamp := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 0.28
			sph.height = 0.42
			lamp.mesh = sph
			lamp.material_override = mat
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp.position = Vector3(sx, 1.76, sz)
			holder.add_child(lamp)


static func _road_materials() -> Dictionary:
	var noise: Texture2D = load(NOISE_TEX) as Texture2D
	var shader: Shader = load(ROAD_SHADER) as Shader
	var dirt := ShaderMaterial.new()
	dirt.shader = shader
	dirt.set_shader_parameter(&"noise_tex", noise)
	dirt.set_shader_parameter(&"base_color", Color(0.41, 0.31, 0.20))
	dirt.set_shader_parameter(&"worn_color", Color(0.55, 0.44, 0.30))
	dirt.set_shader_parameter(&"crack_color", Color(0.22, 0.16, 0.10))
	dirt.set_shader_parameter(&"wear_amount", 0.78)
	dirt.set_shader_parameter(&"crack_strength", 0.32)
	dirt.set_shader_parameter(&"roughness_val", 0.96)
	var asphalt := ShaderMaterial.new()
	asphalt.shader = shader
	asphalt.set_shader_parameter(&"noise_tex", noise)
	asphalt.set_shader_parameter(&"base_color", Color(0.21, 0.21, 0.22))
	asphalt.set_shader_parameter(&"worn_color", Color(0.35, 0.34, 0.33))
	asphalt.set_shader_parameter(&"crack_color", Color(0.08, 0.08, 0.09))
	asphalt.set_shader_parameter(&"wear_amount", 0.68)
	asphalt.set_shader_parameter(&"crack_strength", 0.65)
	asphalt.set_shader_parameter(&"roughness_val", 0.92)
	var hazard: Material = load(LayoutSchema.MATERIALS["ramp"]) as Material
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.52, 0.1)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.42, 0.08)
	glow.emission_energy_multiplier = 1.6
	glow.roughness = 0.4
	return {"dirt": dirt, "asphalt": asphalt, "hazard": hazard, "edge_glow": glow}


static func _add_scenery_collider(holder: Node3D, path: String, pos: Vector3, yaw_deg: float, sc: Vector3) -> void:
	var shapes: Array = _find_collider_shapes(path)
	if shapes.is_empty():
		return
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	body.position = pos
	body.rotation_degrees.y = yaw_deg
	for spec: Array in shapes:
		var shape: Shape3D = null
		var offset: Vector3 = Vector3.ZERO
		if str(spec[0]) == "cyl":
			var cyl := CylinderShape3D.new()
			cyl.radius = float(spec[1]) * maxf(sc.x, sc.z)
			cyl.height = float(spec[2]) * sc.y
			shape = cyl
			offset = (spec[3] as Vector3) * sc
		else:
			var box := BoxShape3D.new()
			box.size = (spec[1] as Vector3) * sc
			shape = box
			offset = (spec[2] as Vector3) * sc
		var col := CollisionShape3D.new()
		col.shape = shape
		col.position = offset
		body.add_child(col)
	holder.add_child(body)


static func _find_collider_shapes(path: String) -> Array:
	for token: String in SCENERY_COLLIDERS:
		if path.ends_with(token):
			return [SCENERY_COLLIDERS[token] as Array]
	if path.contains("kaykit_platformer/"):
		return _kaykit_colliders(path.get_file().get_basename())
	return []


## Exact local-space colliders measured from `kaykit_platformer/*.gltf` AABBs (all 4 colours).
## Arches / finish gantries / U-pipes get solid legs so the middle stays drivable while posts are solid.
static func _kaykit_colliders(stem: String) -> Array:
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
		["ball", "cyl", 1.0, 2.0, Vector3(0.0, 0.0, 0.0)],
		["chest_large", "box", Vector3(1.85, 0.8, 2.11), Vector3(0.0, 0.24, 0.32)],
		["chest", "box", Vector3(1.2, 0.89, 1.68), Vector3(0.0, 0.25, 0.25)],
		["cone", "cyl", 0.25, 0.65, Vector3(0.0, 0.32, 0.0)],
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


static func _is_light_scenery(path: String) -> bool:
	for token: String in ["bush_", "desert_bush", "planter_bush", "ranch_fence", "hay_bale",
			"pole_line", "saguaro_", "solar-panel", "lightPost", "grass_tuft", "wildflower_",
			"desert_scrub", "rock_cluster", "reed_clump"]:
		if path.contains(token):
			return true
	return false


static func _is_detail_scenery(path: String) -> bool:
	for token: String in ["grass_tuft", "wildflower_", "desert_scrub", "rock_cluster", "reed_clump"]:
		if path.contains(token):
			return true
	return false


static func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_disable_shadows(child)
