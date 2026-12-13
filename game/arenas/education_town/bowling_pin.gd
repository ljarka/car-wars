## Knockable bowling pin (`RigidBody3D`) for Education Town's Number Skittles lane (T-055).
## Emits `prop_destroyed` (`kind: "skittle"`) once when tipped over or knocked away from its spot,
## and resets upright via `reset_pin()` (group `education_skittles`) whenever a mission starts.
## Public: `pin_id`, `knocked`, `setup(id, spawn_pos)`, `reset_pin()`.
class_name BowlingPin
extends RigidBody3D

const TILT_DOT_THRESHOLD: float = 0.78
const SHIFT_DIST_M: float = 1.8

var pin_id: int = 0
var knocked: bool = false
var _spawn_pos: Vector3 = Vector3.ZERO


func setup(p_id: int, p_spawn_pos: Vector3) -> void:
	pin_id = p_id
	_spawn_pos = p_spawn_pos
	position = p_spawn_pos
	add_to_group(&"education_skittles")


func reset_pin() -> void:
	knocked = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	transform = Transform3D(Basis.IDENTITY, _spawn_pos)
	sleeping = false


func _physics_process(_delta: float) -> void:
	if knocked or not Authority.is_authority:
		return
	if global_basis.y.y < TILT_DOT_THRESHOLD or position.distance_to(_spawn_pos) > SHIFT_DIST_M:
		knocked = true
		Authority.emit(&"prop_destroyed", {
			"prop_id": 900 + pin_id,
			"kind": "skittle",
			"pos": global_position,
		})
