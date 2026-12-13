## Per-car juice (T-007c, ADR 0016 item 2): tyre dust (moving fast or drifting on the ground;
## white water spray instead while wading, ADR 0017),
## Boost exhaust flames + rear glow, and skid marks under the rear wheels while drifting or
## braking. Reads the parent `ChassisPhysics` (and its `Visual.braking`); presentation only.
## `vfx.low_quality` halves particle counts (Low preset). Public: `skid_marks`.
extends Node3D

const BOOST_LIGHT_ENERGY: float = 3.0
const LOW_AMOUNT_RATIO: float = 0.5
const MIN_GROUNDED_CORNERS: int = 2
## Rear wheel contact points in car space (body centre origin), metres.
const REAR_CONTACT_X: float = 0.62
const REAR_CONTACT_Z: float = 1.0
const DUST_TINT: Color = Color(0.82, 0.58, 0.4)
const DUST: Dictionary = {
	"direction": Vector3(0, 0.8, 1), "spread": 35.0, "initial_velocity_min": 0.8,
	"initial_velocity_max": 2.4, "gravity": Vector3(0, 0.4, 0), "damping_min": 1.0,
	"damping_max": 2.0, "scale_min": 0.7, "scale_max": 1.6, "angle_min": -180.0,
	"angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0,
	"ramp": [[0.0, Color(DUST_TINT, 0.0)], [0.15, Color(DUST_TINT, 0.7)], [1.0, Color(DUST_TINT, 0.0)]],
}
const SPRAY_TINT: Color = Color(0.76, 0.94, 1.0)
const SPRAY: Dictionary = {
	"direction": Vector3(0, 1.7, 0.9), "spread": 48.0, "initial_velocity_min": 2.8,
	"initial_velocity_max": 6.0, "gravity": Vector3(0, -7.2, 0), "damping_min": 0.4,
	"damping_max": 0.9, "scale_min": 0.7, "scale_max": 1.55, "angle_min": -180.0,
	"angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0,
	"ramp": [[0.0, Color(SPRAY_TINT, 0.0)], [0.1, Color(SPRAY_TINT, 0.92)], [1.0, Color(SPRAY_TINT, 0.0)]],
}
const FLAME: Dictionary = {
	"direction": Vector3(0, 0.04, 1), "spread": 6.0, "initial_velocity_min": 4.5,
	"initial_velocity_max": 7.5, "gravity": Vector3(0, 0.3, 0), "scale_min": 0.35,
	"scale_max": 0.72, "angle_min": -180.0, "angle_max": 180.0, "anim_speed_min": 1.0,
	"anim_speed_max": 1.0,
}

var skid_marks: SkidMarks

var _car: ChassisPhysics
var _visual: Node
var _wet: bool = false
var _landing_dust_s: float = 0.0
var _exhausts: Array[GPUParticles3D] = []
var _exhaust_markers: Array[Node3D] = []
var _front_spray: Array[GPUParticles3D] = []
@onready var _dust: Array[GPUParticles3D] = [$DustL, $DustR]
@onready var _exhaust: GPUParticles3D = $Exhaust
@onready var _boost_light: OmniLight3D = $BoostLight


func _ready() -> void:
	_car = get_parent() as ChassisPhysics
	if _car != null:
		_car.landed.connect(func(_v: float) -> void: _landing_dust_s = 0.28)
	_visual = _car.get_node_or_null("Visual") if _car != null else null
	skid_marks = $SkidMarks
	var dust: ParticleProcessMaterial = ParticlePresets.build(DUST)
	for d: GPUParticles3D in _dust:
		d.process_material = dust
	_bind_exhausts()
	_apply_quality()
	Tuning.tuning_changed.connect(func(key: String, _v: Variant) -> void:
		if key == "vfx.low_quality":
			_apply_quality())


