## Conveyor belt (T-035, owner: "taśma jak na lotniskach, ruchoma, przesuwa samochód"): an `Area3D`
## (layer `hazards`, mask `vehicles`) over a lane-wide strip; every overlapping `ChassisPhysics`
## drives on moving ground (`set_belt`): its drive forces act relative to the belt's velocity, so a
## held car rides along, throttle adds to the belt, and driving against it is slow. The belt moves
## along its local -Z at `driving.conveyor_speed_mps` (`sim`). Static geometry: Host and Guest
## (prediction) derive the same state from the car positions, nothing is replicated (as `WaterZone`).
## Prefab `arenas/prefabs/conveyor_belt.tscn` (20 m x 3.6 m). Public: `belt_velocity()`, `cars_inside()`.
class_name ConveyorBelt
extends Area3D

const LAYER_HAZARDS: int = 64
const MASK_VEHICLES: int = 2

var _inside: Array[ChassisPhysics] = []
var _provider: Callable = Callable()


func _ready() -> void:
	_provider = belt_velocity
	collision_layer = LAYER_HAZARDS
	collision_mask = MASK_VEHICLES
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	Tuning.tuning_changed.connect(_on_tuning_changed)
	_sync_visual()


func belt_velocity() -> Vector3:
	return -global_basis.z.normalized() * Tuning.config.get_float("driving.conveyor_speed_mps")


func cars_inside() -> int:
	return _inside.size()


func _on_body_entered(body: Node3D) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if car != null and not _inside.has(car):
		_inside.append(car)
		car.set_belt(_provider, true)


func _on_body_exited(body: Node3D) -> void:
	var car: ChassisPhysics = body as ChassisPhysics
	if car != null and _inside.has(car):
		_inside.erase(car)
		car.set_belt(_provider, false)


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key == "driving.conveyor_speed_mps":
		_sync_visual()


func _sync_visual() -> void:
	var surface: MeshInstance3D = get_node_or_null("Surface") as MeshInstance3D
	if surface != null and surface.material_override is ShaderMaterial:
		(surface.material_override as ShaderMaterial).set_shader_parameter("speed",
				Tuning.config.get_float("driving.conveyor_speed_mps"))


func _exit_tree() -> void:
	if Tuning.tuning_changed.is_connected(_on_tuning_changed):
		Tuning.tuning_changed.disconnect(_on_tuning_changed)
	for car: ChassisPhysics in _inside:
		if is_instance_valid(car):
			car.set_belt(_provider, false)
	_inside.clear()
