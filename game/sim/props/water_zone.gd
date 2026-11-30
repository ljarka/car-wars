## Shallow water hazard (specs/game-design.md §7.1, ADR 0017): an `Area3D` on layer `hazards`
## watching `vehicles`; tells every overlapping `ChassisPhysics` it is wading
## (`set_in_water`), which lowers its top speed and grip and adds drag (`driving.water_*`).
## Static arena geometry, so Host and Guest (prediction) derive the same state — nothing is
## replicated. Visual + splash live in the prefab (`arenas/prefabs/water_pool.tscn`).
## Public: `cars_inside() -> int`.
class_name WaterZone
extends Area3D

const LAYER_HAZARDS: int = 64
const MASK_VEHICLES: int = 2

var _inside: Array[ChassisPhysics] = []


func _ready() -> void:
	collision_layer = LAYER_HAZARDS
	collision_mask = MASK_VEHICLES
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func cars_inside() -> int:
	return _inside.size()


func _on_body_entered(body: Node3D) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if car != null and not _inside.has(car):
		_inside.append(car)
		car.set_in_water(true)


func _on_body_exited(body: Node3D) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if car != null and _inside.has(car):
		_inside.erase(car)
		car.set_in_water(false)


func _exit_tree() -> void:
	for car: ChassisPhysics in _inside:
		if is_instance_valid(car):
			car.set_in_water(false)
	_inside.clear()
