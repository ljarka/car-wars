## Waterfall of the Paradise Island hill (T-060): a spring on the plateau that runs over the edge
## and falls into the pool (south side; the layout turns a second one to the north), with a cloud of
## spray at the foot. Presentation only: the pool below is part of the `Ocean` zone. Public: none.
extends Node3D

const MATERIAL: String = "res://assets/look/waterfall.tres"
const WIDTH_M: float = 3.4
const SPRING_Z: float = 5.3
const LIP := Vector2(6.7, 5.12)     # z, y of the edge
const FOOT := Vector2(14.0, -0.62)
const ACROSS: int = 4
const FLOW_ROWS: int = 4
const FALL_ROWS: int = 12
const LOW_AMOUNT_RATIO: float = 0.5
const MIST: Dictionary = {
	"color": Color(1.0, 1.0, 1.0), "direction": Vector3(0.0, 1.0, 0.45), "spread": 50.0,
	"initial_velocity_min": 0.5, "initial_velocity_max": 2.1, "gravity": Vector3(0.0, -0.5, 0.0),
	"scale_min": 0.9, "scale_max": 2.0, "angle_min": -180.0, "angle_max": 180.0,
	"anim_speed_min": 1.0, "anim_speed_max": 1.0,
	"ramp": [[0.0, Color(1.0, 1.0, 1.0, 0.0)], [0.25, Color(1.0, 1.0, 1.0, 0.42)], [1.0, Color(1.0, 1.0, 1.0, 0.0)]],
}

@onready var _mist: GPUParticles3D = $Mist
var _length_m: float = 0.0


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Sheet"
	mi.mesh = _sheet()
	var mat: ShaderMaterial = load(MATERIAL) as ShaderMaterial
	mat.set_shader_parameter(&"length_m", _length_m)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var process: ParticleProcessMaterial = ParticlePresets.build(MIST)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(WIDTH_M * 0.6, 0.1, 0.7)
	_mist.process_material = process
	_mist.position = Vector3(0.0, FOOT.y + 0.2, FOOT.x)
	_apply_quality()
	Tuning.tuning_changed.connect(_on_tuning_changed)


func _sheet() -> ArrayMesh:
	var path: Array[Vector2] = []
	for i: int in FLOW_ROWS:
		path.append(Vector2(lerpf(SPRING_Z, LIP.x, float(i) / float(FLOW_ROWS)), LIP.y))
	for i: int in FALL_ROWS + 1:
		var t: float = float(i) / float(FALL_ROWS)
		path.append(Vector2(lerpf(LIP.x, FOOT.x, t), lerpf(LIP.y, FOOT.y, t * t)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along: float = 0.0
	for r: int in path.size():
		if r > 0:
			along += path[r].distance_to(path[r - 1])
		for c: int in ACROSS + 1:
			var u: float = float(c) / float(ACROSS)
			var bulge: float = sin(u * PI) * 0.25 * float(r) / float(path.size())
			st.set_uv(Vector2(u, along))
			st.add_vertex(Vector3((u - 0.5) * WIDTH_M, path[r].y, path[r].x + bulge))
	_length_m = along
	for r: int in path.size() - 1:
		for c: int in ACROSS:
			var i: int = r * (ACROSS + 1) + c
			for k: int in [i, i + 1, i + ACROSS + 1, i + 1, i + ACROSS + 2, i + ACROSS + 1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


func _apply_quality() -> void:
	_mist.amount_ratio = LOW_AMOUNT_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "vfx.low_quality":
		_apply_quality()
