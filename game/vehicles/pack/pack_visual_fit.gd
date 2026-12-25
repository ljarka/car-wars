## Puts a vehicle pack's glTF model into an instance of its base car (ADR 0023 items 4-5), before
## the car enters the tree: the model replaces `Visual/Model` (a wrapper of the same name, so
## Specials that look up `Visual/Model` keep working), is turned nose to -Z, scaled to
## `2 * half_length_m` and stood on the ground; the base car's mount markers (`HoodMount` ...,
## `DamageAnchor`, `CompactorBay`) and blob shadow are mapped from the base model's bounds onto the
## pack model's bounds (so a roof mount lands on the pack's roof); a model
## without `builtin_mg` gets the base car's MG (+ `mg_muzzle`) beside `RightMount`.
## `apply_base` keeps the base car's own model, resized to the pack's length (2P opponent's pack
## that is not installed here, T-027c).
## Public (static): `apply(car, manifest, model)`, `apply_base(car, manifest)`, `model_aabb(node) -> AABB`.
class_name PackVisualFit
extends RefCounted

const MODEL_NODE: String = "Model"
## Base-car nodes moved onto the pack model when it has no built-in MG of its own.
const MG_NODES: PackedStringArray = ["builtin_mg", "mg_muzzle"]
## Reverse-light lenses relative to the model's bounds (width share, height share, size share).
const LENS_X_SHARE: float = 0.06
const LENS_Y_SHARE: float = 0.45
const LENS_SIZE_SHARE: float = 0.04


static func apply(car: ChassisPhysics, manifest: PackManifest, model: Node3D) -> void:
	var visual: Node3D = car.get_node("Visual") as Node3D
	var old: Node3D = visual.get_node(MODEL_NODE) as Node3D
	var base_pref: String = "vehicles.%s." % manifest.base
	var pack_pref: String = "vehicles.%s." % manifest.vehicle_id()
	var right_before: Vector3 = _marker_model_pos(car, "RightMount", base_pref)
	var wrapper: Node3D = Node3D.new()
	wrapper.name = MODEL_NODE
	wrapper.add_child(model)
	var box: AABB = model_aabb(model)
	var yaw: float = PI if manifest.model_forward == "+z" else 0.0
	var length: float = maxf(box.size.z, 0.001)
	var scale: float = 2.0 * _dim(pack_pref, "half_length_m") / length
	var basis: Basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale)
	var anchor: Vector3 = Vector3(box.get_center().x, box.position.y, box.get_center().z)
	wrapper.transform = Transform3D(basis, -(basis * anchor))
	var from: AABB = old.transform * model_aabb(old)
	var to: AABB = wrapper.transform * box
	var ratio: Vector3 = to.size / Vector3(maxf(from.size.x, 0.001), maxf(from.size.y, 0.001),
		maxf(from.size.z, 0.001))
	_fit_markers(car, from, to, base_pref, pack_pref)
	if model.find_child(MG_NODES[0], true, false) == null:
		_move_base_mg(old, wrapper, right_before, _marker_model_pos(car, "RightMount", pack_pref))
	visual.remove_child(old)
	old.queue_free()
	visual.add_child(wrapper)
	visual.move_child(wrapper, 0)
	_fit_reverse_lenses(visual, box, manifest.model_forward)
	var shadow: Node3D = visual.get_node_or_null("BlobShadow") as Node3D
	if shadow != null:
		shadow.scale = Vector3(shadow.scale.x * ratio.x, shadow.scale.y, shadow.scale.z * ratio.z)


