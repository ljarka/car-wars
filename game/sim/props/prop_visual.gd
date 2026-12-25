## Look of a `DestructibleProp` (presentation only): the red fuel drum with a hazard band or the
## gas pump with its lit dial, plus the scorch decal shown after the blast.
## Public: `PropVisual.sync_batch(visual)`, `PropVisual.build_body(kind) -> Node3D`, `PropVisual.build_scorch(kind) -> MeshInstance3D`.
class_name PropVisual
extends RefCounted

const SCORCH_TEX: String = "res://assets/generated/textures/scorch.png"
const NOISE_TEX: String = "res://assets/generated/textures/surface_noise.png"
const FLASH_TEX: String = "res://assets/generated/textures/flash.png"

const BATCH_META: StringName = &"_batch"
const BATCH_INDEX_META: StringName = &"_batch_index"

## Shared by every barrel / pump (`BarrelBatch` draws all barrels with the first one's meshes).
## Per-prop effects go through `material_overlay`, never through these materials.
static var _drum: Mesh = null
static var _band: Mesh = null
static var _pump_body: Mesh = null
static var _pump_dial: Mesh = null


static func build_body(kind: String) -> Node3D:
	var visual := Node3D.new()
	visual.name = "Visual"
	if kind == "gas_pump":
		_build_pump(visual)
	else:
		_build_barrel(visual)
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


static func _build_barrel(visual: Node3D) -> void:
	if _drum == null:
		_drum = _cylinder(0.42, 1.2, _paint(Color(0.76, 0.14, 0.08), 0.65, 0.35))
		var stripe := StandardMaterial3D.new()
		stripe.albedo_color = Color(0.92, 0.72, 0.10)
		stripe.roughness = 0.7
		_band = _cylinder(0.435, 0.24, stripe)
	_add_mesh(visual, _drum, 0.6)
	_add_mesh(visual, _band, 0.62)


static func _build_pump(visual: Node3D) -> void:
	if _pump_body == null:
		_pump_body = _box(Vector3(0.92, 1.75, 0.66), _paint(Color(0.74, 0.12, 0.08), 0.58, 0.30))
		var dial := StandardMaterial3D.new()
		dial.albedo_color = Color(0.92, 0.90, 0.82)
		dial.emission_enabled = true
		dial.emission = Color(1.0, 0.92, 0.75)
		dial.emission_energy_multiplier = 0.5
		_pump_dial = _box(Vector3(0.64, 0.38, 0.70), dial)
	_add_mesh(visual, _pump_body, 0.875)
	_add_mesh(visual, _pump_dial, 1.32)


static func _paint(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = load(NOISE_TEX) as Texture2D
	mat.uv1_triplanar = true
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func _cylinder(radius: float, height: float, mat: Material) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.material = mat
	return mesh


static func _box(size: Vector3, mat: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	return mesh


static func _add_mesh(visual: Node3D, mesh: Mesh, y: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(0.0, y, 0.0)
	visual.add_child(mi)


## Real-time hit flash + recoil jolt + spark flare on non-lethal prop hits (Host + Guest).
static func play_hit_feedback(visual: Node3D) -> void:
	if visual == null or not is_instance_valid(visual) or not visual.is_inside_tree():
		return
	reset_hit_feedback(visual)
	visual.set_meta(&"_hit_flash", true)
	sync_batch(visual)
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
	if visual.has_meta(&"_hit_flash"):
		visual.remove_meta(&"_hit_flash")
	sync_batch(visual)


## A batched barrel (`BarrelBatch`) draws its own meshes only during the hit flash.
static func sync_batch(visual: Node3D) -> void:
	if not visual.has_meta(BATCH_META):
		return
	var own: bool = visual.has_meta(&"_hit_flash")
	for child: Node in visual.get_children():
		if child is MeshInstance3D and child.name != "HitSpark":
			(child as MeshInstance3D).visible = own
	var batch: BarrelBatch = instance_from_id(int(visual.get_meta(BATCH_META))) as BarrelBatch
	if batch != null:
		batch.set_shown(int(visual.get_meta(BATCH_INDEX_META)), visual.visible and not own)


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
