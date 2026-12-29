## Look and sound of the `Train` (T-058), under its body: engine, wagons, turning wheels with side
## rods, headlight, steam, snow thrown by the plough, chuffing and whistle. Presentation only; reads
## `Train.schedule`. A vehicle is drawn only while part of it is inside the tunnels' back walls.
## `vfx.low_quality` halves the particles. Public: `WAGONS`.
class_name TrainVisual
extends Node3D

const KIT: String = "res://assets/generated/alpine_kit/%s.glb"
const SFX: String = "res://assets/generated/train_sfx/%s.wav"
const WAGONS: PackedStringArray = ["wagon_box", "wagon_logs", "wagon_tank", "wagon_box", "wagon_logs",
	"wagon_box", "wagon_tank", "wagon_logs"]
const ENGINE_M: float = 15.4
const WAGON_M: float = 9.0
const WHEEL_R: float = 0.72
const WHEEL_Y: float = 0.85
const WHEEL_X: float = 0.95
const AXLES_Z: PackedFloat32Array = [4.35, 5.9, 7.45]
const PIN_R: float = 0.32
const LOW_AMOUNT_RATIO: float = 0.5
const STEAM: Dictionary = {
	"direction": Vector3(0.0, 1.0, 0.25), "spread": 9.0, "initial_velocity_min": 6.0,
	"initial_velocity_max": 8.5, "gravity": Vector3(0.6, 0.5, 0.0), "damping_min": 2.0, "damping_max": 3.2,
	"scale_min": 0.8, "scale_max": 1.7, "angle_min": -180.0, "angle_max": 180.0,
	"anim_speed_min": 1.0, "anim_speed_max": 1.0, "color": Color(1.3, 1.4, 1.55),
	"ramp": [[0.0, Color(0.95, 0.96, 1.0, 0.0)], [0.08, Color(0.96, 0.97, 1.0, 0.85)],
		[0.5, Color(0.9, 0.93, 0.98, 0.45)], [1.0, Color(0.9, 0.93, 0.98, 0.0)]],
}
const SNOW: Dictionary = {
	"spread": 20.0, "initial_velocity_min": 6.0, "initial_velocity_max": 11.0,
	"gravity": Vector3(0.0, -9.0, 0.0), "scale_min": 0.6, "scale_max": 1.4, "angle_min": -180.0,
	"angle_max": 180.0, "anim_speed_min": 1.0, "anim_speed_max": 1.0, "color": Color(1.5, 1.55, 1.65),
	"ramp": [[0.0, Color(1.0, 1.0, 1.0, 0.0)], [0.1, Color(1.0, 1.0, 1.0, 0.9)], [1.0, Color(1.0, 1.0, 1.0, 0.0)]],
}

var _train: Train = null
var _vehicles: Array[Node3D] = []
var _wheels: MultiMeshInstance3D = null
var _rods: Array[MeshInstance3D] = []
var _chug: AudioStreamPlayer3D = null
var _whistle: AudioStreamPlayer3D = null
var _was_warning: bool = false
@onready var _steam: GPUParticles3D = $Steam
@onready var _snow: Array[GPUParticles3D] = [$SnowL, $SnowR]


func _ready() -> void:
	_train = get_parent().get_parent() as Train
	_add_vehicle("locomotive", 0.0)
	for i: int in WAGONS.size():
		_add_vehicle(WAGONS[i], ENGINE_M + float(i) * WAGON_M)
	_build_wheels()
	_build_headlight()
	_steam.process_material = ParticlePresets.build(STEAM)
	for i: int in 2:
		var spec: Dictionary = SNOW.duplicate()
		spec["direction"] = Vector3(-1.0 if i == 0 else 1.0, 0.55, 0.1)
		_snow[i].process_material = ParticlePresets.build(spec)
	_apply_quality()
	Tuning.tuning_changed.connect(_on_tuning_changed)
	_chug = _player("train_chug", true, 26.0)
	_whistle = _player("train_whistle", false, 45.0)