static func apply_base(car: ChassisPhysics, manifest: PackManifest) -> void:
	var visual: Node3D = car.get_node("Visual") as Node3D
	var model: Node3D = visual.get_node(MODEL_NODE) as Node3D
	var base_pref: String = "vehicles.%s." % manifest.base
	var pack_pref: String = "vehicles.%s." % manifest.vehicle_id()
	var scale: float = _dim(pack_pref, "half_length_m") / _dim(base_pref, "half_length_m")
	var box: AABB = model_aabb(model)
	var from: AABB = model.transform * box
	model.transform = model.transform.scaled(Vector3.ONE * scale)
	_fit_markers(car, from, model.transform * box, base_pref, pack_pref)
	var shadow: Node3D = visual.get_node_or_null("BlobShadow") as Node3D
	if shadow != null:
		shadow.scale = Vector3(shadow.scale.x * scale, shadow.scale.y, shadow.scale.z * scale)


## Bounds of every mesh under `node`, in `node`'s own space.
static func model_aabb(node: Node3D) -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = found as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf: Transform3D = _relative_xf(mi, node)
		var box: AABB = xf * mi.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


static func _dim(prefix: String, field: String) -> float:
	return maxf(float(Tuning.config.default_value(prefix + field)), 0.001)


## Ride height the markers were authored for (same formula as `prototype_visual.gd`).
static func _authored_ride(prefix: String) -> float:
	var cfg: TuningConfig = Tuning.config
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	return 0.5 * float(cfg.default_value(prefix + "body_height_m")) \
		+ float(cfg.default_value("driving.suspension_rest_m")) \
		+ float(cfg.default_value("driving.wheel_radius_m")) \
		- gravity / float(cfg.default_value("driving.suspension_stiffness"))


## Marker position measured from the ground under the car (the `Visual` model space).
static func _marker_model_pos(car: ChassisPhysics, marker: String, prefix: String) -> Vector3:
	var m: Marker3D = car.get_node_or_null(marker) as Marker3D
	return m.position + Vector3(0.0, _authored_ride(prefix), 0.0) if m != null else Vector3.ZERO


## Base markers mapped from the base model's bounds `from` onto the pack model's bounds `to` (both
## in `Visual` space), re-expressed for the pack's ride height.
static func _fit_markers(car: ChassisPhysics, from: AABB, to: AABB, base_pref: String, pack_pref: String) -> void:
	var base_ride: float = _authored_ride(base_pref)
	var pack_ride: float = _authored_ride(pack_pref)
	for child: Node in car.get_children():
		if child is Marker3D:
			var m: Marker3D = child as Marker3D
			var p: Vector3 = m.position + Vector3(0.0, base_ride, 0.0)
			var t: Vector3 = (p - from.position) / Vector3(maxf(from.size.x, 0.001),
				maxf(from.size.y, 0.001), maxf(from.size.z, 0.001))
			m.position = to.position + t * to.size - Vector3(0.0, pack_ride, 0.0)


static func _move_base_mg(old: Node3D, wrapper: Node3D, right_before: Vector3, right_after: Vector3) -> void:
	for mg_name: String in MG_NODES:
		var node: Node3D = old.find_child(mg_name, true, false) as Node3D
		if node == null:
			continue
		var in_visual: Transform3D = old.transform * _relative_xf(node, old)
		in_visual.origin += right_after - right_before
		node.get_parent().remove_child(node)
		node.owner = null
		wrapper.add_child(node)
		node.transform = wrapper.transform.affine_inverse() * in_visual


static func _fit_reverse_lenses(visual: Node3D, box: AABB, forward: String) -> void:
	var rear_z: float = box.position.z if forward == "+z" else box.end.z
	var side: float = box.size.x
	visual.set("reverse_lens_offset", Vector3(side * LENS_X_SHARE,
		box.position.y + box.size.y * LENS_Y_SHARE, rear_z))
	visual.set("reverse_lens_size", Vector3.ONE * side * LENS_SIZE_SHARE)


## Transform of `node` in `ancestor`'s space (works outside the scene tree).
static func _relative_xf(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node3D = node
	while cur != null and cur != ancestor:
		xf = cur.transform * xf
		cur = cur.get_parent() as Node3D
	return xf
