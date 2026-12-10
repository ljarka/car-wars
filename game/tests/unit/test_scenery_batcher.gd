## Verifies `SceneryBatcher` groups repeated static scenery into `MultiMeshInstance3D` nodes,
## keeps animated scenery individual for `SceneryAnimator`, and preserves playable-area colliders.
extends TestCase


func test_batches_static_scenery_and_preserves_colliders_and_animators() -> void:
	var root := Node3D.new()
	add_child(root)
	var anim := SceneryAnimator.new()
	root.add_child(anim)
	var items: Array = [
		{"scene": "res://assets/generated/foliage/oak_tree.glb", "pos": [10.0, 0.0, 10.0], "yaw_deg": 0.0},
		{"scene": "res://assets/generated/foliage/oak_tree.glb", "pos": [20.0, 0.0, 10.0], "yaw_deg": 45.0},
		{"scene": "res://assets/generated/foliage/oak_tree.glb", "pos": [30.0, 0.0, 10.0], "yaw_deg": 90.0},
		{"scene": "res://assets/generated/farm_kit/windmill.glb", "pos": [40.0, 0.0, 10.0]},
		{"scene": "res://assets/generated/farm_kit/windmill.glb", "pos": [50.0, 0.0, 10.0]},
	]
	ArenaDecor.place_scenery(root, items, anim)
	var holder: Node3D = root.get_node("Scenery") as Node3D
	var mmi_count: int = 0
	var total_instances: int = 0
	var bodies: int = 0
	for child: Node in holder.get_children():
		if child is MultiMeshInstance3D:
			mmi_count += 1
			total_instances += (child as MultiMeshInstance3D).multimesh.instance_count
		elif child is StaticBody3D:
			bodies += 1
	assert_eq(mmi_count, 1, "3 oak trees batched into 1 MultiMeshInstance3D")
	assert_eq(total_instances, 3, "MultiMesh has 3 oak tree instances")
	assert_eq(anim.rotors.size(), 2, "2 windmills stay individual so rotors spin")
	assert_eq(bodies, 5, "all 5 playable-area items keep primitive StaticBody3D colliders")
	root.queue_free()
