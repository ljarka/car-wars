## Cosmetic barrel spin + aim-assist turret swivel for a weapon pod with a `spin` mesh node
## (the Auto-Cannon gatling). Reacts only to `sim_event` `weapon_fired` of its own `player_slot`
## + `weapon_id` (ADR 0015: Host and Guest look the same): each shot tops the spin up to `MAX_RPS`
## and swivels the pod toward the aimed `dir`, then winds down and re-centers.
## Public: `setup(authority, player_slot, weapon_id)`, `spin_rps`, `aim_yaw`.
class_name PodSpinner
extends Node

## Spin-up / wind-down and turret swivel feel (content of the gatling model, not gameplay).
const MAX_RPS: float = 6.0
const SPIN_DOWN_S: float = 0.7
const AIM_HOLD_S: float = 0.45
const AIM_TRACK_SPEED: float = 16.0
const AIM_RETURN_SPEED: float = 6.0
const MAX_PITCH_RAD: float = 0.21  # ~12 deg

var spin_rps: float = 0.0
var aim_yaw: float = 0.0
var _aim_target_yaw: float = 0.0
var _aim_target_pitch: float = 0.0
var _aim_hold_s: float = 0.0
var _target: Node3D = null
var _auth: Node = null
var _slot: int = -1
var _weapon_id: int = 0


func setup(authority: Node, player_slot: int, p_weapon_id: int) -> void:
	_slot = player_slot
	_weapon_id = p_weapon_id
	if _auth != null and is_instance_valid(_auth) and _auth.is_connected(&"sim_event", _on_sim_event):
		_auth.disconnect(&"sim_event", _on_sim_event)
	_auth = authority
	if _auth != null:
		_auth.connect(&"sim_event", _on_sim_event)


func _ready() -> void:
	_target = get_parent().find_child("spin", true, false) as Node3D


func _exit_tree() -> void:
	if _auth != null and is_instance_valid(_auth) and _auth.is_connected(&"sim_event", _on_sim_event):
		_auth.disconnect(&"sim_event", _on_sim_event)


func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind != &"weapon_fired" or int(data.get("player_slot", -1)) != _slot \
			or int(data.get("weapon_id", 0)) != _weapon_id:
		return
	spin_rps = MAX_RPS
	var pod: Node3D = get_parent() as Node3D
	var mount: Node3D = pod.get_parent() as Node3D if pod != null else null
	var world_dir: Vector3 = data.get("dir", Vector3.ZERO) as Vector3
	if mount != null and world_dir.length_squared() > 0.01:
		var local_dir: Vector3 = (mount.global_basis.inverse() * world_dir).normalized()
		var max_yaw: float = deg_to_rad(Tuning.get_float("weapons.aim_ballistic_deg") + 5.0)
		_aim_target_yaw = clampf(atan2(-local_dir.x, -local_dir.z), -max_yaw, max_yaw)
		var horiz: float = Vector2(local_dir.x, local_dir.z).length()
		_aim_target_pitch = clampf(atan2(local_dir.y, horiz), -MAX_PITCH_RAD, MAX_PITCH_RAD)
		_aim_hold_s = AIM_HOLD_S


func _process(delta: float) -> void:
	if _target != null and spin_rps > 0.0:
		_target.rotate_object_local(Vector3.FORWARD, TAU * spin_rps * delta)
		spin_rps = maxf(0.0, spin_rps - MAX_RPS * delta / SPIN_DOWN_S)
	var pod: Node3D = get_parent() as Node3D
	if pod == null:
		return
	if _aim_hold_s > 0.0:
		_aim_hold_s = maxf(0.0, _aim_hold_s - delta)
		var w: float = minf(1.0, AIM_TRACK_SPEED * delta)
		pod.rotation.y = lerpf(pod.rotation.y, _aim_target_yaw, w)
		pod.rotation.x = lerpf(pod.rotation.x, _aim_target_pitch, w)
	elif absf(pod.rotation.y) > 0.001 or absf(pod.rotation.x) > 0.001:
		var w: float = minf(1.0, AIM_RETURN_SPEED * delta)
		pod.rotation.y = lerpf(pod.rotation.y, 0.0, w)
		pod.rotation.x = lerpf(pod.rotation.x, 0.0, w)
	aim_yaw = pod.rotation.y
