## Look of a Boost Pad (presentation only): rusty steel plate + rim, bolts, red chevrons, tyre tracks.
## Equal parts are `MultiMesh`es (Godot's mobile renderer never batches separate nodes), so a pad
## costs 9 draw calls instead of 27 (T-061). Meshes and materials are shared by every pad: never
## edit them for one pad. Public (static): `build() -> Node3D`.
class_name BoostPadVisual
extends RefCounted

const NOISE_TEX: String = "res://assets/generated/textures/surface_noise.png"
const SCORCH_TEX: String = "res://assets/generated/textures/scorch.png"
const SKID_TEX: String = "res://assets/generated/textures/skid.png"
const BOLTS: int = 8

static var _plate: CylinderMesh = null
static var _rim: TorusMesh = null
static var _bolts: MultiMesh = null
static var _wings: MultiMesh = null
static var _tracks: MultiMesh = null
static var _grime: StandardMaterial3D = null


static func build() -> Node3D:
	if _plate == null:
		_build_shared()
	var root := Node3D.new()
	root.name = "Icon"
	root.position = Vector3(0.0, 0.07, 0.0)
	var plate := MeshInstance3D.new()
	plate.mesh = _plate
	_add(root, plate, _grime)
	var rim := MeshInstance3D.new()
	rim.mesh = _rim
	rim.scale = Vector3(1.0, 0.35, 1.0)
	rim.position = Vector3(0.0, 0.032, 0.0)
	_add(root, rim, _grime)
	_add(root, _repeated(_bolts), null)
	_add(root, _repeated(_wings), _grime)
	_add(root, _repeated(_tracks), null)
	return root


static func _add(root: Node3D, part: GeometryInstance3D, overlay: Material) -> void:
	part.material_overlay = overlay
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)


static func _repeated(parts: MultiMesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = parts
	return node


static func _multimesh(mesh: Mesh, places: Array[Transform3D]) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i: int in places.size():
		mm.set_instance_transform(i, places[i])
	return mm


static func _build_shared() -> void:
	var noise: Texture2D = load(NOISE_TEX) as Texture2D
	_grime = StandardMaterial3D.new()
	_grime.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grime.albedo_color = Color(0.26, 0.13, 0.06, 0.62)
	_grime.albedo_texture = load(SCORCH_TEX) as Texture2D
	_grime.uv1_triplanar = true
	_grime.uv1_scale = Vector3(0.55, 0.55, 0.55)
	_grime.roughness = 0.95

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.34, 0.30, 0.27)
	steel.albedo_texture = noise
	steel.roughness_texture = noise
	steel.uv1_triplanar = true
	steel.uv1_scale = Vector3(0.95, 0.95, 0.95)
	steel.metallic = 0.58
	steel.roughness = 0.80
	_plate = CylinderMesh.new()
	_plate.top_radius = 1.42
	_plate.bottom_radius = 1.50
	_plate.height = 0.07
	_plate.radial_segments = 12
	_plate.material = steel

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.38, 0.31, 0.26)
	rim_mat.albedo_texture = noise
	rim_mat.uv1_triplanar = true
	rim_mat.metallic = 0.62
	rim_mat.roughness = 0.78
	_rim = TorusMesh.new()
	_rim.inner_radius = 1.32
	_rim.outer_radius = 1.44
	_rim.rings = 12
	_rim.ring_segments = 8
	_rim.material = rim_mat

	var bolt_mat := StandardMaterial3D.new()
	bolt_mat.albedo_color = Color(0.36, 0.20, 0.11)
	bolt_mat.metallic = 0.55
	bolt_mat.roughness = 0.85
	var bolt := CylinderMesh.new()
	bolt.top_radius = 0.06
	bolt.bottom_radius = 0.065
	bolt.height = 0.035
	bolt.radial_segments = 6
	bolt.material = bolt_mat
	var bolt_places: Array[Transform3D] = []
	for i: int in BOLTS:
		var ang: float = i * TAU / float(BOLTS) + 0.2
		bolt_places.append(Transform3D(Basis(), Vector3(cos(ang) * 1.24, 0.044, sin(ang) * 1.24)))
	_bolts = _multimesh(bolt, bolt_places)

	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.albedo_color = Color(0.72, 0.15, 0.10)
	arrow_mat.albedo_texture = noise
	arrow_mat.uv1_triplanar = true
	arrow_mat.uv1_scale = Vector3(1.8, 1.8, 1.8)
	arrow_mat.roughness = 0.78
	arrow_mat.metallic = 0.12
	arrow_mat.emission_enabled = true
	arrow_mat.emission = Color(0.75, 0.12, 0.07)
	arrow_mat.emission_energy_multiplier = 0.38
	var wing := BoxMesh.new()
	wing.size = Vector3(0.76, 0.022, 0.17)
	wing.material = arrow_mat
	var wing_places: Array[Transform3D] = []
	for z_off: float in [-0.56, 0.0, 0.56]:
		for sx: float in [-1.0, 1.0]:
			wing_places.append(Transform3D(Basis(Vector3.UP, deg_to_rad(sx * -36.0)),
					Vector3(sx * 0.25, 0.041, z_off + 0.14)))
	_wings = _multimesh(wing, wing_places)

	var track_mat := StandardMaterial3D.new()
	track_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	track_mat.albedo_color = Color(0.08, 0.07, 0.06, 0.52)
	track_mat.albedo_texture = load(SKID_TEX) as Texture2D
	track_mat.roughness = 0.95
	var track := PlaneMesh.new()
	track.size = Vector2(0.32, 2.35)
	track.material = track_mat
	var track_places: Array[Transform3D] = []
	for sx: float in [-0.54, 0.54]:
		track_places.append(Transform3D(Basis(Vector3.UP, deg_to_rad(4.0)), Vector3(sx, 0.056, 0.0)))
	_tracks = _multimesh(track, track_places)
