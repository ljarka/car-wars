## T-061: fewer draw calls with the same picture — boost pad parts, the shared barrel batch and the
## one-draw car / crate shadows keep the geometry and the behaviour of the separate nodes.
extends TestCase


func test_boost_pad_parts_are_batched() -> void:
	var icon: Node3D = BoostPadVisual.build()
	var draws: int = 0
	var instances: Array[int] = []
	for child: Node in icon.get_children():
		var part: GeometryInstance3D = child as GeometryInstance3D
		draws += 1 if part.material_overlay == null else 2
		assert_eq(part.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "flat pad casts no shadow")
		if part is MultiMeshInstance3D:
			instances.append((part as MultiMeshInstance3D).multimesh.instance_count)
	assert_eq(draws, 8, "plate, rim and wings with grime, bolts, tracks")
	assert_eq(instances, [8, 6, 2] as Array[int], "bolts, chevron wings, tyre tracks")
	icon.free()


func test_barrel_batch_follows_hits_blasts_and_round_reset() -> void:
	var root := Node3D.new()
	add_child(root)
	var props: Array[DestructibleProp] = []
	for i: int in 3:
		var p := DestructibleProp.new()
		root.add_child(p)
		p.setup("fuel_barrel", i, Vector3(4.0 * i, 0.0, 0.0), [], [], null)
		props.append(p)
	var batch: BarrelBatch = root.get_node(BarrelBatch.NODE_NAME) as BarrelBatch
	assert_eq(batch.get_child_count(), 2, "three barrels, one drum + one band batch")
	var drums: MultiMesh = (batch.get_child(0) as MultiMeshInstance3D).multimesh
	assert_eq(drums.instance_count, 3, "every barrel in the batch")
	var visual: Node3D = props[1].get("_visual") as Node3D
	var own: MeshInstance3D = visual.get_child(0) as MeshInstance3D
	assert_false(own.visible, "a resting barrel is drawn by the batch only")
	props[1].present_hit()
	assert_true(own.visible and own.material_overlay != null, "hit barrel flashes on its own meshes")
	assert_false(batch.is_shown(1), "and leaves the batch meanwhile")
	PropVisual.reset_hit_feedback(visual)
	assert_true(batch.is_shown(1) and not own.visible, "back in the batch after the flash")
	props[1].present_destroyed()
	assert_false(batch.is_shown(1), "destroyed barrel gone")
	assert_true(batch.is_shown(0) and batch.is_shown(2), "its neighbours stay")
	props[1].present_intact()
	assert_true(batch.is_shown(1), "round reset brings it back")
	props[2].free()
	assert_false(batch.is_shown(2), "a removed prop leaves no ghost barrel")
	root.queue_free()


func test_car_shadow_is_joined_with_the_same_triangles() -> void:
	for id: String in [VehicleRegistry.VIPER, VehicleRegistry.CRUSHER, VehicleRegistry.BRUISER,
			VehicleRegistry.INTERCEPTOR, VehicleRegistry.PROTOTYPE]:
		var car: ChassisPhysics = VehicleRegistry.instantiate(id, 0)
		add_child(car)
		var body: MeshInstance3D = car.find_child("body", true, false) as MeshInstance3D
		var shadow: MeshInstance3D = body.get_node_or_null(ShadowMerge.NODE_NAME) as MeshInstance3D
		assert_true(shadow != null, "%s body has a joined shadow" % id)
		if shadow == null:
			continue
		assert_eq(shadow.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "never seen itself")
		assert_eq(body.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "body shadow not drawn twice")
		assert_true(shadow.mesh.get_surface_count() <= 4, "%s: few shadow surfaces" % id)
		assert_eq(_shadow_indices(shadow), _shadow_indices(body), "%s: same triangles" % id)
		assert_eq(shadow.get_blend_shape_count(), body.get_blend_shape_count(), "same damage shapes")
		car.get_node("Visual").call(&"apply_damage_stage", 3)
		for i: int in body.get_blend_shape_count():
			assert_eq(shadow.get_blend_shape_value(i), body.get_blend_shape_value(i), "shadow dents with the body")
		car.queue_free()


func _shadow_indices(mi: MeshInstance3D) -> int:
	var total: int = 0
	for i: int in mi.mesh.get_surface_count():
		var mat: BaseMaterial3D = mi.get_active_material(i) as BaseMaterial3D
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
			total += (mi.mesh as ArrayMesh).surface_get_array_index_len(i)
	return total
