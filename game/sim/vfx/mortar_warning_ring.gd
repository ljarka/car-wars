## Sky Mortar ground warning ring (T-011, presentation only): hidden until `show_after_s`, then
## pulses on the landing point until the impact (`finish()` from `projectile_exploded`, or
## `impact_after_s` + grace) and frees itself. Times run on the scaled process delta, so slow-mo
## stretches the warning exactly like the shell's flight (`SimClock`). Sized to the blast radius.
## Public: `setup(show_after_s, impact_after_s, radius_m)`, `finish()`, `shown`.
class_name MortarWarningRing
extends Node3D

const SCENE: String = "res://sim/vfx/mortar_warning_ring.tscn"
const PULSE_HZ: float = 4.0
const GRACE_S: float = 0.3
const LIFT_M: float = 0.06
const DISC_ALPHA: float = 0.28

var shown: bool = false

var _show_at: float = 0.0
var _end_at: float = 1.0
var _t: float = 0.0
var _mat: StandardMaterial3D = null
var _disc_mat: StandardMaterial3D = null


func setup(show_after_s: float, impact_after_s: float, radius_m: float) -> void:
	_show_at = maxf(0.0, show_after_s)
	_end_at = maxf(_show_at, impact_after_s) + GRACE_S
	scale = Vector3(radius_m, 1.0, radius_m)
	visible = false
	var ring: MeshInstance3D = $Ring as MeshInstance3D
	_mat = (ring.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	ring.material_override = _mat
	_disc_mat = _mat.duplicate() as StandardMaterial3D
	($Disc as MeshInstance3D).material_override = _disc_mat


func finish() -> void:
	queue_free()


func _ready() -> void:
	position.y += LIFT_M


func _process(delta: float) -> void:
	_t += delta
	if _t >= _end_at:
		queue_free()
		return
	if _t < _show_at:
		return
	shown = true
	visible = true
	var k: float = 0.5 + 0.5 * sin((_t - _show_at) * TAU * PULSE_HZ)
	var grow: float = 0.85 + 0.15 * k
	($Ring as Node3D).scale = Vector3(grow, 1.0, grow)
	if _mat != null:
		_mat.albedo_color.a = 0.55 + 0.4 * k
		_disc_mat.albedo_color.a = DISC_ALPHA * (0.5 + 0.5 * k)
