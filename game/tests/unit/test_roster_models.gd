## Roster car models (T-043): every generated car stays within the T-041 budgets, has a real
## underside (`underbody` material, not a painted floor), baked contact shadows (vertex colours,
## which Godot's glTF import multiplies into the albedo) and see-through tinted glass.
extends TestCase

const MAX_TRIANGLES: int = 50000
const MAX_MATERIALS: int = 20


func _materials(root: Node) -> Dictionary:
	var found: Dictionary = {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			var m: Material = mesh.surface_get_material(i)
			if m != null:
				found[m.resource_name] = m
	return found


func test_roster_models_budget_underside_and_shadows() -> void:
	for id: String in VehicleRegistry.ids():
		var root: Node3D = (load("res://assets/generated/roster/%s.glb" % id) as PackedScene).instantiate() as Node3D
		assert_true(PackLoader.triangle_count(root) <= MAX_TRIANGLES, id + " triangle budget")
		assert_true(PackLoader.material_count(root) <= MAX_MATERIALS, id + " material budget")
		var mats: Dictionary = _materials(root)
		assert_true(mats.has("underbody"), id + " has an underbody, not a painted floor")
		var body: MeshInstance3D = root.find_child("body", true, false) as MeshInstance3D
		assert_true(body != null, id + " body node")
		var arrays: Array = body.mesh.surface_get_arrays(0)
		assert_true(arrays[Mesh.ARRAY_COLOR] != null, id + " baked AO in vertex colours")
		var paint: BaseMaterial3D = mats.get("paint") as BaseMaterial3D
		assert_true(paint != null and paint.vertex_color_use_as_albedo, id + " paint uses the AO")
		if mats.has("glass"):
			assert_true((mats["glass"] as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED,
					id + " glass is see-through")
		root.free()
