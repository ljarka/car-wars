## 3D markers of the running mission goal (T-054), presentation only: a gate (2 posts, a board with
## the question, 3 numbered lanes), answer circles with big floating numbers, a light beam over a
## reach zone, or descending numbered sky-rings (`fly_rings`). `show_answer` paints right/wrong.
## Public: `build(goal)`, `clear()`, `update_progress(goal)`, `show_answer(goal)`, `target_position()`.
class_name MissionMarkers
extends Node3D

const COL_ZONE := Color(1.0, 0.82, 0.2, 0.35)
const COL_RIGHT := Color(0.25, 0.95, 0.35, 0.55)
const COL_WRONG := Color(1.0, 0.25, 0.2, 0.55)
const COL_CARD_ANS := Color(0.06, 0.09, 0.16, 1.0)
## Distinct per-choice highlight colours (no red or green — those are reserved for wrong/right).
const CHOICE_COLORS: Array[Color] = [
	Color(0.22, 0.78, 1.0, 1.0), Color(1.0, 0.78, 0.16, 1.0), Color(0.76, 0.42, 1.0, 1.0),
]
const COL_CARD_Q := Color(0.08, 0.14, 0.28, 1.0)
const COL_BORDER_Q := Color(0.95, 0.97, 1.0, 1.0)
const COL_GLOW_Q := Color(0.55, 0.88, 1.0, 0.24)
const NUMBER_FONT_PX: int = 210
const NUMBER_PIXEL_M: float = 0.012
const NUMBER_LIFT_M: float = 3.2
const COL_RING_ACTIVE := Color(1.0, 0.72, 0.06, 1.0)
const COL_RING_NEXT := Color(0.88, 0.16, 0.92, 1.0)
const COL_RING_DONE := Color(0.16, 0.90, 0.30, 1.0)
const POST_H_M: float = 5.5
const BEAM_H_M: float = 40.0

var _discs: Array[MeshInstance3D] = []
var _rings: Array[MeshInstance3D] = []
var _pickup_beam: MeshInstance3D = null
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
	for arr: Array in [_discs, _rings, _badges, _answer_borders, _answer_glows]:
		arr.clear()
	_pickup_beam = null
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
				_discs.append(_disc(z["pos"] as Vector3, float(z["radius"]), Color(accent.r, accent.g, accent.b, 0.36)))
				var txt: String = str(int(z["value"]))
				_badge(txt, (z["pos"] as Vector3) + Vector3.UP * NUMBER_LIFT_M,
					Vector2(maxf(3.4, float(txt.length()) * 1.45 + 1.0), 2.7), COL_CARD_ANS, accent,
					Color(accent.r, accent.g, accent.b, 0.28), Color(1.0, 0.98, 0.90), true)
			if goal.spec.has("pos") and not goal.spec.has("spots"):
				_gate_frame(goal)
		"reach_zone":
			var z0: Dictionary = goal.zones[0]
			_discs.append(_disc(z0["pos"] as Vector3, float(z0["radius"]), COL_ZONE))
			_beam(z0["pos"] as Vector3)
		"fly_rings":
			_build_rings(goal)
		"paint_shop":
			_build_paint_shop(goal)


## Where the HUD edge arrow points (centre of the zones; active ring / pickup / paint stage).
func target_position() -> Vector3:
	if _goal == null:
		return Vector3.ZERO
	if _goal.kind == "paint_shop":
		if _goal.stage == MissionGoal.STAGE_COLLECT_COINS:
			var csum := Vector3.ZERO
			var cnt: int = 0
			for i: int in _goal.zones.size():
				if i < _goal.collected.size() and not _goal.collected[i]:
					csum += _goal.zones[i]["pos"] as Vector3
					cnt += 1
			if cnt > 0:
				return csum / float(cnt)
		return MissionGoal._vec3(_goal.spec.get("shop_pos", [0, 0, 92]))
	if _goal.kind == "fly_rings":
		if not _goal.has_pickup and _goal.spec.has("pickup_pos"):
			return MissionGoal._vec3(_goal.spec["pickup_pos"])
		if _goal.count < _goal.zones.size():
			return _goal.zones[_goal.count]["pos"] as Vector3
		return _goal.zones[_goal.zones.size() - 1]["pos"] as Vector3 if not _goal.zones.is_empty() else Vector3.ZERO
	if _goal.zones.is_empty():
		return Vector3.ZERO
	var sum := Vector3.ZERO
	for z: Dictionary in _goal.zones:
		sum += z["pos"] as Vector3
	return sum / float(_goal.zones.size())


