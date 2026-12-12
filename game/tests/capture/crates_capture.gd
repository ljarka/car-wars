## Capture scene (crate look pass): `?` Weapon Crate, Repair Kit, the (T-013) Special crate and the (T-053) Drone Crate on
## their pads next to `veh:prototype` for scale, from a chase-camera-like height.
## `./scripts/capture-scene.sh res://tests/capture/crates_capture.tscn crates.png --frames 40`
## (env `CW_CRATE_VIEW=close` for a close-up of the first two crates).
extends Node3D

const CAR_SCENE: String = "res://vehicles/prototype/prototype_car.tscn"
const KINDS: Array[String] = ["crate", "repair", "special", "drone"]
const GAP_X: float = 4.0


func _ready() -> void:
	ChassisFixture.add_light_and_env(self)
	ChassisFixture.build_ground(self)
	for i: int in KINDS.size():
		var pad := PickupPad.new()
		add_child(pad)
		pad.position = Vector3((i - 1) * GAP_X, 0.0, 0.0)
		pad.configure(i, KINDS[i])
	var car: Node3D = (load(CAR_SCENE) as PackedScene).instantiate()
	car.position = Vector3(-GAP_X * 2.0, 1.2, 1.5)
	add_child(car)
	var cam := Camera3D.new()
	add_child(cam)
	if OS.get_environment("CW_CRATE_VIEW") == "close":
		cam.look_at_from_position(Vector3(-2.5, 2.2, 3.2), Vector3(-GAP_X * 0.5, 1.1, 0.0))
	else:
		cam.look_at_from_position(Vector3(-1.5, 4.0, 9.0), Vector3(0.0, 0.8, 0.0))
	cam.current = true
