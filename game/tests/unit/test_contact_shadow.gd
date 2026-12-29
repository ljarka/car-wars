## Contact shadow under a car (T-069): lies on the ground, follows a slope, fades out in the air.
extends TestCase

const SCENE: String = "res://assets/look/blob_shadow.tscn"


func _floor(tilt_deg: float) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(20.0, 1.0, 20.0)
	col.shape = box
	col.position.y = -0.5
	body.add_child(col)
	body.rotation_degrees.x = tilt_deg
	body.position = Vector3(500.0, 50.0, 500.0)
	return body


func _shadow_at(ground: StaticBody3D, height: float) -> ContactShadow:
	var shadow: ContactShadow = (load(SCENE) as PackedScene).instantiate() as ContactShadow
	add_child(shadow)
	shadow.position = ground.position + Vector3.UP * height
	return shadow


func test_shadow_lies_on_flat_ground_and_fades_in_the_air() -> void:
	var ground: StaticBody3D = _floor(0.0)
	add_child(ground)
	var near: ContactShadow = _shadow_at(ground, 0.0)
	var half: ContactShadow = _shadow_at(ground, 0.5)
	var high: ContactShadow = _shadow_at(ground, 1.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	for shadow: ContactShadow in [near, half, high]:
		shadow._process(0.0)
	assert_true(near.strength() > 0.95, "full on the ground")
	assert_true(half.strength() > 0.5 and half.strength() < 0.8, "weaker at half a metre")
	assert_eq(high.strength(), 0.0, "none high in the air")
	assert_false((high.get_node("Quad") as MeshInstance3D).visible, "quad hidden in the air")
	assert_true(absf((half.get_node("Quad") as Node3D).global_position.y - 50.0) < 0.01, "quad on the ground")
	for node: Node in [near, half, high, ground]:
		node.free()


func test_shadow_follows_a_slope_and_keeps_the_car_size() -> void:
	var ground: StaticBody3D = _floor(20.0)
	add_child(ground)
	var shadow: ContactShadow = _shadow_at(ground, 0.0)
	shadow.scale = Vector3(1.15, 1.0, 1.3)
	await get_tree().physics_frame
	await get_tree().physics_frame
	shadow._process(0.0)
	var quad: Node3D = shadow.get_node("Quad") as Node3D
	assert_true(quad.global_basis.y.normalized().dot(ground.global_basis.y) > 0.999, "lies on the slope")
	assert_true(absf(quad.global_basis.x.length() - 1.15) < 0.01, "car width kept")
	shadow.free()
	ground.free()


func test_garage_floor_needs_no_collision_and_no_car_uses_a_decal() -> void:
	var turntable: Node3D = Node3D.new()
	add_child(turntable)
	turntable.position = Vector3(-500.0, 80.0, 0.0)
	var shadow: ContactShadow = (load(SCENE) as PackedScene).instantiate() as ContactShadow
	add_child(shadow)
	shadow.position = turntable.position
	shadow.floor_node = turntable
	shadow._process(0.0)
	assert_true(shadow.strength() > 0.95, "shadow on the turntable")
	assert_eq((shadow.get_node("Quad") as Node3D).physics_interpolation_mode,
			Node.PHYSICS_INTERPOLATION_MODE_OFF, "top-level quad disables physics interpolation")
	shadow.rotation_degrees.z = 90.0
	shadow._process(0.0)
	assert_eq(shadow.strength(), 0.0, "no shadow when sideways on floor_node")
	assert_false((shadow.get_node("Quad") as MeshInstance3D).visible, "quad hidden when sideways")
	shadow.rotation_degrees = Vector3.ZERO
	shadow.visible = false
	shadow._process(0.0)
	assert_eq(shadow.strength(), 0.0, "hidden shadow skips raycasts and zeroes strength")
	assert_false((shadow.get_node("Quad") as MeshInstance3D).visible, "hidden shadow hides quad")
	shadow.visible = true
	turntable.free()
	shadow._process(0.0)
	assert_eq(shadow.strength(), 0.0, "freed floor_node handled cleanly")
	shadow.free()
	for id: String in VehicleRegistry.ids():
		var car: Node = VehicleRegistry.instantiate(id, 0)
		assert_true(car.get_node("Visual/BlobShadow") is ContactShadow, id + " has a contact shadow")
		assert_eq(car.find_children("*", "Decal", true, false).size(), 0, id + " draws no decal")
		car.free()
