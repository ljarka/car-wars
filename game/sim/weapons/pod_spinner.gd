## Cosmetic barrel spin for a weapon pod with a `spin` mesh node (the Auto-Cannon gatling, weapon
## look pass). Reacts only to `sim_event` `weapon_fired` of its own `player_slot` + `weapon_id`
## (ADR 0015: Host and Guest look the same): each shot tops the spin up to `MAX_RPS`, which then
## winds down over `SPIN_DOWN_S`. Visual only, frame (render) time.
## Public: `setup(authority, player_slot, weapon_id)`, `spin_rps`.
class_name PodSpinner
extends Node

## Spin-up / wind-down feel (content of the gatling model, not gameplay).
const MAX_RPS: float = 6.0
const SPIN_DOWN_S: float = 0.7

var spin_rps: float = 0.0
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
	if kind == &"weapon_fired" and int(data.get("player_slot", -1)) == _slot \
			and int(data.get("weapon_id", 0)) == _weapon_id:
		spin_rps = MAX_RPS


func _process(delta: float) -> void:
	if _target == null or spin_rps <= 0.0:
		return
	_target.rotate_object_local(Vector3.FORWARD, TAU * spin_rps * delta)
	spin_rps = maxf(0.0, spin_rps - MAX_RPS * delta / SPIN_DOWN_S)
