## Vigilante 8-style Garage drop-in & stiff suspension reaction animator (`GarageScreen`).
## Drops a newly selected car fast from above the turntable with full wheel droop, plays a layered
## heavy impact + suspension slam on touchdown, and drives a punchy, stiff 3-DOF spring-damper
## (heave with bump-stop, pitch, roll) while clamping every wheel in turntable space so tyres
## NEVER sink below the pedestal floor.
class_name GarageDropAnim
extends RefCounted

const DROP_HEIGHT_M: float = 4.8
const DROP_INIT_VEL: float = -3.8
const GRAVITY_MPS2: float = 72.0
const AIR_DROOP_MODEL: float = -0.10
## Per-car max upward wheel compression (world m) matching each model's wheel-arch clearance
## (`(arch_radius - wheel_radius) * model_scale`) so tyres never clip through the fenders.
const CAR_TRAVEL: Dictionary = {
	"prototype": {"bump": -0.072, "pitch": 0.050, "roll": 0.040},
	"interceptor": {"bump": -0.072, "pitch": 0.050, "roll": 0.040},
	"crusher": {"bump": -0.105, "pitch": 0.070, "roll": 0.055},
	"bruiser": {"bump": -0.135, "pitch": 0.085, "roll": 0.070},
	"viper": {"bump": -0.175, "pitch": 0.105, "roll": 0.085},
}
const WHEEL_NAMES: PackedStringArray = [
	"wheel-front-left", "wheel-front-right", "wheel-back-left", "wheel-back-right",
]
const SETTLE_EPS: float = 0.0015

var _car: Node3D = null
var _turntable: Node3D = null
var _base_y: float = 0.0
var _wheels: Array[Node3D] = []
var _wheel_rest_y: PackedFloat32Array = PackedFloat32Array()
var _wheel_floor_y: PackedFloat32Array = PackedFloat32Array()
var _model_scale_y: float = 1.0

var _active: bool = false
var _falling: bool = false
var _drop_y: float = 0.0
var _drop_vel: float = 0.0
var _heave: float = 0.0
var _heave_vel: float = 0.0
var _pitch: float = 0.0
var _pitch_vel: float = 0.0
var _roll: float = 0.0
var _roll_vel: float = 0.0
var _bounced_once: bool = false

var _k_heave: float = 195.0
var _c_heave: float = 13.5
var _bump_stop_m: float = -0.08
var _max_pitch: float = 0.06
var _max_roll: float = 0.05
var _mass_t: float = 0.5
var _roll_dir: float = 1.0
var _vehicle_id: String = "prototype"
var _sfx_player: AudioStreamPlayer = null
var _sfx_started: bool = false


func bind(car: Node3D, base_y: float, turntable: Node3D, mass_kg: float,
		drop_in: bool, sfx_player: AudioStreamPlayer = null, vehicle_id: String = "") -> void:
	_car = car
	_base_y = base_y
	_turntable = turntable
	_sfx_player = sfx_player
	_vehicle_id = vehicle_id if vehicle_id != "" else "prototype"
	_mass_t = clampf((mass_kg - 860.0) / 1340.0, 0.0, 1.0)
	var lim: Dictionary = CAR_TRAVEL.get(vehicle_id, {"bump": -0.075, "pitch": 0.055, "roll": 0.045})
	_bump_stop_m = float(lim["bump"])
	_max_pitch = float(lim["pitch"])
	_max_roll = float(lim["roll"])
	# Stiff, punchy suspension springs (heavier trucks compress slightly slower, light buggy snaps).
	_k_heave = lerpf(240.0, 165.0, _mass_t)
	_c_heave = lerpf(15.5, 11.8, _mass_t)
	_reset_state()
	_apply_car_transform(0.0)
	_capture_wheels()
	_preload_landing_sfx()
	if drop_in:
		_active = true
		_falling = true
		_drop_y = DROP_HEIGHT_M
		_drop_vel = DROP_INIT_VEL
		_roll_dir = -_roll_dir
		_pitch = _max_pitch * 0.75
		_roll = _max_roll * 0.55 * _roll_dir
		_apply_pose()


func is_active() -> bool:
	return _active


func is_falling() -> bool:
	return _falling


