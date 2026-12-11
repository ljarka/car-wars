## Look-dev capture of `arena:warsaw_bemowo` (T-033). Env `CW_WARSAW_VIEW`: `wide` (default,
## high overview from the south-east), `podium` (the west ramp down into the car park, tower), `garage` (inside the car park toward the east gate), `court` (park, court, blocks),
## `playground` (play tower, swings), `belt` (west street conveyor belt), `school` (school, its roof ramp), `entrance` (school door + sign), `gate_shut` / `gate_open`
## `sky` (T-040: looking up at the cloud layer), `hill` (T-045 sledding hill from the court), `plan` (top-down over the court) (east door shut; west door lifted for the car parked by it; use `--frames 120`). Street level is y = 4.4 (car park floor y = 0).
## `CW_WARSAW_CAM=x,y,z,tx,ty,tz` overrides the view (ad-hoc camera; downtown panorama: `-16,46,-44,-400,50,40`).
## `./scripts/capture-scene.sh res://tests/capture/warsaw_preview.tscn warsaw.png --frames 30`
extends Node3D

const VIEWS: Dictionary = {
	"wide": [Vector3(70.0, 99.0, 120.0), Vector3(0.0, 4.4, -6.0)],
	"podium": [Vector3(-52.0, 8.5, -52.0), Vector3(-20.0, 1.5, -63.0)],
	"garage": [Vector3(-17.0, 1.7, -63.0), Vector3(30.0, 1.2, -63.0)],
	"court": [Vector3(-20.0, 11.4, 34.0), Vector3(18.0, 7.4, -22.0)],
	"playground": [Vector3(-21.0, 7.4, 33.0), Vector3(-12.0, 5.0, 24.0)],
	"street": [Vector3(-6.0, 9.5, 52.0), Vector3(2.0, 5.5, 8.0)],
	"blocks": [Vector3(-30.0, 8.0, 10.0), Vector3(-44.0, 14.0, -33.0)],
	"horizon": [Vector3(-20.0, 9.0, 20.0), Vector3(300.0, 16.0, 60.0)],
	"roof": [Vector3(-16.0, 46.0, -44.0), Vector3(3.0, 37.0, -66.0)],
	"sky": [Vector3(-20.0, 6.0, 40.0), Vector3(40.0, 40.0, -60.0)],
	"belt": [Vector3(-55.0, 9.0, -58.0), Vector3(-64.5, 4.4, -28.0)],
	"school": [Vector3(-32.0, 14.0, 22.0), Vector3(0.0, 9.0, 60.0)],
	"entrance": [Vector3(6.0, 7.5, 79.0), Vector3(0.0, 7.0, 70.0)],
	"gate_shut": [Vector3(42.0, 6.0, -60.0), Vector3(22.0, 1.8, -63.0)],
	"gate_open": [Vector3(-42.0, 6.0, -60.0), Vector3(-22.0, 1.8, -63.0)],
	"plan": [Vector3(30.0, 95.0, -24.0), Vector3(30.0, 4.4, -26.0)],
	"hill": [Vector3(14.0, 8.5, -16.0), Vector3(-16.0, 6.0, -40.0)],
}


func _ready() -> void:
	var arena: WarsawBemowo = (load(ArenaRegistry.scene_path(ArenaRegistry.WARSAW_BEMOWO)) as PackedScene).instantiate() as WarsawBemowo
	add_child(arena)
	var car: ChassisPhysics = VehicleRegistry.instantiate(VehicleRegistry.BRUISER, 0)
	car.position = Vector3(-24.0, 1.2, -63.0)
	car.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	add_child(car)
	var view: String = OS.get_environment("CW_WARSAW_VIEW")
	var v: Array = VIEWS.get(view, VIEWS["wide"])
	var custom: PackedFloat64Array = PackedFloat64Array(Array(OS.get_environment("CW_WARSAW_CAM").split_floats(",")))
	if custom.size() == 6:  # ad-hoc camera: "x,y,z,tx,ty,tz"
		v = [Vector3(custom[0], custom[1], custom[2]), Vector3(custom[3], custom[4], custom[5])]
	var cam: Camera3D = Camera3D.new()
	cam.fov = 60.0
	cam.far = 900.0
	add_child(cam)
	cam.look_at_from_position(v[0] as Vector3, v[1] as Vector3)
	cam.current = true
