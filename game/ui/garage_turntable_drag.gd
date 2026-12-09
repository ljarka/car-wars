## Garage turntable spin + finger/mouse drag (T-029). The pedestal spins on its own; dragging over
## the 3D view turns it with the finger (`controls.garage_drag_deg_per_px`), a release keeps a short
## fling that decays, and after `controls.garage_resume_delay_s` without touch the auto-spin eases
## back in. Touch arrives as emulated mouse events (Godot's default), so one code path serves both.
## Public: `dragging`, `handle(event) -> bool` (true = consumed), `step(delta)`, `auto_speed()`.
class_name GarageTurntableDrag
extends RefCounted

const AUTO_RAD_PER_S: float = 0.55
const RESUME_RAMP_S: float = 0.8
const FLING_DECAY: float = 4.0      # 1/s, exponential
const FLING_MAX_RAD_PER_S: float = 9.0
const VELOCITY_SMOOTH: float = 0.35
const RELEASE_STILL_MS: int = 120  # finger held still this long before lifting = no fling

var dragging: bool = false

var _turntable: Node3D
var _idle_s: float = 0.0
var _fling: float = 0.0
var _drag_vel: float = 0.0
var _last_move_ms: int = 0


func _init(turntable: Node3D) -> void:
	_turntable = turntable
	_idle_s = INF  # spinning from the start


func handle(event: InputEvent) -> bool:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		dragging = button.pressed
		if dragging:
			_fling = 0.0
			_drag_vel = 0.0
			_last_move_ms = Time.get_ticks_msec()
		else:
			var still_ms: int = Time.get_ticks_msec() - _last_move_ms
			_fling = 0.0 if still_ms > RELEASE_STILL_MS else clampf(_drag_vel, -FLING_MAX_RAD_PER_S, FLING_MAX_RAD_PER_S)
			_idle_s = 0.0
		return true
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and dragging:
		var turn: float = deg_to_rad(motion.relative.x * Tuning.get_float("controls.garage_drag_deg_per_px"))
		_turntable.rotate_y(turn)
		var now: int = Time.get_ticks_msec()
		var dt: float = maxf((now - _last_move_ms) / 1000.0, 0.001)
		_drag_vel = lerpf(_drag_vel, turn / dt, VELOCITY_SMOOTH)
		_last_move_ms = now
		return true
	return false


func step(delta: float) -> void:
	if dragging:
		return
	_idle_s += delta
	_fling *= exp(-FLING_DECAY * delta)
	_turntable.rotate_y((_fling + auto_speed()) * delta)


## Current auto-spin speed: 0 right after release, eased back to full after the resume delay.
func auto_speed() -> float:
	if dragging:
		return 0.0
	var t: float = (_idle_s - Tuning.get_float("controls.garage_resume_delay_s")) / RESUME_RAMP_S
	return AUTO_RAD_PER_S * smoothstep(0.0, 1.0, t)
