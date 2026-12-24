## Light snowfall (T-057): one small particle volume that follows the active camera, flakes stay in
## world space. Presentation only; `vfx.low_quality` halves the flakes. Flake mesh
## and texture: `frost_pass.tscn`. Public: none.
extends GPUParticles3D

const FLAKES: int = 600
const LOW_AMOUNT_RATIO: float = 0.5
const BOX_M: Vector3 = Vector3(15.0, 7.0, 15.0)
## Volume centre ahead of and above the camera.
const AHEAD_M: float = 11.0
const SPEC: Dictionary = {
	"direction": Vector3(0.35, -1.0, 0.15), "spread": 14.0, "initial_velocity_min": 1.4,
	"initial_velocity_max": 2.4, "gravity": Vector3.ZERO, "scale_min": 0.5, "scale_max": 1.3,
}


func _ready() -> void:
	amount = FLAKES
	lifetime = 6.0
	preprocess = 6.0
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_aabb = AABB(-BOX_M * 2.0, BOX_M * 4.0)
	var process: ParticleProcessMaterial = ParticlePresets.build(SPEC)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = BOX_M
	process_material = process
	_apply_quality()
	Tuning.tuning_changed.connect(_on_tuning_changed)


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var ahead: Vector3 = -cam.global_transform.basis.z
	ahead.y = 0.0
	global_position = cam.global_position + ahead.normalized() * AHEAD_M + Vector3.UP * BOX_M.y * 0.5


func _apply_quality() -> void:
	amount_ratio = LOW_AMOUNT_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "vfx.low_quality":
		_apply_quality()
