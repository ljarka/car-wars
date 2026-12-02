## Look of a `DestructibleProp` (presentation only): the red fuel drum with a hazard band or the
## gas pump with its lit dial, plus the scorch decal shown after the blast.
## Public: `PropVisual.build_body(kind) -> Node3D`, `PropVisual.build_scorch(kind) -> MeshInstance3D`.
class_name PropVisual
extends RefCounted

const SCORCH_TEX: String = "res://assets/generated/textures/scorch.png"
const NOISE_TEX: String = "res://assets/generated/textures/surface_noise.png"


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
