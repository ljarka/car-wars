## Seagulls circling over the lagoon (T-060): one `MultiMesh` of simple birds; the shader flaps the
## wings, this script only moves the birds along slow, wide circles. Presentation only (each phone
## has its own birds). Public: none.
extends MultiMeshInstance3D

const BIRDS: int = 9
const RADIUS_MIN_M: float = 26.0
const RADIUS_MAX_M: float = 62.0
const HEIGHT_MIN_M: float = 13.0
const HEIGHT_MAX_M: float = 26.0
const SPEED_MPS: float = 7.5
const BANK_RAD: float = 0.35
const MATERIAL: String = "res://assets/look/seagull.tres"

var _time_s: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _bird()
	multimesh.instance_count = BIRDS
	material_override = load(MATERIAL) as Material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-90.0, 0.0, -90.0), Vector3(180.0, 40.0, 180.0))
	_place()


func _process(delta: float) -> void:
	_time_s += delta
	_place()


func _place() -> void:
	for i: int in BIRDS:
		var f: float = float(i) / float(BIRDS)
		var radius: float = lerpf(RADIUS_MIN_M, RADIUS_MAX_M, fposmod(f * 5.0 + 0.13, 1.0))
		var way: float = 1.0 if i % 3 != 0 else -1.0
		var a: float = f * TAU * 2.0 + way * _time_s * SPEED_MPS / radius
		var centre := Vector3(cos(f * TAU) * 14.0, 0.0, sin(f * TAU) * 14.0)
		var y: float = lerpf(HEIGHT_MIN_M, HEIGHT_MAX_M, f) + sin(_time_s * 0.3 + f * 9.0) * 1.5
		var pos: Vector3 = centre + Vector3(cos(a) * radius, y, sin(a) * radius)
		var ahead := Vector3(-sin(a) * way, 0.0, cos(a) * way)
		var turn: Basis = Basis.looking_at(ahead, Vector3.UP) * Basis(Vector3.BACK, -BANK_RAD * way)
		multimesh.set_instance_transform(i, Transform3D(turn, pos))


## Body and two bent wings, 1.5 m across, nose to -Z. UV.x = distance from the body (flap weight).
func _bird() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var root_f := Vector3(0.05 * side, 0.03, -0.16)
		var root_b := Vector3(0.05 * side, 0.03, 0.14)
		var mid_f := Vector3(0.38 * side, 0.05, -0.20)
		var mid_b := Vector3(0.38 * side, 0.05, 0.05)
		var tip := Vector3(0.80 * side, 0.03, 0.08)
		for v: Vector3 in [root_f, mid_f, mid_b, root_f, mid_b, root_b, mid_f, tip, mid_b]:
			_vertex(st, v, absf(v.x) / 0.8)
		var nose := Vector3(0.0, 0.0, -0.42)
		var tail := Vector3(0.0, 0.03, 0.40)
		var flank := Vector3(0.08 * side, 0.0, -0.08)
		for v: Vector3 in [nose, flank, Vector3(0.0, 0.08, -0.1), Vector3(0.0, 0.08, -0.1), flank, tail,
				nose, flank, Vector3(0.0, -0.08, -0.08), Vector3(0.0, -0.08, -0.08), flank, tail]:
			_vertex(st, v, 0.0)
	return st.commit()


func _vertex(st: SurfaceTool, v: Vector3, wing: float) -> void:
	st.set_uv(Vector2(wing, 0.0))
	st.set_normal(Vector3.UP)
	st.add_vertex(v)
