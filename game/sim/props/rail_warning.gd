## Warning before and during a train (T-058), readable without sound: alternating red lamps on the
## crossing signals and over both tunnels, a pulsing red line along the rails, crossing bells.
## Presentation only; reads `Train.schedule` of its parent. Public: none.
class_name RailWarning
extends Node3D

const BELL: String = "res://assets/generated/train_sfx/crossing_bell.wav"
const FLASH: String = "res://assets/generated/textures/flash.png"
const SIGNAL_X: PackedFloat32Array = [-40.0, -30.0, 30.0, 40.0]
const SIGNAL_Z: float = 4.2
const LAMP: Vector3 = Vector3(0.34, 2.45, 0.24)
const PORTAL: Vector3 = Vector3(79.9, 7.7, 1.3)
const BLINK_HZ: float = 1.6
const LINE_M: float = 160.0
const LINE_Z: float = 2.5
const LINE_WIDTH_M: float = 1.2
const RED: Color = Color(1.0, 0.1, 0.05)

var _train: Train = null
var _lamps: Array[MultiMeshInstance3D] = []
var _line: StandardMaterial3D = null
var _bells: Array[AudioStreamPlayer3D] = []


func _ready() -> void:
	_train = get_parent() as Train
	for phase: int in 2:
		_lamps.append(_build_lamps(phase))
	_build_line()
	for x: float in [-35.0, 35.0]:
		var bell := AudioStreamPlayer3D.new()
		bell.bus = AudioCatalog.SFX_BUS
		bell.stream = AudioCatalog.load_stream(BELL, true)
		bell.unit_size = 14.0
		bell.max_distance = 140.0
		bell.position = Vector3(x, 3.0, 0.0)
		add_child(bell)
		_bells.append(bell)
	visible = false


func _process(_delta: float) -> void:
	var on: bool = _train.schedule.warning
	if on != visible:
		visible = on
		_ring(on)
	if not on:
		return
	var beat: float = _train.clock_s() * BLINK_HZ
	_lamps[0].visible = fposmod(beat, 1.0) < 0.5
	_lamps[1].visible = not _lamps[0].visible
	_line.albedo_color = Color(RED, 0.2 + 0.7 * absf(sin(beat * PI)))


func _ring(on: bool) -> void:
	for bell: AudioStreamPlayer3D in _bells:
		if not on:
			bell.stop()
		elif AudioServer.get_driver_name() != AudioDirector.SILENT_DRIVER:
			bell.volume_db = Tuning.get_float("audio.sfx_volume_db") - 4.0
			bell.play()


func _build_lamps(phase: int) -> MultiMeshInstance3D:
	var spots: Array[Transform3D] = []
	var hand: float = -1.0 if phase == 0 else 1.0
	for x: float in SIGNAL_X:
		for side: float in [-1.0, 1.0]:   # both lamps of a signal face away from the track
			spots.append(Transform3D(Basis.IDENTITY, Vector3(x + hand * LAMP.x * side, LAMP.y, side * (SIGNAL_Z + LAMP.z))))
	for end: float in [-1.0, 1.0]:
		spots.append(Transform3D(Basis.from_scale(Vector3.ONE * 2.6), Vector3(end * PORTAL.x, PORTAL.y, hand * PORTAL.z)))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = load(FLASH) as Texture2D
	mat.albedo_color = RED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 2.2)
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i: int in spots.size():
		mm.set_instance_transform(i, spots[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _build_line() -> void:
	_line = StandardMaterial3D.new()
	_line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var strip := PlaneMesh.new()
	strip.size = Vector2(LINE_M, LINE_WIDTH_M)
	strip.material = _line
	for side: float in [-1.0, 1.0]:
		var mi := MeshInstance3D.new()
		mi.mesh = strip
		mi.position = Vector3(0.0, 0.1, side * LINE_Z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
