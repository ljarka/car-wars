## Arena ground from a height map (T-060, Paradise Island): `layout.json` `ground.heightmap` names an
## EXR (one sample per metre, heights in metres, odd size, centred on the origin). Collision is one
## `HeightMapShape3D` on `world`; the visible ground is a flat grid in chunks (culled one by one)
## that the ground shader lifts with the same samples, so Host and Guest stand on the same surface.
## Public (static): `build(root, ground) -> StaticBody3D`, `load_heights(path) -> Image` (RF),
## `texture(path) -> ImageTexture`, `half_size_m(image) -> float`.
class_name HeightmapGround
extends RefCounted

const LAYER_WORLD: int = 1
const CHUNKS: int = 4


static func build(root: Node3D, ground: Dictionary) -> StaticBody3D:
	var path: String = str(ground["heightmap"])
	var heights: Image = load_heights(path)
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	var shape := HeightMapShape3D.new()
	shape.map_width = heights.get_width()
	shape.map_depth = heights.get_height()
	shape.map_data = heights.get_data().to_float32_array()
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var mat: ShaderMaterial = (load(LayoutSchema.MATERIALS[str(ground["material"])]) as ShaderMaterial).duplicate() as ShaderMaterial
	mat.set_shader_parameter(&"height_map", texture(path))
	mat.set_shader_parameter(&"map_half_m", half_size_m(heights))
	_add_chunks(body, half_size_m(heights), shape.get_min_height(), shape.get_max_height(), mat)
	root.add_child(body)
	return body


static func load_heights(path: String) -> Image:
	var img: Image = (load(path) as Image).duplicate() as Image
	img.convert(Image.FORMAT_RF)
	return img


static func texture(path: String) -> ImageTexture:
	var img: Image = load_heights(path)
	img.convert(Image.FORMAT_RH)  # 32-bit floats cannot be filtered on every phone
	return ImageTexture.create_from_image(img)


static func half_size_m(image: Image) -> float:
	return float(image.get_width() - 1) * 0.5


static func _add_chunks(body: Node3D, half: float, low: float, high: float, mat: Material) -> void:
	var side: float = half * 2.0 / float(CHUNKS)
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(side, side)
	mesh.subdivide_width = roundi(side) - 1
	mesh.subdivide_depth = roundi(side) - 1
	for i: int in CHUNKS * CHUNKS:
		var mi := MeshInstance3D.new()
		mi.name = "Chunk%d" % i
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3((float(i % CHUNKS) + 0.5) * side - half, 0.0, (float(i / CHUNKS) + 0.5) * side - half)
		mi.custom_aabb = AABB(Vector3(-side * 0.5, low, -side * 0.5), Vector3(side, high - low, side))
		body.add_child(mi)
