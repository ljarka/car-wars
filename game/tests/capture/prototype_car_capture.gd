## Capture scene (T-007a): `veh:prototype` settled on flat ground, side + 3/4 view, to check the
## model sits on its wheels at the chassis ride height (P1 and P2 paint side by side).
## `./scripts/capture-scene.sh res://tests/capture/prototype_car_capture.tscn car.png --frames 90`
extends Node3D

const CAR_SCENE: String = "res://vehicles/prototype/prototype_car.tscn"
const SPAWN_Y: float = 1.2
const GAP_X: float = 2.4
const CAMERA_POS: Vector3 = Vector3(5.5, 1.6, 4.5)


func _ready() -> void:
	ChassisFixture.add_light_and_env(self)
	ChassisFixture.build_ground(self)
	for slot: int in 2:
		var car: Node3D = (load(CAR_SCENE) as PackedScene).instantiate()
		car.get_node("Visual").set("paint_slot", slot)
		car.position = Vector3(slot * GAP_X, SPAWN_Y, 0.0)
		car.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		add_child(car)
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(CAMERA_POS, Vector3(GAP_X * 0.5, 0.4, 0.0))
	cam.current = true
