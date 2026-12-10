## Roll-up car park door (T-033, Warsaw Bemowo): a solid shutter on the `world` layer that rolls up
## while any car is within `weapons.garage_door_range_m` and rolls down again when none is, at
## `weapons.garage_door_open_per_s` (both `sim`). Openness is derived every physics tick from the
## cars' positions on each peer, like `WaterZone` (ADR 0017): nothing is replicated; during the
## short roll a Guest's prediction can differ for a few ticks and authority-follow corrects it.
## The collider is the still-closed part of the shutter and is disabled once rolled up. Cars are
## looked up in the door's own world (topmost `Node3D` ancestor), so loopback worlds stay apart.
## Prefab: `arenas/prefabs/garage_door.tscn` (+ `warsaw_kit/garage_door.glb`, `shutter` node).
## Public: `openness` (0 closed .. 1 open), `range_override_m` (tests; < 0 = tuning), `SHUTTER_M`.
class_name GarageDoor
extends AnimatableBody3D

const SHUTTER_M: float = 3.3
## Height share left when rolled up (the shutter shrinks into its housing from the bottom).
const ROLLED: float = 0.04
## Below this share the shutter no longer blocks (only the housing strip is left).
const OPEN_COLLIDER_SHARE: float = 0.15
const CAR_SCAN_S: float = 0.25

var openness: float = 0.0
## Opening range used instead of the tuning value when >= 0 (tests).
var range_override_m: float = -1.0

var _shutter: Node3D = null
var _shutter_rest: Vector3 = Vector3.ZERO
var _shape: CollisionShape3D = null
var _box: BoxShape3D = null
var _cars: Array[Node3D] = []
var _scan_left: float = 0.0


func _ready() -> void:
	collision_layer = ArenaBuilder.LAYER_WORLD
	collision_mask = 0
	_shape = get_node("Shape") as CollisionShape3D
	_box = (_shape.shape as BoxShape3D).duplicate() as BoxShape3D
	_shape.shape = _box
	_shutter = find_child("shutter", true, false) as Node3D
	if _shutter != null:
		_shutter_rest = _shutter.position
	_apply()


func _physics_process(delta: float) -> void:
	_scan_left -= delta
	if _scan_left <= 0.0:
		_scan_left = CAR_SCAN_S
		_scan_cars()
	var range_m: float = range_override_m if range_override_m >= 0.0 \
			else Tuning.get_float("weapons.garage_door_range_m")
	var near: bool = false
	for car: Node3D in _cars:
		if is_instance_valid(car) and car.global_position.distance_to(global_position) < range_m:
			near = true
			break
	openness = move_toward(openness, 1.0 if near else 0.0,
			delta * Tuning.get_float("weapons.garage_door_open_per_s"))
	_apply()


func _apply() -> void:
	var share: float = 1.0 - (1.0 - ROLLED) * openness
	if _shutter != null:
		_shutter.scale = Vector3(1.0, share, 1.0)
		_shutter.position = _shutter_rest + Vector3.UP * SHUTTER_M * (1.0 - share)
	_box.size.y = maxf(SHUTTER_M * share, 0.05)
	_shape.position.y = SHUTTER_M - SHUTTER_M * share * 0.5
	_shape.disabled = share < OPEN_COLLIDER_SHARE


func _scan_cars() -> void:
	var top: Node = self
	while top.get_parent() is Node3D:
		top = top.get_parent()
	_cars.clear()
	for n: Node in top.find_children("*", "RigidBody3D", true, false):
		if n is ChassisPhysics:
			_cars.append(n as Node3D)
