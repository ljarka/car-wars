## Capture scene (T-004b): prototype car driving up a ramp, framed by the ChaseCamera.
## `./scripts/capture-scene.sh res://tests/capture/chassis_ramp_capture.tscn ramp.png --frames 95`
extends Node3D


func _ready() -> void:
	ChassisFixture.add_light_and_env(self)
	ChassisFixture.build_ground(self)
	ChassisFixture.build_ramp(self, Vector3(0, 0, -30), 10.0, 3.0)
	var car: ChassisPhysics = ChassisFixture.spawn_car(self, Vector3(0, 1.2, -12))
	ChassisFixture.drive(car, 1, 0.0)
	var rig: ChaseCamera = ChaseCamera.new()
	rig.target = car
	add_child(rig)
