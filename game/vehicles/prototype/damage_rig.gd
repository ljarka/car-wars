## 5-stage physical hull damage rig for roster vehicles (0=CLEAN, 1=LIGHT, 2=SMOKING, 3=BURNING,
## 4=WRECKED). Drives `dmg_1..dmg_4` morph targets on `body`, bends then tears off `detach_1..3`
## exterior parts, dulls/chars the `paint` material, and sags the chassis visual. A model without
## `body` (a vehicle pack, ADR 0023 item 5) gets a dark wear overlay on every mesh instead.
class_name VehicleDamageRig
extends RefCounted

const BLEND_NAMES: PackedStringArray = ["dmg_1", "dmg_2", "dmg_3", "dmg_4"]
const DETACH_NAMES: PackedStringArray = ["detach_1", "detach_2", "detach_3"]
const SAG_DEG: PackedFloat32Array = [0.0, -1.2, -2.5, -4.5, -6.0]
const DARKEN: PackedFloat32Array = [0.0, 0.12, 0.34, 0.60, 0.76]
const ROUGHNESS: PackedFloat32Array = [0.28, 0.50, 0.80, 0.96, 1.0]
const METALLIC: PackedFloat32Array = [0.25, 0.18, 0.08, 0.02, 0.0]
const RIM_LEVEL: PackedFloat32Array = [0.55, 0.36, 0.12, 0.0, 0.0]
## Local-space crooked bend applied to a detachable part one stage before it tears off.
const BEND_EULER_DEG: Array[Vector3] = [
	Vector3(8.0, -5.0, 11.0),
	Vector3(-9.0, 7.0, -13.0),
	Vector3(10.0, -8.0, 13.0),
]
const BEND_DROOP_Y: PackedFloat32Array = [-0.03, -0.05, -0.06]
## Opacity of the black wear overlay per `DARKEN` unit (packs without `body`).
const WEAR_ALPHA: float = 0.85

var _model: Node3D = null
var _body: MeshInstance3D = null
var _mg: Node3D = null
var _fixed_rails: Node3D = null
var _blend_idx: PackedInt32Array = PackedInt32Array()
var _detach_nodes: Array[Node3D] = []
var _detach_rest: Array[Transform3D] = []
var _wear_meshes: Array[GeometryInstance3D] = []
var _wear: StandardMaterial3D = null


func bind(model: Node3D) -> void:
	_model = model
	_body = model.find_child("body", true, false) as MeshInstance3D
	_mg = model.find_child("builtin_mg", true, false) as Node3D
	_fixed_rails = model.find_child("fixed_rails", true, false) as Node3D
	_blend_idx.clear()
	if _body != null:
		for bname: String in BLEND_NAMES:
			_blend_idx.append(_body.find_blend_shape_by_name(bname))
	_detach_nodes.clear()
	_detach_rest.clear()
	for dname: String in DETACH_NAMES:
		var node: Node3D = model.find_child(dname, true, false) as Node3D
		_detach_nodes.append(node)
		_detach_rest.append(node.transform if node != null else Transform3D.IDENTITY)
	_wear_meshes.clear()
	if _body == null:
		for found: Node in model.find_children("*", "MeshInstance3D", true, false):
			_wear_meshes.append(found as GeometryInstance3D)
		_wear = StandardMaterial3D.new()
		_wear.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_wear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_wear.albedo_color = Color(0.0, 0.0, 0.0, 0.0)


func mesh_nodes() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if _body != null:
		out.append(_body)
	if _mg is MeshInstance3D:
		out.append(_mg as MeshInstance3D)
	if _fixed_rails is MeshInstance3D:
		out.append(_fixed_rails as MeshInstance3D)
	for node: Node3D in _detach_nodes:
		if node is MeshInstance3D:
			out.append(node as MeshInstance3D)
	return out


func apply(stage: int, paint: BaseMaterial3D, base_color: Color) -> void:
	var s: int = clampi(stage, 0, 4)
	if _model != null:
		_model.rotation_degrees.z = SAG_DEG[s]
	if _body != null:
		for i: int in _blend_idx.size():
			var idx: int = _blend_idx[i]
			if idx >= 0:
				_body.set_blend_shape_value(idx, 1.0 if s == i + 1 else 0.0)
		ShadowMerge.sync_blend_shapes(_body)
	if _fixed_rails != null:
		_fixed_rails.visible = s < 4
	for i: int in _detach_nodes.size():
		var node: Node3D = _detach_nodes[i]
		if node == null:
			continue
		var tear_stage: int = i + 2  # detach_1 tears at stage 2, detach_2 at 3, detach_3 at 4.
		var bend_stage: int = i + 1  # bends crooked one stage before tearing off.
		node.visible = s < tear_stage
		var rest: Transform3D = _detach_rest[i]
		if s == bend_stage:
			var rot: Basis = Basis.from_euler(BEND_EULER_DEG[i] * (PI / 180.0))
			node.transform = Transform3D(rest.basis * rot, rest.origin + Vector3(0.0, BEND_DROOP_Y[i], 0.0))
		else:
			node.transform = rest
	if _wear != null:
		_wear.albedo_color.a = DARKEN[s] * WEAR_ALPHA
		for mi: GeometryInstance3D in _wear_meshes:
			if is_instance_valid(mi):
				mi.material_overlay = _wear if s > 0 else null
	if paint != null:
		paint.albedo_color = base_color.darkened(DARKEN[s]) if DARKEN[s] > 0.0 else base_color
		paint.roughness = ROUGHNESS[s]
		paint.metallic = METALLIC[s]
		paint.rim = RIM_LEVEL[s]
