## 2D top-down minimap for Mission Mode (T-054/T-055): renders the arena's roads, water and
## platforms from `layout.json`, the player's car as a directional arrow, and the active mission
## target as a pulsing beacon so kids can orient themselves in large towns.
## Public: `setup(layout, car)`, `set_target_pos(pos, active, zone_positions)`.
class_name MissionMinimap
extends Control

const MAP_SIZE_PX: float = 210.0
const PAD_PX: float = 10.0
const COL_BG := Color(0.06, 0.09, 0.14, 0.84)
const COL_BORDER := Color(1.0, 0.76, 0.22, 0.95)
const COL_ROAD := Color(0.36, 0.40, 0.46, 0.85)
const COL_WATER := Color(0.18, 0.56, 0.88, 0.78)
const COL_BLOCK := Color(0.24, 0.30, 0.38, 0.65)
const COL_GUIDE := Color(1.0, 0.86, 0.28, 0.42)
const COL_TARGET := Color(1.0, 0.82, 0.15, 1.0)
const COL_CAR := Color(0.22, 0.96, 0.48, 1.0)

var _car: Node3D = null
var _half_m: float = 150.0
var _roads: Array[Dictionary] = []
var _waters: Array[Rect2] = []
var _blocks: Array[Rect2] = []
var _has_target: bool = false
var _target_world: Vector3 = Vector3.ZERO
var _zones_world: Array[Vector3] = []
var _pulse: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	offset_left = 18.0
	offset_top = 18.0
	offset_right = 18.0 + MAP_SIZE_PX
	offset_bottom = 18.0 + MAP_SIZE_PX
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(layout: Dictionary, car: Node3D) -> void:
	_car = car
	_roads.clear()
	_waters.clear()
	_blocks.clear()
	var g: Dictionary = layout.get("ground", {}) as Dictionary
	var gs: Array = g.get("size", [300.0, 300.0]) as Array
	_half_m = maxf(float(gs[0]), float(gs[1])) * 0.52
	for r: Variant in layout.get("roads", []):
		var d: Dictionary = r as Dictionary
		var p: Vector3 = LayoutSchema.vec3(d["pos"])
		var sz: Array = d["size"] as Array
		_roads.append({"x": p.x, "z": p.z, "w": float(sz[0]), "h": float(sz[1]),
			"yaw": deg_to_rad(float(d.get("yaw_deg", 0.0)))})
	var zones: Dictionary = layout.get("zones", {}) as Dictionary
	var isl: Dictionary = zones.get("islands", {}) as Dictionary
	if isl.has("lake_pos") and isl.has("lake_size"):
		var lp: Vector3 = LayoutSchema.vec3(isl["lake_pos"])
		var ls: Array = isl["lake_size"] as Array
		_waters.append(Rect2(lp.x - float(ls[0]) * 0.5, lp.z - float(ls[1]) * 0.5, float(ls[0]), float(ls[1])))
	var db: Dictionary = zones.get("drawbridge", {}) as Dictionary
	if db.has("canal_pos") and db.has("canal_size"):
		var cp: Vector3 = LayoutSchema.vec3(db["canal_pos"])
		var cs: Array = db["canal_size"] as Array
		_waters.append(Rect2(cp.x - float(cs[0]) * 0.5, cp.z - float(cs[1]) * 0.5, float(cs[0]), float(cs[1])))
	for b: Variant in layout.get("blocks", []):
		var bd: Dictionary = b as Dictionary
		var bp: Vector3 = LayoutSchema.vec3(bd["pos"])
		var bsz: Vector3 = LayoutSchema.vec3(bd["size"])
		if bsz.x >= 4.0 and bsz.z >= 4.0 and bsz.y >= 1.5:
			_blocks.append(Rect2(bp.x - bsz.x * 0.5, bp.z - bsz.z * 0.5, bsz.x, bsz.z))
	queue_redraw()


func set_target_pos(pos: Vector3, active: bool, zone_positions: Array[Vector3] = []) -> void:
	_has_target = active
	_target_world = pos
	_zones_world = zone_positions
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_pulse = fmod(_pulse + delta * 3.2, TAU)
	queue_redraw()


func _world_to_map(wx: float, wz: float) -> Vector2:
	var inner: float = MAP_SIZE_PX - PAD_PX * 2.0
	var nx: float = clampf((wx / _half_m) * 0.5 + 0.5, 0.0, 1.0)
	var nz: float = clampf((wz / _half_m) * 0.5 + 0.5, 0.0, 1.0)
	return Vector2(PAD_PX + nx * inner, PAD_PX + nz * inner)


func _world_rect(r: Rect2) -> Rect2:
	var tl: Vector2 = _world_to_map(r.position.x, r.position.y)
	var br: Vector2 = _world_to_map(r.end.x, r.end.y)
	return Rect2(tl, br - tl)


func _draw() -> void:
	var full := Rect2(Vector2.ZERO, Vector2(MAP_SIZE_PX, MAP_SIZE_PX))
	draw_rect(full, COL_BG, true)
	for wr: Rect2 in _waters:
		draw_rect(_world_rect(wr), COL_WATER, true)
	var scale_px: float = (MAP_SIZE_PX - PAD_PX * 2.0) / (_half_m * 2.0)
	for r: Dictionary in _roads:
		var c: Vector2 = _world_to_map(float(r["x"]), float(r["z"]))
		var hw: float = maxf(1.2, float(r["w"]) * scale_px * 0.5)
		var hh: float = maxf(1.2, float(r["h"]) * scale_px * 0.5)
		var yaw: float = -float(r["yaw"])
		draw_set_transform(c, yaw, Vector2.ONE)
		draw_rect(Rect2(-hw, -hh, hw * 2.0, hh * 2.0), COL_ROAD, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for br: Rect2 in _blocks:
		draw_rect(_world_rect(br), COL_BLOCK, true)
	var car_pt: Vector2 = Vector2.ZERO
	var has_car: bool = _car != null and is_instance_valid(_car)
	if has_car:
		var cp: Vector3 = _car.global_position
		car_pt = _world_to_map(cp.x, cp.z)
	if _has_target:
		var tp: Vector2 = _world_to_map(_target_world.x, _target_world.z)
		if has_car:
			draw_line(car_pt, tp, COL_GUIDE, 2.0, true)
		for zp: Vector3 in _zones_world:
			draw_circle(_world_to_map(zp.x, zp.z), 3.5, Color(1.0, 0.85, 0.25, 0.75))
		var ring_r: float = 8.0 + 4.0 * (0.5 + 0.5 * sin(_pulse))
		draw_arc(tp, ring_r, 0.0, TAU, 24, Color(1.0, 0.82, 0.15, 0.8), 2.2, true)
		draw_circle(tp, 5.5, Color(0.1, 0.08, 0.04, 0.95))
		draw_circle(tp, 4.0, COL_TARGET)
	if has_car:
		var fwd: Vector3 = -_car.global_transform.basis.z
		var dir := Vector2(fwd.x, fwd.z)
		dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2(0.0, -1.0)
		var right := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([car_pt + dir * 9.0, car_pt - dir * 6.0 + right * 6.0, car_pt - dir * 6.0 - right * 6.0])
		draw_colored_polygon(tri, COL_CAR)
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0.04, 0.08, 0.06), 1.6, true)
	draw_rect(full, COL_BORDER, false, 2.5)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(MAP_SIZE_PX * 0.5 - 4.0, 14.0), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 13, COL_BORDER)
