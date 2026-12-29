## Hit feedback of the Battle HUD (T-067), driven by `sim_event` + replicated cars (Guest-safe):
## a short X where the local player's shot landed (bigger and orange for heavy damage) and a red arc
## near the screen centre pointing to where damage came from. Shape and place carry the meaning, not
## only colour. Real time, so slow-mo does not stretch it. `MOUSE_FILTER_IGNORE`: never takes a touch.
## Public: `setup(camera, cars, local_slot, authority)`, `marker_left_s()`, `threat_count()`,
## static `screen_angle(cam_basis, from, to)`.
class_name HitFeedback
extends Control

const MARKER_S: float = 0.22
const HEAVY_DMG: int = 20
const MARKER_COLOR: Color = Color(1.0, 0.97, 0.88)
const HEAVY_COLOR: Color = Color(1.0, 0.55, 0.12)
const RIM: Color = Color(0.08, 0.05, 0.03, 0.8)
const THREAT_COLOR: Color = Color(0.95, 0.16, 0.1)
const THREAT_HALF_ARC: float = deg_to_rad(20.0)
const THREAT_WIDTH_PX: float = 16.0
## Arc radius as a share of the view height: inside the HUD buttons and clear of the own car.
const THREAT_RADIUS: float = 0.33
const MAX_THREATS: int = 4
const POINTS: int = 14

var _camera: Camera3D = null
var _cars: Array[ChassisPhysics] = []
var _slot: int = 0
var _auth: Node = null
var _who: HitAttribution = HitAttribution.new()
var _marker_left: float = 0.0
var _marker_pos: Vector3 = Vector3.ZERO
var _marker_heavy: bool = false
## `{"key": int, "from": Vector3, "left": float, "power": float}`; one arc per attacker.
var _threats: Array[Dictionary] = []
var _last_ms: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_last_ms = RealClock.now_ms()


func setup(camera: Camera3D, cars: Array[ChassisPhysics], local_slot: int, authority: Node = null) -> void:
	_camera = camera
	_cars = cars
	_slot = local_slot
	_auth = authority if authority != null else Authority
	_auth.sim_event.connect(_on_sim_event)


func _exit_tree() -> void:
	if _auth != null and is_instance_valid(_auth) and _auth.sim_event.is_connected(_on_sim_event):
		_auth.sim_event.disconnect(_on_sim_event)


func marker_left_s() -> float:
	return _marker_left


func threat_count() -> int:
	return _threats.size()


## Clockwise angle from straight up on the screen: 0 = ahead of the camera, PI/2 = to its right.
static func screen_angle(cam_basis: Basis, from: Vector3, to: Vector3) -> float:
	var d: Vector3 = to - from
	var fwd: Vector3 = Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z)
	var right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z)
	return atan2(d.dot(right.normalized()), d.dot(fwd.normalized()))


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	_who.note(kind, data)
	if kind == &"round_start":
		_threats.clear()
		_marker_left = 0.0
		queue_redraw()
	elif kind == &"hit_confirmed":
		var attacker: int = _who.attacker(data, _cars.size())
		if int(data.get("target", -1)) == _slot:
			_add_threat(data, attacker)
		elif attacker == _slot:
			_marker_left = MARKER_S
			_marker_pos = data.get("pos", Vector3.ZERO) as Vector3
			_marker_heavy = int(data.get("dmg", 0)) >= HEAVY_DMG or int(data.get("hp_after", 1)) <= 0
			queue_redraw()


func _add_threat(data: Dictionary, attacker: int) -> void:
	var source: String = str(data.get("source", ""))
	if attacker < 0 and not source.begins_with("prop:"):
		return  # rams, falls and trains: the player saw it, and `pos` is the own car
	var from: Vector3 = data.get("pos", Vector3.ZERO) as Vector3
	if attacker >= 0 and attacker < _cars.size() and is_instance_valid(_cars[attacker]):
		from = _cars[attacker].global_position
	var power: float = clampf(float(int(data.get("dmg", 0))) / float(HEAVY_DMG), 0.45, 1.0)
	for t: Dictionary in _threats:
		if int(t["key"]) == attacker:
			t["power"] = maxf(power, float(t["power"]) * _fade(t))
			t["from"] = from
			t["left"] = Tuning.get_float("vfx.hit_direction_s")
			return
	if _threats.size() >= MAX_THREATS:
		_threats.pop_front()
	_threats.append({"key": attacker, "from": from, "left": Tuning.get_float("vfx.hit_direction_s"),
		"power": power})


func _fade(t: Dictionary) -> float:
	return clampf(float(t["left"]) / maxf(Tuning.get_float("vfx.hit_direction_s") * 0.6, 0.01), 0.0, 1.0)


func _process(_delta: float) -> void:
	var now: float = RealClock.now_ms()
	var dt: float = clampf((now - _last_ms) / 1000.0, 0.0, 0.1)
	_last_ms = now
	if _marker_left <= 0.0 and _threats.is_empty():
		return
	if get_tree().paused:
		return
	_marker_left = maxf(0.0, _marker_left - dt)
	for i: int in range(_threats.size() - 1, -1, -1):
		_threats[i]["left"] = float(_threats[i]["left"]) - dt
		if float(_threats[i]["left"]) <= 0.0:
			_threats.remove_at(i)
	queue_redraw()


func _draw() -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	if _slot < _cars.size() and is_instance_valid(_cars[_slot]):
		for t: Dictionary in _threats:
			_draw_threat(screen_angle(_camera.global_basis, _cars[_slot].global_position,
					t["from"] as Vector3), float(t["power"]) * _fade(t))
	if _marker_left > 0.0 and not _camera.is_position_behind(_marker_pos):
		_draw_marker(_camera.unproject_position(_marker_pos), _marker_left / MARKER_S)


func _draw_threat(angle: float, alpha: float) -> void:
	var center: Vector2 = size * 0.5
	var radius: float = size.y * THREAT_RADIUS
	var a: float = angle - PI * 0.5  # canvas angles start at +X
	draw_arc(center, radius, a - THREAT_HALF_ARC, a + THREAT_HALF_ARC, POINTS,
			Color(RIM, RIM.a * alpha), THREAT_WIDTH_PX + 6.0)
	draw_arc(center, radius, a - THREAT_HALF_ARC, a + THREAT_HALF_ARC, POINTS,
			Color(THREAT_COLOR, alpha), THREAT_WIDTH_PX)
	var dir := Vector2.from_angle(a)
	var tip: Vector2 = center + dir * (radius + 34.0)
	var base: Vector2 = center + dir * (radius + 6.0)
	var side: Vector2 = dir.orthogonal() * 22.0
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), Color(THREAT_COLOR, alpha))


func _draw_marker(at: Vector2, left: float) -> void:
	var reach: float = (30.0 if _marker_heavy else 20.0) * (1.0 + 0.35 * left)
	var color: Color = HEAVY_COLOR if _marker_heavy else MARKER_COLOR
	for i: int in 4:
		var dir := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(i))
		draw_line(at + dir * reach * 0.42, at + dir * reach, Color(RIM, RIM.a * left), 9.0)
		draw_line(at + dir * reach * 0.42, at + dir * reach, Color(color, minf(1.0, left * 2.0)), 5.0)