func step(delta: float) -> void:
	if not _active or _car == null or not is_instance_valid(_car):
		return
	var dt: float = minf(delta, 0.05)
	if _falling:
		_drop_vel -= GRAVITY_MPS2 * dt
		_drop_y += _drop_vel * dt
		if _drop_y <= 0.0:
			_on_touchdown(absf(_drop_vel))
		elif not _sfx_started and time_to_touchdown() <= sound_lead_s():
			_play_landing_sfx()
		_apply_pose()
		return
	# Stiff 3-DOF spring-damper with a per-car mechanical bump-stop matching wheel-arch clearance.
	var a_h: float = -_k_heave * _heave - _c_heave * _heave_vel
	_heave_vel += a_h * dt
	_heave += _heave_vel * dt
	if _heave < _bump_stop_m:
		_heave = _bump_stop_m
		if _heave_vel < 0.0:
			_heave_vel = -_heave_vel * 0.42
	elif _heave > 0.14:
		_heave = 0.14
	# Detect secondary mini-settle thud after the first sharp rebound.
	if not _bounced_once and _heave > 0.04 and _heave_vel < 0.0:
		_bounced_once = true
	var a_p: float = -175.0 * _pitch - 11.0 * _pitch_vel
	_pitch_vel += a_p * dt
	_pitch = clampf(_pitch + _pitch_vel * dt, -_max_pitch, _max_pitch)
	var a_r: float = -155.0 * _roll - 10.0 * _roll_vel
	_roll_vel += a_r * dt
	_roll = clampf(_roll + _roll_vel * dt, -_max_roll, _max_roll)
	_apply_pose()
	if absf(_heave) < SETTLE_EPS and absf(_heave_vel) < 0.02 \
			and absf(_pitch) < SETTLE_EPS and absf(_pitch_vel) < 0.02 \
			and absf(_roll) < SETTLE_EPS and absf(_roll_vel) < 0.02:
		_reset_state()
		_apply_pose()


func _on_touchdown(hit_speed: float) -> void:
	_falling = false
	_drop_y = 0.0
	_drop_vel = 0.0
	var slam: float = clampf(hit_speed * 0.24, 3.8, 5.6) * lerpf(0.92, 1.16, _mass_t)
	_heave_vel = -slam
	_pitch_vel = -2.8 * lerpf(0.95, 1.15, _mass_t)
	_roll_vel = 1.65 * _roll_dir
	if not _sfx_started:
		_play_landing_sfx()


## Seconds until the falling car touches the pedestal (0 once landed / not falling).
func time_to_touchdown() -> float:
	if not _falling:
		return 0.0
	var v_down: float = -_drop_vel
	return (-v_down + sqrt(v_down * v_down + 2.0 * GRAVITY_MPS2 * _drop_y)) / GRAVITY_MPS2 if _drop_y > 0.0 else 0.0


## How early the landing sound starts so it is heard on impact (T-029): the phone's audio output
## latency (`audio.garage_drop_lead_ms`, Android reports none), on desktop the driver's own.
static func sound_lead_s() -> float:
	if OS.has_feature("mobile"):
		return Tuning.get_float("audio.garage_drop_lead_ms") / 1000.0
	return AudioServer.get_output_latency()


func is_sound_started() -> bool:
	return _sfx_started


## Loads the car's landing sound when it spawns, so touchdown never waits for the disk (T-029).
func _preload_landing_sfx() -> void:
	_sfx_started = false
	if _sfx_player == null or not is_instance_valid(_sfx_player):
		return
	_sfx_player.stop()
	_sfx_player.stream = AudioCatalog.load_stream(AudioCatalog.garage_drop_for(_vehicle_id), false)


func _play_landing_sfx() -> void:
	_sfx_started = true
	if _sfx_player == null or not is_instance_valid(_sfx_player) or _sfx_player.stream == null:
		return
	_sfx_player.pitch_scale = 1.0
	_sfx_player.volume_db = lerpf(0.0, 3.0, _mass_t) + Tuning.get_float("audio.sfx_volume_db")
	_sfx_player.play()


