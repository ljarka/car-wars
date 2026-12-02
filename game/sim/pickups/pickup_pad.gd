## Arena pickup pad node (`pickups` layer 4, T-010, specs/game-design.md §6.2).
## Kinds: `"crate"` (`?` Weapon Crate), `"repair"` (Repair Kit), `"boost"` (Boost Pad). Crates are
## planked wooden / army-green models with stencilled markings (`assets/generated/crates/`;
## `special_crate.glb` waits for the Golden Special Crate, T-013).
## Authority resolves overlaps in `PickupManager`; Guest hides/shows the icon via `set_available`.
## Public: `pad_index`, `kind`, `available`, `area`, `icon`, `configure(index, kind)`, `set_available(on)`.
class_name PickupPad
extends Node3D

const LAYER_PICKUPS: int = 8   # physics layer 4 ("pickups")
const MASK_VEHICLES: int = 2   # physics layer 2 ("vehicles")
const TRIGGER_RADIUS_M: float = 2.4
## Pickup kind -> generated crate model (content, not gameplay).
const CRATE_MODELS: Dictionary = {
	"crate": "res://assets/generated/crates/weapon_crate.glb",
	"repair": "res://assets/generated/crates/repair_crate.glb",
	"special": "res://assets/generated/crates/special_crate.glb",
}
const CRATE_HOVER_M: float = 1.2
const CRATE_TILT_DEG: float = 12.0
const CRATE_SCALE: float = 1.25

## Base disc stays clearly below arena drop pads (`crate_pad.glb`, top at 0.08 m): equal heights
## z-fight (flicker), worst on phones' lower depth precision.
const BASE_HEIGHT_M: float = 0.04
var pad_index: int = 0
var kind: String = "crate"
var available: bool = true
var area: Area3D = null
var icon: Node3D = null


func configure(p_index: int, p_kind: String) -> void:
	pad_index = p_index
	kind = p_kind
	name = "PickupPad_%d_%s" % [pad_index, kind]
	if area == null:
		_build_nodes()
	set_available(true)


func set_available(on: bool) -> void:
	available = on
	if icon != null:
		icon.visible = on


func _process(delta: float) -> void:
	if icon != null and icon.visible and kind != "boost":
		icon.rotate_y(delta * 1.8)


func _build_nodes() -> void:
	area = Area3D.new()
	area.name = "Trigger"
	area.collision_layer = LAYER_PICKUPS
	area.collision_mask = MASK_VEHICLES
	area.monitoring = true
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = TRIGGER_RADIUS_M
	cyl.height = 2.0
	shape.shape = cyl
	shape.position = Vector3(0.0, 1.0, 0.0)
	area.add_child(shape)
	add_child(area)

	var base := MeshInstance3D.new()
	base.name = "Base"
	var bmesh := CylinderMesh.new()
	bmesh.top_radius = 1.65
	bmesh.bottom_radius = 1.8
	bmesh.height = BASE_HEIGHT_M
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.18, 0.16, 0.14)
	bmesh.material = bmat
	base.mesh = bmesh
	base.position = Vector3(0.0, BASE_HEIGHT_M * 0.5, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)

	icon = _build_icon()
	add_child(icon)


func _build_icon() -> Node3D:
	if CRATE_MODELS.has(kind):
		return _build_crate(str(CRATE_MODELS[kind]))
	var root := Node3D.new()
	root.name = "Icon"
	root.position = Vector3(0.0, 0.07, 0.0)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.24, 0.25, 0.27)
	steel.metallic = 0.80
	steel.roughness = 0.42
	var plate := MeshInstance3D.new()
	var pmesh := CylinderMesh.new()
	pmesh.top_radius = 1.42
	pmesh.bottom_radius = 1.50
	pmesh.height = 0.07
	pmesh.radial_segments = 12
	pmesh.material = steel
	plate.mesh = pmesh
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(plate)

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.42, 0.43, 0.45)
	rim_mat.metallic = 0.85
	rim_mat.roughness = 0.35
	var rim := MeshInstance3D.new()
	var tmesh := TorusMesh.new()
	tmesh.inner_radius = 1.32
	tmesh.outer_radius = 1.44
	tmesh.rings = 12
	tmesh.ring_segments = 8
	tmesh.material = rim_mat
	rim.mesh = tmesh
	rim.scale = Vector3(1.0, 0.35, 1.0)
	rim.position = Vector3(0.0, 0.032, 0.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)

	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.albedo_color = Color(0.76, 0.11, 0.08)
	arrow_mat.roughness = 0.45
	arrow_mat.metallic = 0.15
	arrow_mat.emission_enabled = true
	arrow_mat.emission = Color(0.82, 0.10, 0.06)
	arrow_mat.emission_energy_multiplier = 0.55
	var bar := BoxMesh.new()
	bar.size = Vector3(0.76, 0.025, 0.17)
	bar.material = arrow_mat
	for z_off: float in [-0.56, 0.0, 0.56]:
		for sx: float in [-1.0, 1.0]:
			var wing := MeshInstance3D.new()
			wing.mesh = bar
			wing.position = Vector3(sx * 0.25, 0.042, z_off + 0.14)
			wing.rotation_degrees = Vector3(0.0, sx * -36.0, 0.0)
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(wing)
	return root


## Generated planked crate (`tools/assets/crates`, 1 m, centred) hovering above the pad, with a
## slight tilt so two faces and the top read at once (spins around Y in `_process`).
func _build_crate(path: String) -> Node3D:
	var icon_root := Node3D.new()
	icon_root.name = "Icon"
	icon_root.position = Vector3(0.0, CRATE_HOVER_M, 0.0)
	var scene: PackedScene = load(path) as PackedScene
	if scene != null:
		var model: Node3D = scene.instantiate() as Node3D
		model.rotation_degrees = Vector3(CRATE_TILT_DEG, 0.0, CRATE_TILT_DEG)
		model.scale = Vector3.ONE * CRATE_SCALE
		icon_root.add_child(model)
	return icon_root
