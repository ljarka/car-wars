## Look of a `DestructibleProp` (presentation only): the red fuel drum with a hazard band or the
## gas pump with its lit dial, plus the scorch decal shown after the blast.
## Public: `PropVisual.build_body(kind) -> Node3D`, `PropVisual.build_scorch(kind) -> MeshInstance3D`.
class_name PropVisual
extends RefCounted

const SCORCH_TEX: String = "res://assets/generated/textures/scorch.png"
const NOISE_TEX: String = "res://assets/generated/textures/surface_noise.png"
const FLASH_TEX: String = "res://assets/generated/textures/flash.png"


static func build_body(kind: String) -> Node3D:
	var visual := Node3D.new()
	visual.name = "Visual"
	var noise: Texture2D = load(NOISE_TEX) as Texture2D
	if kind == "gas_pump":
		_build_pump(visual, noise)
	else:
		_build_barrel(visual, noise)
	return visual


static func build_scorch(kind: String) -> MeshInstance3D:
	var scorch := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3.6, 3.6) if kind == "gas_pump" else Vector2(2.4, 2.4)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.05, 0.04, 0.035, 0.85)
	smat.albedo_texture = load(SCORCH_TEX) as Texture2D
	smat.roughness = 1.0
	plane.material = smat
	scorch.mesh = plane
	scorch.position = Vector3(0.0, 0.04, 0.0)
	scorch.visible = false
	return scorch


static func _build_barrel(visual: Node3D, noise: Texture2D) -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.76, 0.14, 0.08)
	red.albedo_texture = noise
	red.uv1_triplanar = true
	red.roughness = 0.65
	red.metallic = 0.35
	var drum := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 1.2
	cyl.radial_segments = 14
	cyl.material = red
	drum.mesh = cyl
	drum.position = Vector3(0.0, 0.6, 0.0)
	visual.add_child(drum)

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.92, 0.72, 0.10)
	stripe_mat.roughness = 0.7
	var band := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 0.435
	bcyl.bottom_radius = 0.435
	bcyl.height = 0.24
	bcyl.radial_segments = 14
	bcyl.material = stripe_mat
	band.mesh = bcyl
	band.position = Vector3(0.0, 0.62, 0.0)
	visual.add_child(band)


static func _build_pump(visual: Node3D, noise: Texture2D) -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.74, 0.12, 0.08)
	red.albedo_texture = noise
	red.uv1_triplanar = true
	red.roughness = 0.58
	red.metallic = 0.30
	var body := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.92, 1.75, 0.66)
	bmesh.material = red
	body.mesh = bmesh
	body.position = Vector3(0.0, 0.875, 0.0)
	visual.add_child(body)

	var dial_mat := StandardMaterial3D.new()
	dial_mat.albedo_color = Color(0.92, 0.90, 0.82)
	dial_mat.emission_enabled = true
	dial_mat.emission = Color(1.0, 0.92, 0.75)
	dial_mat.emission_energy_multiplier = 0.5
	var dial := MeshInstance3D.new()
	var dmesh := BoxMesh.new()
	dmesh.size = Vector3(0.64, 0.38, 0.70)
	dmesh.material = dial_mat
	dial.mesh = dmesh
	dial.position = Vector3(0.0, 1.32, 0.0)
	visual.add_child(dial)


## Real-time hit flash + recoil jolt + spark flare on non-lethal prop hits (Host + Guest).
static func play_hit_feedback(visual: Node3D) -> void:
	if visual == null or not is_instance_valid(visual) or not visual.is_inside_tree():
		return
	reset_hit_feedback(visual)
	var flash := StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.albedo_color = Color(1.0, 0.78, 0.32, 0.72)
	for child: Node in visual.get_children():
		if child is MeshInstance3D and child.name != "HitSpark":
			(child as MeshInstance3D).material_overlay = flash
	var spark: MeshInstance3D = _ensure_spark(visual)
	spark.visible = true
	spark.scale = Vector3.ONE * 0.9
	spark.position = Vector3(randf_range(-0.3, 0.3), randf_range(0.45, 0.95), randf_range(-0.3, 0.3))
	visual.scale = Vector3(1.14, 0.88, 1.14)
	visual.rotation.z = 0.14 if randf() > 0.5 else -0.14
	var tw: Tween = visual.create_tween().set_ignore_time_scale(true)
	visual.set_meta(&"_hit_tween", tw)
	tw.set_parallel(true)
	tw.tween_property(visual, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(visual, "rotation:z", 0.0, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(flash, "albedo_color:a", 0.0, 0.09)
	tw.tween_property(spark, "scale", Vector3.ONE * 0.1, 0.08)
	tw.chain().tween_callback(func() -> void: reset_hit_feedback(visual))


static func reset_hit_feedback(visual: Node3D) -> void:
	if visual == null or not is_instance_valid(visual):
		return
	if visual.has_meta(&"_hit_tween"):
		var old_tw: Tween = visual.get_meta(&"_hit_tween") as Tween
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
		visual.remove_meta(&"_hit_tween")
	visual.scale = Vector3.ONE
	visual.rotation = Vector3.ZERO
	for child: Node in visual.get_children():
		if child is MeshInstance3D:
			if child.name == "HitSpark":
				(child as MeshInstance3D).visible = false
			else:
				(child as MeshInstance3D).material_overlay = null


static func _ensure_spark(visual: Node3D) -> MeshInstance3D:
	var existing: MeshInstance3D = visual.get_node_or_null("HitSpark") as MeshInstance3D
	if existing != null:
		return existing
	var spark := MeshInstance3D.new()
	spark.name = "HitSpark"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.85, 0.85)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = true
	mat.albedo_color = Color(1.0, 0.82, 0.35, 0.95)
	mat.albedo_texture = load(FLASH_TEX) as Texture2D
	quad.material = mat
	spark.mesh = quad
	spark.visible = false
	visual.add_child(spark)
	return spark