func _capture_wheels() -> void:
	_wheels.clear()
	_wheel_rest_y.clear()
	_wheel_floor_y.clear()
	_model_scale_y = 1.0
	if _car == null:
		return
	var visual: Node3D = _car.get_node_or_null("Visual") as Node3D
	if visual == null or visual.get_child_count() == 0:
		return
	var model: Node3D = visual.get_child(0) as Node3D
	if model == null:
		return
	_model_scale_y = maxf(absf(model.scale.y), 0.1)
	for wname: String in WHEEL_NAMES:
		var w: Node3D = model.find_child(wname, true, false) as Node3D
		if w != null:
			_wheels.append(w)
			_wheel_rest_y.append(w.position.y)
			_wheel_floor_y.append(_wheel_turntable_y(w))


func _wheel_turntable_y(w: Node3D) -> float:
	if _turntable != null and is_instance_valid(_turntable) and _turntable.is_inside_tree() \
			and w.is_inside_tree():
		return _turntable.to_local(w.global_position).y
	return _base_y


func _reset_state() -> void:
	_active = false
	_falling = false
	_drop_y = 0.0
	_drop_vel = 0.0
	_heave = 0.0
	_heave_vel = 0.0
	_pitch = 0.0
	_pitch_vel = 0.0
	_roll = 0.0
	_roll_vel = 0.0
	_bounced_once = false


func _apply_car_transform(y_off: float) -> void:
	if _car == null or not is_instance_valid(_car):
		return
	_car.position = Vector3(0.0, _base_y + y_off, 0.0)
	_car.rotation = Vector3(_pitch, PI, _roll)


func _apply_pose() -> void:
	if _car == null or not is_instance_valid(_car):
		return
	var y_off: float = _drop_y if _falling else _heave
	_apply_car_transform(y_off)
	var y_scale: float = _model_scale_y * maxf(cos(_pitch) * cos(_roll), 0.7)
	for i: int in range(_wheels.size()):
		var w: Node3D = _wheels[i]
		if not is_instance_valid(w):
			continue
		w.position.y = _wheel_rest_y[i] + (AIR_DROOP_MODEL if _falling else 0.0)
		var cur_y: float = _wheel_turntable_y(w)
		var floor_y: float = _wheel_floor_y[i]
		if cur_y < floor_y:
			# Exact compensation in model space: tyres NEVER penetrate the pedestal floor.
			w.position.y += (floor_y - cur_y) / y_scale
		elif not _falling and _heave > 0.0:
			# Slight wheel droop during upward rebound, still clamped above floor.
			var droop: float = minf(_heave * 0.55 / y_scale, 0.08)
			w.position.y -= droop
			var after_y: float = _wheel_turntable_y(w)
			if after_y < floor_y:
				w.position.y += (floor_y - after_y) / y_scale


## Builds the 3D back graffiti wall and left/right concrete side walls on the 7x7 `room` bay.
## Returns the back-wall `StandardMaterial3D` so `GarageScreen` can swap `albedo_texture` per car.
static func build_room_walls(room: Node3D) -> StandardMaterial3D:
	var back_mat: StandardMaterial3D = StandardMaterial3D.new()
	back_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back_mat.albedo_color = Color(0.92, 0.88, 0.84, 1.0)
	var back: MeshInstance3D = MeshInstance3D.new()
	var back_q: QuadMesh = QuadMesh.new()
	back_q.size = Vector2(7.0, 3.35)
	back.mesh = back_q
	back.material_override = back_mat
	back.position = Vector3(0.0, 1.48, -3.5)
	room.add_child(back)
	var side_mat: StandardMaterial3D = StandardMaterial3D.new()
	side_mat.albedo_color = Color(0.14, 0.115, 0.105, 1.0)
	side_mat.albedo_texture = load("res://assets/generated/textures/surface_noise.png") as Texture2D
	side_mat.uv1_scale = Vector3(2.0, 1.4, 1.0)
	side_mat.roughness = 0.90
	for sx: float in [-1.0, 1.0]:
		var wall: MeshInstance3D = MeshInstance3D.new()
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(7.0, 4.4)
		wall.mesh = q
		wall.material_override = side_mat
		wall.position = Vector3(sx * 3.5, 2.18, 0.0)
		wall.rotation = Vector3(0.0, -sx * PI * 0.5, 0.0)
		room.add_child(wall)
	return back_mat
