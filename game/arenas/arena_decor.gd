## Arena scenery placement, playable-area colliders, visual ground roads/markings, and rooftop
## helipad corner beacons (split from `ArenaBuilder` to stay well under the 300-line cap).
## Public (static): `place_scenery(root, items, anim)`, `build_roads(root, roads)`,
## `add_rooftop_beacons(root, anim)`.
class_name ArenaDecor
extends RefCounted

const LAYER_WORLD: int = 1
const PLAYABLE_COLLIDER_BOUND_M: float = 84.0
const DETAIL_TEX: String = "res://assets/generated/textures/ground_detail.png"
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
	"alpine_kit/snow_pine_a.glb": ["cyl", 0.5, 6.0, Vector3(0.0, 3.0, 0.0)],
	"alpine_kit/snow_pine_b.glb": ["cyl", 0.45, 5.0, Vector3(0.0, 2.5, 0.0)],
	"alpine_kit/snow_rock.glb": ["cyl", 1.8, 2.2, Vector3(0.3, 1.1, 0.0)],
	"alpine_kit/chalet.glb": ["box", Vector3(8.4, 7.6, 7.6), Vector3(0.0, 3.8, 0.0)],
	"alpine_kit/station.glb": ["box", Vector3(20.0, 6.0, 9.0), Vector3(0.0, 3.0, 0.0)],
	"alpine_kit/crossing_signal.glb": ["cyl", 0.14, 3.8, Vector3(0.0, 1.9, 0.0)],
	"island_kit/palm_a.glb": ["cyl", 0.34, 5.0, Vector3(0.0, 2.5, 0.0)],
	"island_kit/palm_b.glb": ["cyl", 0.34, 4.0, Vector3(0.0, 2.0, 0.0)],
	"island_kit/palm_c.glb": ["cyl", 0.30, 4.0, Vector3(0.0, 2.0, 0.0)],
	"island_kit/shore_rock.glb": ["cyl", 1.8, 2.2, Vector3(0.1, 0.9, 0.0)],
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
	var static_items: Array = []
	for it: Variant in items:
		var d: Dictionary = it
		var path: String = str(d["scene"])
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		if absf(pos.x) <= bound_m and absf(pos.z) <= bound_m and KaykitProps.is_knockable(path):
			KaykitProps.spawn_knockable(holder, d)
		else:
			static_items.append(d)
	SceneryBatcher.place_batched(
		holder, static_items, anim, _is_light_scenery, _is_detail_scenery, _disable_shadows
	)
	for it: Variant in static_items:
		var d: Dictionary = it
		var pos: Vector3 = LayoutSchema.vec3(d["pos"])
		if absf(pos.x) <= bound_m and absf(pos.z) <= bound_m:
			_add_scenery_collider(holder, str(d["scene"]), pos, float(d.get("yaw_deg", 0.0)), _scale_vec(d))


static func _scale_vec(d: Dictionary) -> Vector3:
	var raw: Variant = d.get("scale", 1.0)
	return LayoutSchema.vec3(raw) if raw is Array else Vector3.ONE * float(raw)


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
	var sph := SphereMesh.new()
	sph.radius = 0.28
	sph.height = 0.42
	for p: Vector3 in [Vector3(-13.5, 1.76, -13.5), Vector3(-13.5, 1.76, 13.5), Vector3(13.5, 1.76, -13.5), Vector3(13.5, 1.76, 13.5)]:
		var lamp := MeshInstance3D.new()
		lamp.mesh = sph
		lamp.material_override = mat
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.position = p
		holder.add_child(lamp)


static func _road_materials() -> Dictionary:
	var noise: Texture2D = load(NOISE_TEX) as Texture2D
	var shader: Shader = load(ROAD_SHADER) as Shader
	var dirt := _road_mat(shader, noise, Color(0.41, 0.31, 0.20), Color(0.55, 0.44, 0.30), Color(0.22, 0.16, 0.10), 0.78, 0.32, 0.96)
	var asphalt := _road_mat(shader, noise, Color(0.21, 0.21, 0.22), Color(0.35, 0.34, 0.33), Color(0.08, 0.08, 0.09), 0.68, 0.65, 0.92)
	var snow := _road_mat(shader, noise, Color(0.70, 0.76, 0.84), Color(0.80, 0.86, 0.93), Color(0.52, 0.58, 0.66), 0.6, 0.12, 0.85)
	asphalt.set_shader_parameter(&"detail_mix", Vector3(0.0, 0.0, 1.0))
	snow.set_shader_parameter(&"detail_mix", Vector3(0.0, 0.0, 1.0))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.52, 0.1)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.42, 0.08)
	glow.emission_energy_multiplier = 1.6
	glow.roughness = 0.4
	return {"dirt": dirt, "asphalt": asphalt, "snow": snow, "hazard": load(LayoutSchema.MATERIALS["ramp"]) as Material, "edge_glow": glow}


static func _road_mat(shader: Shader, noise: Texture2D, base: Color, worn: Color, crack: Color, wear: float, cstr: float, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = -1  # under the cars' contact shadows
	var params: Dictionary = {
		&"noise_tex": noise, &"detail_tex": load(DETAIL_TEX), &"base_color": base, &"worn_color": worn, &"crack_color": crack,
		&"wear_amount": wear, &"crack_strength": cstr, &"roughness_val": rough,
	}
	for k: StringName in params:
		m.set_shader_parameter(k, params[k])
	return m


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
		return KaykitProps.colliders(path.get_file().get_basename())
	return []


static func _is_light_scenery(path: String) -> bool:
	return _has_any(path, ["bush_", "desert_bush", "planter_bush", "ranch_fence", "hay_bale",
		"pole_line", "saguaro_", "solar-panel", "lightPost", "grass_tuft", "wildflower_",
		"desert_scrub", "rock_cluster", "reed_clump", "jungle_bush", "/fern.glb", "beach_grass"])


static func _is_detail_scenery(path: String) -> bool:
	return _has_any(path, ["grass_tuft", "wildflower_", "desert_scrub", "rock_cluster", "reed_clump"])


static func _has_any(path: String, tokens: Array[String]) -> bool:
	for token: String in tokens:
		if path.contains(token):
			return true
	return false


static func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in node.get_children():
		_disable_shadows(child)
