## Skid marks (T-007c): world-space ring buffer of flat tread quads in one `MultiMesh` (one draw
## call). `track(wheel, contact_point, active)` lays a segment every `SEGMENT_M` while active;
## the oldest segment is reused when the buffer is full (`MAX_SEGMENTS`, half on Low).
## Public: `track(wheel, point, active)`, `segment_count()`, `clear()`.
class_name SkidMarks
extends MultiMeshInstance3D

const MAX_SEGMENTS: int = 256
const SEGMENT_M: float = 0.45
const WIDTH_M: float = 0.28
const LIFT_M: float = 0.025
const WHEELS: int = 2
const TEXTURE: String = "res://assets/generated/textures/skid.png"

var _last: Array[Vector3] = []
var _active: Array[bool] = []
var _next: int = 0
var _used: int = 0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(WIDTH_M, SEGMENT_M)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = load(TEXTURE)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	quad.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = quad
	multimesh.instance_count = MAX_SEGMENTS
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in WHEELS:
		_last.append(Vector3.ZERO)
		_active.append(false)


func track(wheel: int, point: Vector3, active: bool) -> void:
	if not active:
		_active[wheel] = false
		return
	if not _active[wheel]:
		_active[wheel] = true
		_last[wheel] = point
		return
	var step: Vector3 = point - _last[wheel]
	step.y = 0.0
	if step.length() < SEGMENT_M:
		return
	var mid: Vector3 = (_last[wheel] + point) * 0.5 + Vector3.UP * LIFT_M
	var forward: Vector3 = step.normalized()
	var basis: Basis = Basis(forward.cross(Vector3.UP).normalized(), Vector3.UP, -forward)
	multimesh.set_instance_transform(_next, Transform3D(basis, mid))
	_next = (_next + 1) % _limit()
	_used = mini(_used + 1, _limit())
	multimesh.visible_instance_count = _used
	_last[wheel] = point


func segment_count() -> int:
	return _used


func clear() -> void:
	_used = 0
	_next = 0
	multimesh.visible_instance_count = 0


func _limit() -> int:
	return MAX_SEGMENTS / 2 if Tuning.get_bool("vfx.low_quality") else MAX_SEGMENTS
