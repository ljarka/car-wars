## Car lamps besides the brake lights. Reverse lights (T-030): the model's own `reverse_light`
## glass when present, else two white box lenses. Turn signals (T-031): model materials
## `turn_signal_left` / `turn_signal_right` blink amber on the side the car steers to while the
## smoothed steer passes `vfx.turn_signal_steer_min`, at `vfx.turn_signal_blink_hz` (lit: amber
## glass + glow; off: the model's own glass colour, e.g. clear). Blink time is the visual's
## process delta (scaled: slows with slow-mo, like the wheel spin). Materials come from the
## visual's `override(name, edit) -> BaseMaterial3D`.
## Public: `REVERSE_ON_ENERGY` / `REVERSE_OFF_ENERGY`, `build_reverse(model, override, offset,
## size) -> BaseMaterial3D`, `bind_turn_signals(override)`, `has_turn_signals()`,
## `update_turn_signals(steer, delta)`, `turn_lit(side) -> bool` (side -1 left / 1 right).
class_name VehicleLampRig
extends RefCounted

const REVERSE_MATERIAL: String = "reverse_light"
const REVERSE_LIGHT_COLOR: Color = Color(1.0, 0.96, 0.86)
const REVERSE_ON_ENERGY: float = 4.5
const REVERSE_OFF_ENERGY: float = 0.04
const LEFT_SIGNAL: String = "turn_signal_left"
const RIGHT_SIGNAL: String = "turn_signal_right"
const AMBER: Color = Color(1.0, 0.32, 0.0)
const SIGNAL_ON_ENERGY: float = 3.0
const SIGNAL_OFF_ENERGY: float = 0.0
const CAR_RENDER_LAYER: int = 2

var _left: BaseMaterial3D = null
var _right: BaseMaterial3D = null
## Model glass colour of each signal material (restored when it goes dark).
var _unlit: Dictionary = {}
var _phase: float = 0.0
## -1 left lit, 1 right lit, 0 none.
var _lit: int = 0


## The model's `reverse_light` material (glow set up), else two box lenses added to `model`
## at `offset` (x mirrored) with their shared material. Returns the material to switch.
func build_reverse(model: Node3D, override: Callable, offset: Vector3, size: Vector3) -> BaseMaterial3D:
	var own: BaseMaterial3D = override.call(REVERSE_MATERIAL, _reverse_glow) as BaseMaterial3D
	if own != null:
		return own
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.82, 0.80)
	mat.roughness = 0.2
	_reverse_glow(mat)
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	for sx: float in [-1.0, 1.0]:
		var lens := MeshInstance3D.new()
		lens.name = "ReverseLightL" if sx < 0.0 else "ReverseLightR"
		lens.mesh = box
		lens.position = Vector3(sx * offset.x, offset.y, offset.z)
		lens.layers = CAR_RENDER_LAYER
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(lens)
	return mat


func bind_turn_signals(override: Callable) -> void:
	_left = override.call(LEFT_SIGNAL, _signal_glow) as BaseMaterial3D
	_right = override.call(RIGHT_SIGNAL, _signal_glow) as BaseMaterial3D


func has_turn_signals() -> bool:
	return _left != null or _right != null


## `steer` +1 = right (same sign as `ChassisPhysics.steer_input()`).
func update_turn_signals(steer: float, delta: float) -> void:
	if not has_turn_signals():
		return
	var threshold: float = Tuning.get_float("vfx.turn_signal_steer_min")
	var side: int = 1 if steer > threshold else (-1 if steer < -threshold else 0)
	if side == 0:
		_phase = 0.0
	else:
		_phase = fmod(_phase + delta * Tuning.get_float("vfx.turn_signal_blink_hz"), 1.0)
	_lit = side if _phase < 0.5 else 0
	_show(_left, _lit < 0)
	_show(_right, _lit > 0)


func turn_lit(side: int) -> bool:
	return side != 0 and _lit == side


func _show(m: BaseMaterial3D, lit: bool) -> void:
	if m == null:
		return
	m.emission_energy_multiplier = SIGNAL_ON_ENERGY if lit else SIGNAL_OFF_ENERGY
	m.albedo_color = AMBER if lit else _unlit[m] as Color


func _reverse_glow(m: BaseMaterial3D) -> void:
	m.emission_enabled = true
	m.emission = REVERSE_LIGHT_COLOR
	m.emission_energy_multiplier = REVERSE_OFF_ENERGY


func _signal_glow(m: BaseMaterial3D) -> void:
	_unlit[m] = m.albedo_color
	m.emission_enabled = true
	m.emission = AMBER
	m.emission_energy_multiplier = SIGNAL_OFF_ENERGY
