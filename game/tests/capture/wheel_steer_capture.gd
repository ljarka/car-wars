## Capture scene: two `veh:prototype` cars at rest seen low from the front, the left one steering
## left, the right one steering right, to check the front wheels turn the right way.
## `./scripts/capture-scene.sh res://tests/capture/wheel_steer_capture.tscn steer.png --frames 90`
extends Node3D

const CAR_SCENE: String = "res://vehicles/prototype/prototype_car.tscn"
const SPAWN_Y: float = 1.2
const GAP_X: float = 3.0
const CAMERA_POS: Vector3 = Vector3(0.0, 0.9, -5.0)


func _ready() -> void:
	ChassisFixture.add_light_and_env(self)
	ChassisFixture.build_ground(self)
	for slot: int in 2:
		var car: ChassisPhysics = (load(CAR_SCENE) as PackedScene).instantiate() as ChassisPhysics
		car.get_node("Visual").set("paint_slot", slot)
		car.position = Vector3((slot - 0.5) * GAP_X, SPAWN_Y, 0.0)
		add_child(car)
		ChassisFixture.drive(car, 0.0, -1.0 if slot == 0 else 1.0)
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(CAMERA_POS, Vector3(0.0, 0.3, 0.0))
	cam.current = true
