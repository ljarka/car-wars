## 3D markers of the running mission goal (T-054), presentation only: a gate (2 posts, a board with
## the question, 3 numbered lanes), answer circles with big floating numbers, or a light beam over a
## reach zone. `show_answer` paints the right zone green and the picked wrong one red.
## Public: `build(goal)`, `clear()`, `show_answer(goal)`, `target_position() -> Vector3`.
class_name MissionMarkers
extends Node3D

const COL_ZONE := Color(1.0, 0.82, 0.2, 0.35)
const COL_RIGHT := Color(0.25, 0.95, 0.35, 0.55)
const COL_WRONG := Color(1.0, 0.25, 0.2, 0.55)
const NUMBER_FONT_PX: int = 220
const NUMBER_PIXEL_M: float = 0.012
const NUMBER_LIFT_M: float = 3.2
const POST_H_M: float = 5.5
const BEAM_H_M: float = 40.0

var _discs: Array[MeshInstance3D] = []
var _goal: MissionGoal = null


func clear() -> void:
	for c: Node in get_children():
		c.queue_free()
	_discs.clear()
	_goal = null


func build(goal: MissionGoal) -> void:
	clear()
	_goal = goal
	if goal == null:
		return
	match goal.kind:
		"pick_zone":
			for z: Dictionary in goal.zones:
				_discs.append(_disc(z["pos"] as Vector3, float(z["radius"]), COL_ZONE))
				_number(str(int(z["value"])), (z["pos"] as Vector3) + Vector3.UP * NUMBER_LIFT_M)
			if goal.spec.has("pos") and not goal.spec.has("spots"):
				_gate_frame(goal)
		"reach_zone":
			var z0: Dictionary = goal.zones[0]
			_discs.append(_disc(z0["pos"] as Vector3, float(z0["radius"]), COL_ZONE))
			_beam(z0["pos"] as Vector3)


## Where the HUD edge arrow points (centre of the zones; ZERO when the goal has no place).
func target_position() -> Vector3:
	if _goal == null or _goal.zones.is_empty():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for z: Dictionary in _goal.zones:
		sum += z["pos"] as Vector3
	return sum / float(_goal.zones.size())


func show_answer(goal: MissionGoal) -> void:
	if goal == null or goal.quiz == null:
		return
	for i: int in mini(_discs.size(), goal.zones.size()):
		var v: int = int(goal.zones[i]["value"])
		if v == goal.quiz.answer:
			_tint(_discs[i], COL_RIGHT)
		elif v == goal.picked_value:
			_tint(_discs[i], COL_WRONG)


func _disc(pos: Vector3, radius: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.06
	mi.mesh = m
	mi.position = pos + Vector3.UP * 0.12
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tint(mi, col)
	add_child(mi)
	return mi


func _tint(mi: MeshInstance3D, col: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mi.material_override = mat


func _number(text: String, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = NUMBER_FONT_PX
	l.pixel_size = NUMBER_PIXEL_M
	l.outline_size = 48
	l.outline_modulate = Color(0.05, 0.05, 0.1)
	l.modulate = Color(1.0, 0.95, 0.55)
	l.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	l.position = pos
	add_child(l)
	return l


## Posts at both ends of the 3 lanes + a board with the question above the middle lane.
func _gate_frame(goal: MissionGoal) -> void:
	var first: Vector3 = goal.zones[0]["pos"]
	var last: Vector3 = goal.zones[goal.zones.size() - 1]["pos"]
	var half: Vector3 = (last - first).normalized() * float(goal.zones[0]["radius"])
	for p: Vector3 in [first - half, last + half]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.4, POST_H_M, 0.4)
		post.mesh = pm
		post.position = p + Vector3.UP * POST_H_M * 0.5
		_tint(post, Color(0.95, 0.95, 0.98))
		add_child(post)
	var q: Label3D = _number("%s = ?" % goal.quiz.text(), (first + last) * 0.5 + Vector3.UP * (POST_H_M + 1.2))
	q.modulate = Color(1.0, 1.0, 1.0)


func _beam(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.9
	m.bottom_radius = 0.9
	m.height = BEAM_H_M
	mi.mesh = m
	mi.position = pos + Vector3.UP * BEAM_H_M * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tint(mi, Color(1.0, 0.85, 0.25, 0.3))
	add_child(mi)
