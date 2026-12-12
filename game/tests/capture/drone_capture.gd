## Capture scene (T-053): a `veh:prototype` car in Drone Crate flight (wheels folded flat, rotors
## spinning) next to a normal car and a Drone Crate pad. `CW_DRONE_VIEW=side` front view, `low` low front-quarter view.
## `./scripts/capture-scene.sh res://tests/capture/drone_capture.tscn drone.png --frames 120`
extends Node3D

const CAR_SCENE: String = "res://vehicles/prototype/prototype_car.tscn"
const SPAWN_Y: float = 1.2


func _ready() -> void:
	ChassisFixture.add_light_and_env(self)
	ChassisFixture.build_ground(self)
	for slot: int in 2:
		var car: ChassisPhysics = (load(CAR_SCENE) as PackedScene).instantiate() as ChassisPhysics
		car.get_node("Visual").set("paint_slot", slot)
		car.position = Vector3(-1.8 if slot == 0 else 2.2, SPAWN_Y, 0.0)
		add_child(car)
		car.hovering = slot == 0
	var pad := PickupPad.new()
	pad.configure(0, DroneCrate.KIND)
	pad.position = Vector3(5.5, 0.0, -4.0)
	add_child(pad)
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	if OS.get_environment("CW_DRONE_VIEW") == "low":
		cam.look_at_from_position(Vector3(-5.6, 1.1, -4.4), Vector3(-1.8, 1.2, 0.0))
	elif OS.get_environment("CW_DRONE_VIEW") == "side":
		cam.look_at_from_position(Vector3(-1.8, 1.6, -5.2), Vector3(-1.8, 1.4, 0.0))
	else:
		cam.look_at_from_position(Vector3(-4.6, 3.4, 4.2), Vector3(0.4, 0.9, -1.2))
	cam.current = true
