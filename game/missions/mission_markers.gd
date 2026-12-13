## 3D markers of the running mission goal (T-054), presentation only: a gate (2 posts, a board with
## the question, 3 numbered lanes), answer circles with big floating numbers, or a light beam over a
## reach zone. `show_answer` paints the right zone green and the picked wrong one red.
## Public: `build(goal)`, `clear()`, `show_answer(goal)`, `target_position() -> Vector3`.
class_name MissionMarkers
extends Node3D

const COL_ZONE := Color(1.0, 0.82, 0.2, 0.35)
const COL_RIGHT := Color(0.25, 0.95, 0.35, 0.55)
const COL_WRONG := Color(1.0, 0.25, 0.2, 0.55)
const COL_CARD_ANS := Color(0.06, 0.09, 0.16, 1.0)
## Distinct per-choice highlight colours (no red or green — those are reserved for wrong/right).
const CHOICE_COLORS: Array[Color] = [
	Color(0.22, 0.78, 1.0, 1.0),
	Color(1.0, 0.78, 0.16, 1.0),
	Color(0.76, 0.42, 1.0, 1.0),
]
const COL_CARD_Q := Color(0.08, 0.14, 0.28, 1.0)
const COL_BORDER_Q := Color(0.95, 0.97, 1.0, 1.0)
const COL_GLOW_Q := Color(0.55, 0.88, 1.0, 0.24)
const NUMBER_FONT_PX: int = 210
const NUMBER_PIXEL_M: float = 0.012
const NUMBER_LIFT_M: float = 3.2
const POST_H_M: float = 5.5
const BEAM_H_M: float = 40.0

var _discs: Array[MeshInstance3D] = []
var _badges: Array[Label3D] = []
var _answer_borders: Array[MeshInstance3D] = []
var _answer_glows: Array[MeshInstance3D] = []
var _goal: MissionGoal = null


func _process(_delta: float) -> void:
	if _badges.is_empty():
		return
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	for b: Label3D in _badges:
		if not is_instance_valid(b):
			continue
		var d: Vector3 = cam_pos - b.global_position
		d.y = 0.0
		if d.length_squared() > 0.001:
			b.rotation.y = atan2(d.x, d.z)


func clear() -> void:
	for c: Node in get_children():
		c.queue_free()
	_discs.clear()
	_badges.clear()
	_answer_borders.clear()
	_answer_glows.clear()
	_goal = null


func build(goal: MissionGoal) -> void:
	clear()
	_goal = goal
	if goal == null:
		return
	match goal.kind:
		"pick_zone":
			for i: int in goal.zones.size():
				var z: Dictionary = goal.zones[i]
				var accent: Color = CHOICE_COLORS[i % CHOICE_COLORS.size()]
				var disc_col := Color(accent.r, accent.g, accent.b, 0.36)
				var glow_col := Color(accent.r, accent.g, accent.b, 0.28)
				_discs.append(_disc(z["pos"] as Vector3, float(z["radius"]), disc_col))
				var txt: String = str(int(z["value"]))
				var card_w: float = maxf(3.4, float(txt.length()) * 1.45 + 1.0)
				_badge(txt, (z["pos"] as Vector3) + Vector3.UP * NUMBER_LIFT_M,
					Vector2(card_w, 2.7), COL_CARD_ANS, accent, glow_col,
					Color(1.0, 0.98, 0.90), true)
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
			if i < _answer_borders.size():
				_tint(_answer_borders[i], Color(0.25, 0.98, 0.40, 1.0), true)
				_tint(_answer_glows[i], Color(0.25, 0.98, 0.40, 0.42), false, -1)
		elif v == goal.picked_value:
			_tint(_discs[i], COL_WRONG)
			if i < _answer_borders.size():
				_tint(_answer_borders[i], Color(1.0, 0.28, 0.22, 1.0), true)
				_tint(_answer_glows[i], Color(1.0, 0.28, 0.22, 0.42), false, -1)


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


func _tint(mi: MeshInstance3D, col: Color, opaque: bool = false, priority: int = 0) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if opaque else BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = priority
	mat.albedo_color = col
	mi.material_override = mat


func _badge(text: String, pos: Vector3, card_size: Vector2, bg_col: Color, border_col: Color,
		glow_col: Color, text_col: Color, track_answer: bool) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = NUMBER_FONT_PX
	l.pixel_size = NUMBER_PIXEL_M
	l.outline_size = 32
	l.outline_modulate = Color(0.03, 0.04, 0.08)
	l.modulate = text_col
	l.render_priority = 2
	l.position = pos
	var glow: MeshInstance3D = _plaque_quad(card_size + Vector2(0.9, 0.9), -0.10, glow_col, false, -1)
	var border: MeshInstance3D = _plaque_quad(card_size + Vector2(0.32, 0.32), -0.07, border_col, true, 0)
	var card: MeshInstance3D = _plaque_quad(card_size, -0.04, bg_col, true, 0)
	l.add_child(glow)
	l.add_child(border)
	l.add_child(card)
	add_child(l)
	_badges.append(l)
	if track_answer:
		_answer_borders.append(border)
		_answer_glows.append(glow)
	return l


func _plaque_quad(sz: Vector2, z_off: float, col: Color, opaque: bool, priority: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = sz
	mi.mesh = q
	mi.position = Vector3(0.0, 0.0, z_off)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tint(mi, col, opaque, priority)
	return mi


## Posts at both ends of the 3 lanes + a framed marquee board with the question above the middle lane.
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
	var q_txt: String = "%s = ?" % goal.quiz.text()
	var q_w: float = maxf(9.2, float(q_txt.length()) * 1.15 + 1.4)
	_badge(q_txt, (first + last) * 0.5 + Vector3.UP * (POST_H_M + 1.4),
		Vector2(q_w, 2.9), COL_CARD_Q, COL_BORDER_Q, COL_GLOW_Q, Color(1.0, 1.0, 1.0), false)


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