func _process(_delta: float) -> void:
	var s: TrainSchedule = _train.schedule
	if s.warning and not _was_warning:
		_sound(_whistle)
	_was_warning = s.warning
	_steam.emitting = s.running and _vehicles[0].visible
	for p: GPUParticles3D in _snow:
		p.emitting = _steam.emitting
	if not s.running:
		_chug.stop()
		return
	if not _chug.playing:
		_sound(_chug)
	for i: int in _vehicles.size():
		var front: float = _vehicles[i].position.z
		var back: float = front + (ENGINE_M if i == 0 else WAGON_M)
		var x_front: float = s.nose_x * s.dir - front   # along the direction of travel
		_vehicles[i].visible = x_front > -TrainSchedule.ENTRY_X \
				and x_front - (back - front) < TrainSchedule.ENTRY_X
	_turn_wheels(-s.nose_x * s.dir / WHEEL_R)


func _turn_wheels(angle: float) -> void:
	_wheels.visible = _vehicles[0].visible
	for i: int in 6:
		var side: float = -1.0 if i < 3 else 1.0
		var a: float = angle + (PI * 0.5 if side > 0.0 else 0.0)
		_wheels.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.RIGHT, a),
				Vector3(side * WHEEL_X, WHEEL_Y, AXLES_Z[i % 3])))
	for k: int in 2:
		var pin: Vector3 = Basis(Vector3.RIGHT, angle + (PI * 0.5 if k == 1 else 0.0)) * Vector3(0.0, 0.0, -PIN_R)
		_rods[k].position = Vector3((-1.0 if k == 0 else 1.0) * (WHEEL_X + 0.16), WHEEL_Y + pin.y, AXLES_Z[1] + pin.z)
		_rods[k].visible = _wheels.visible


func _add_vehicle(piece: String, z: float) -> void:
	var node: Node3D = (load(KIT % piece) as PackedScene).instantiate() as Node3D
	node.position.z = z
	add_child(node)
	_vehicles.append(node)


func _build_wheels() -> void:
	var scene: Node = (load(KIT % "train_wheel") as PackedScene).instantiate()
	var source: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = source.mesh
	mm.instance_count = 6
	scene.free()
	_wheels = MultiMeshInstance3D.new()
	_wheels.multimesh = mm
	_wheels.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	add_child(_wheels)
	var bar := BoxMesh.new()
	bar.size = Vector3(0.07, 0.13, AXLES_Z[2] - AXLES_Z[0] + 0.3)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.74, 0.77)
	steel.roughness = 0.35
	bar.material = steel
	for _i: int in 2:
		var rod := MeshInstance3D.new()
		rod.mesh = bar
		rod.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(rod)
		_rods.append(rod)


func _build_headlight() -> void:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.93, 0.72)
	for spot: Array in [[Vector3(0.0, 3.32, 1.80), 0.21], [Vector3(-0.95, 1.62, 1.62), 0.13], [Vector3(0.95, 1.62, 1.62), 0.13]]:
		var lens := SphereMesh.new()
		lens.radius = float(spot[1])
		lens.height = float(spot[1]) * 1.4
		lens.radial_segments = 12
		lens.rings = 6
		lens.material = glow
		var mi := MeshInstance3D.new()
		mi.mesh = lens
		mi.position = spot[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vehicles[0].add_child(mi)


func _player(sound: String, loop: bool, size: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = AudioCatalog.SFX_BUS
	p.stream = AudioCatalog.load_stream(SFX % sound, loop)
	p.unit_size = size
	p.max_distance = 260.0
	p.position = Vector3(0.0, 3.0, 3.0)
	add_child(p)
	return p


func _sound(p: AudioStreamPlayer3D) -> void:
	if AudioServer.get_driver_name() == AudioDirector.SILENT_DRIVER:
		return
	p.volume_db = Tuning.get_float("audio.sfx_volume_db")
	p.play()


func _apply_quality() -> void:
	var ratio: float = LOW_AMOUNT_RATIO if Tuning.get_bool("vfx.low_quality") else 1.0
	for p: GPUParticles3D in [_steam, _snow[0], _snow[1]]:
		p.amount_ratio = ratio


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "vfx.low_quality":
		_apply_quality()
