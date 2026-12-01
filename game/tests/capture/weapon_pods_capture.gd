## Capture scene (weapon look pass): `veh:prototype` six times on flat ground, each with one
## Standard Weapon pod attached to its `WeaponRegistry.mount_name` marker, to check the pods sit
## on the body (not floating) and read well from the chase-camera angle.
## `./scripts/capture-scene.sh res://tests/capture/weapon_pods_capture.tscn pods.png --frames 90`
## Env `CW_POD_VIEW=side|close|front` (+ `CW_POD_CAR=<0..5>` for `close`) picks the camera (default: 3/4 rear, chase-like).
extends Node3D

const CAR_SCENE: String = "res://vehicles/prototype/prototype_car.tscn"
const SPAWN_Y: float = 1.2
const GAP_X: float = 3.2
const IDS: Array[int] = [WeaponRegistry.AUTOCANNON, WeaponRegistry.MINE, WeaponRegistry.SKY_MORTAR,
	WeaponRegistry.HOMING_MISSILE, WeaponRegistry.ROCKET_SALVO, WeaponRegistry.MACHINE_GUN]


func _ready() -> void:
	ChassisFixture.add_light_and_env(self)
	ChassisFixture.build_ground(self)
	var view: String = OS.get_environment("CW_POD_VIEW")
	for i: int in IDS.size():
		var car: Node3D = (load(CAR_SCENE) as PackedScene).instantiate()
		car.position = Vector3(i * GAP_X * (1.4 if view == "side" else 1.0), SPAWN_Y, 0.0)
		if view == "side":
			car.rotation_degrees = Vector3(0.0, 90.0, 0.0)
		add_child(car)
		var mount: Node3D = car.get_node(WeaponRegistry.mount_name(IDS[i])) as Node3D
		mount.add_child(WeaponRegistry.create(IDS[i]).build_pod_mesh())
	var cam := Camera3D.new()
	add_child(cam)
	var mid: float = GAP_X * 2.5
	match view:
		"side":
			cam.fov = 22.0
			cam.look_at_from_position(Vector3(mid * 1.4, 1.2, 30.0), Vector3(mid * 1.4, 0.5, 0.0))
		"close":  # `CW_POD_CAR=<0..5>` picks the car
			var cx: float = OS.get_environment("CW_POD_CAR").to_int() * GAP_X
			cam.look_at_from_position(Vector3(cx - 2.0, 1.7, 2.6), Vector3(cx, 0.4, -0.2))
		"front":
			cam.look_at_from_position(Vector3(mid - 4.0, 3.5, -9.0), Vector3(mid, 0.3, 0.0))
		_:
			cam.look_at_from_position(Vector3(mid + 4.0, 4.5, 10.0), Vector3(mid, 0.3, 0.0))
	cam.current = true
