## Off-screen opponent edge arrow with distance readout (T-017b, specs/game-design.md §10).
## Pure presentation (`MOUSE_FILTER_IGNORE`): projects the opponent into viewport space; when
## behind the camera or outside the safe area, draws a directional chevron + metre label pinned
## to the safe-area border. Public: `set_targets(camera, local_car, foe_car)`, `safe_area`, `fill_color`,
## `is_offscreen()`.
class_name EdgeArrow
extends Control

const MARGIN_PX: float = 54.0
const ARROW_LEN: float = 24.0
const ARROW_HALF_W: float = 15.0
const RIM_COL: Color = Color(0.08, 0.05, 0.03, 0.92)
const TEXT_COL: Color = Color(0.99, 0.96, 0.88, 0.96)

var safe_area: Rect2 = Rect2()
var fill_color: Color = Color(0.15, 0.78, 0.96, 0.94)

var _camera: Camera3D = null
var _local: Node3D = null
var _foe: Node3D = null
var _offscreen: bool = false
var _pos: Vector2 = Vector2.ZERO
var _dir: Vector2 = Vector2.RIGHT
var _dist_m: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func set_targets(camera: Camera3D, local_car: Node3D, foe_car: Node3D) -> void:
	_camera = camera
	_local = local_car
	_foe = foe_car


func is_offscreen() -> bool:
	return _offscreen


func _process(_delta: float) -> void:
	var was: bool = _offscreen
	_offscreen = false
	if _camera == null or not is_instance_valid(_camera) \
			or _foe == null or not is_instance_valid(_foe):
		if was:
			queue_redraw()
		return
	var target_pos: Vector3 = _foe.global_position + Vector3.UP * 1.2
	var behind: bool = _camera.is_position_behind(target_pos)
	var screen: Vector2 = _camera.unproject_position(target_pos)
	var vp: Rect2 = get_viewport_rect()
	var area: Rect2 = safe_area if safe_area.size.x > 10.0 else vp
	var inner: Rect2 = area.grow(-MARGIN_PX)
	if not behind and inner.has_point(screen):
		if was:
			queue_redraw()
		return
	var center: Vector2 = area.get_center()
	var delta_v: Vector2 = (center - screen) if behind else (screen - center)
	if delta_v.length_squared() < 1.0:
		delta_v = Vector2(0.0, -1.0)
	_dir = delta_v.normalized()
	var hx: float = maxf(inner.size.x * 0.5, 40.0)
	var hy: float = maxf(inner.size.y * 0.5, 40.0)
	var sx: float = hx / absf(_dir.x) if absf(_dir.x) > 0.001 else INF
	var sy: float = hy / absf(_dir.y) if absf(_dir.y) > 0.001 else INF
	_pos = center + _dir * minf(sx, sy)
	var ref_pos: Vector3 = _local.global_position if (_local != null and is_instance_valid(_local)) \
			else _camera.global_position
	_dist_m = roundi(ref_pos.distance_to(_foe.global_position))
	_offscreen = true
	queue_redraw()


func _draw() -> void:
	if not _offscreen:
		return
	var perp: Vector2 = Vector2(-_dir.y, _dir.x)
	var tip: Vector2 = _pos + _dir * ARROW_LEN
	var base: Vector2 = _pos - _dir * (ARROW_LEN * 0.4)
	var pts: PackedVector2Array = PackedVector2Array([
		tip, base + perp * ARROW_HALF_W, base - perp * ARROW_HALF_W,
	])
	draw_colored_polygon(pts, fill_color)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), RIM_COL, 3.0, true)
	var font: Font = get_theme_default_font()
	if font != null:
		var txt: String = "%dm" % _dist_m
		var lbl_pos: Vector2 = _pos - _dir * 34.0 + Vector2(-20.0, 6.0)
		draw_string(font, lbl_pos + Vector2(1.5, 1.5), txt, HORIZONTAL_ALIGNMENT_CENTER, 44.0, 18, RIM_COL)
		draw_string(font, lbl_pos, txt, HORIZONTAL_ALIGNMENT_CENTER, 44.0, 18, TEXT_COL)