func update_progress(goal: MissionGoal) -> void:
	if goal == null:
		return
	if goal.kind == "paint_shop":
		var at_shop: bool = goal.stage == MissionGoal.STAGE_VISIT_SHOP or goal.stage == MissionGoal.STAGE_RETURN_SHOP
		if _pickup_beam != null and is_instance_valid(_pickup_beam):
			_pickup_beam.visible = at_shop
		if not _discs.is_empty() and is_instance_valid(_discs[0]):
			_discs[0].visible = at_shop
		for i: int in _rings.size():
			if is_instance_valid(_rings[i]):
				_rings[i].visible = goal.stage == MissionGoal.STAGE_COLLECT_COINS and (i >= goal.collected.size() or not goal.collected[i])
		return
	if goal.kind != "fly_rings":
		return
	if _pickup_beam != null and is_instance_valid(_pickup_beam):
		_pickup_beam.visible = not goal.has_pickup
	for i: int in _rings.size():
		if not is_instance_valid(_rings[i]):
			continue
		if i < goal.count:
			_ring_mat(_rings[i], COL_RING_DONE, 0.35)
		elif i == goal.count:
			_ring_mat(_rings[i], COL_RING_ACTIVE, 0.75)
		else:
			_ring_mat(_rings[i], COL_RING_NEXT, 0.45)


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
	for q: MeshInstance3D in [glow, border, card]:
		l.add_child(q)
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


func _beam(pos: Vector3) -> MeshInstance3D:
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
	return mi


func _ring_mat(mi: MeshInstance3D, col: Color, energy: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.28
	mat.metallic = 0.18
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	mi.material_override = mat


func _build_rings(goal: MissionGoal) -> void:
	if goal.spec.has("pickup_pos"):
		_pickup_beam = _beam(MissionGoal._vec3(goal.spec["pickup_pos"]))
	var yaw_rad: float = deg_to_rad(float(goal.spec.get("yaw_deg", 0.0)))
	var ring_basis: Basis = Basis(Vector3.UP, yaw_rad) * Basis(Vector3.RIGHT, PI * 0.5)
	var torus := TorusMesh.new()
	torus.inner_radius = 4.5
	torus.outer_radius = 6.3
	torus.rings = 32
	torus.ring_segments = 14
	for i: int in goal.zones.size():
		var pos: Vector3 = goal.zones[i]["pos"] as Vector3
		var mi := MeshInstance3D.new()
		mi.name = "Ring_%d" % (i + 1)
		mi.mesh = torus
		mi.transform = Transform3D(ring_basis, pos)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_rings.append(mi)
		var accent: Color = CHOICE_COLORS[i % CHOICE_COLORS.size()]
		_badge(str(i + 1), pos + Vector3.UP * 7.4, Vector2(2.8, 2.5), COL_CARD_ANS, accent,
			Color(accent.r, accent.g, accent.b, 0.25), Color(1.0, 0.98, 0.90), false)
	update_progress(goal)


func _build_paint_shop(goal: MissionGoal) -> void:
	var shop_pos: Vector3 = MissionGoal._vec3(goal.spec.get("shop_pos", [0, 0, 92]))
	_discs.append(_disc(shop_pos, float(goal.spec.get("shop_radius_m", 7.5)), COL_ZONE))
	_pickup_beam = _beam(shop_pos)
	for z: Dictionary in goal.zones:
		var p: Vector3 = z["pos"] as Vector3
		_rings.append(_disc(Vector3(p.x, 0.0, p.z), 2.1, COL_ZONE))
	update_progress(goal)