func _bind_exhausts() -> void:
	var flame_mat: ParticleProcessMaterial = ParticlePresets.build(FLAME)
	_exhaust.process_material = flame_mat
	var found: Array[Node3D] = []
	if _car != null:
		for mname: String in ["exhaust_l", "exhaust_r"]:
			var m: Node3D = _car.find_child(mname, true, false) as Node3D
			if m != null:
				found.append(m)
	if found.is_empty():
		_exhausts = [_exhaust]
		_exhaust_markers = []
		return
	_exhaust_markers = found
	_exhausts = [_exhaust]
	for i: int in range(1, found.size()):
		var dup: GPUParticles3D = _exhaust.duplicate() as GPUParticles3D
		dup.name = "Exhaust_%d" % i
		add_child(dup)
		dup.process_material = flame_mat
		_exhausts.append(dup)


func _physics_process(delta: float) -> void:
	if _car == null:
		return
	if _landing_dust_s > 0.0:
		_landing_dust_s = maxf(0.0, _landing_dust_s - delta)
	var speed: float = absf(_car.forward_speed())
	var grounded: bool = _car.grounded_corners() >= MIN_GROUNDED_CORNERS
	var wet: bool = _car.in_water()
	if wet != _wet:
		# Dust emitters turn into water spray while wading: same material re-tuned in place.
		_wet = wet
		ParticlePresets.apply(_dust[0].process_material as ParticleProcessMaterial,
				SPRAY if wet else DUST)
	var min_speed: float = Tuning.get_float("vfx.dust_min_speed_mps") * (0.3 if wet else 1.0)
	var kicking: bool = grounded and (speed > min_speed or _car.drifting or _landing_dust_s > 0.0)
	for d: GPUParticles3D in _dust:
		d.emitting = kicking
	var front_wet: bool = wet and grounded and speed > min_speed
	if front_wet and _front_spray.is_empty():
		var spray_mat: ParticleProcessMaterial = ParticlePresets.build(SPRAY)
		for sx: float in [-REAR_CONTACT_X, REAR_CONTACT_X]:
			var fs := GPUParticles3D.new()
			fs.position = Vector3(sx, _dust[0].position.y, -REAR_CONTACT_Z)
			fs.amount = _dust[0].amount
			fs.lifetime = _dust[0].lifetime
			fs.draw_pass_1 = _dust[0].draw_pass_1
			fs.process_material = spray_mat
			fs.emitting = false
			add_child(fs)
			_front_spray.append(fs)
	for fs: GPUParticles3D in _front_spray:
		fs.emitting = front_wet
	_sync_exhaust_positions()
	for ex: GPUParticles3D in _exhausts:
		ex.emitting = _car.boosting
	_boost_light.visible = _car.boosting
	_boost_light.light_energy = BOOST_LIGHT_ENERGY if _car.boosting else 0.0
	var braking: bool = _visual != null and bool(_visual.get("braking"))
	var skidding: bool = grounded and not wet and speed > Tuning.get_float("vfx.skid_min_speed_mps") \
		and (_car.drifting or braking)
	var ground_y: float = -_ride_height()
	var xf: Transform3D = _car.global_transform
	skid_marks.track(0, xf * Vector3(-REAR_CONTACT_X, ground_y, REAR_CONTACT_Z), skidding)
	skid_marks.track(1, xf * Vector3(REAR_CONTACT_X, ground_y, REAR_CONTACT_Z), skidding)


func _sync_exhaust_positions() -> void:
	if _exhaust_markers.is_empty():
		return
	var avg: Vector3 = Vector3.ZERO
	var count: int = 0
	for i: int in _exhaust_markers.size():
		var m: Node3D = _exhaust_markers[i]
		if m != null and is_instance_valid(m) and i < _exhausts.size():
			_exhausts[i].global_position = m.global_position
			avg += m.global_position
			count += 1
	if count > 0:
		_boost_light.global_position = avg / float(count) + _car.global_transform.basis.z * 0.35


func _ride_height() -> float:
	return float(_visual.call("ride_height")) if _visual != null and _visual.has_method("ride_height") \
		else 0.0


func _apply_quality() -> void:
	var ratio: float = LOW_AMOUNT_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0
	for d: GPUParticles3D in _dust:
		d.amount_ratio = ratio
	for ex: GPUParticles3D in _exhausts:
		ex.amount_ratio = ratio
