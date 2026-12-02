## Capture scene (T-015): Desert Canyon with both roster cars on their spawns and the layout's pads
## and props live (`CombatRig`). `mode`: `overview` (high 3/4 over the whole canyon), `spawn` (P1's
## chase view from its spawn), `plateau` (the central plateau, ramps and Golden Crate), `waypoints`
## (top-down with the bot graph debug draw).
## `./scripts/capture-scene.sh res://tests/capture/desert_canyon_overview.tscn dc_overview.png --frames 60`
extends Node3D

@export_enum("overview", "spawn", "plateau", "waypoints") var mode: String = "overview"

var _rig: CombatRig = null


func _ready() -> void:
	var arena: DesertCanyon = (load(ArenaRegistry.scene_path(ArenaRegistry.DESERT_CANYON)) as PackedScene).instantiate()
	arena.show_waypoints = mode == "waypoints"
	add_child(arena)
	var spawns: Array[Transform3D] = ArenaBuilder.spawn_points(arena.layout)
	var cars: Array[ChassisPhysics] = []
	for slot: int in 2:
		var car: ChassisPhysics = VehicleRegistry.instantiate(["bruiser", "interceptor"][slot], slot)
		car.transform = spawns[slot]
		add_child(car)
		cars.append(car)
	_rig = CombatRig.new()
	add_child(_rig)
	_rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)],
			ArenaBuilder.pad_specs(arena.layout), 5, null, ArenaBuilder.prop_specs(arena.layout))
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	match mode:
		"overview":
			cam.look_at_from_position(Vector3(70.0, 58.0, 96.0), Vector3(0.0, 0.0, 4.0))
		"spawn":
			cam.look_at_from_position(spawns[0].origin + Vector3(0.0, 3.2, 8.0), Vector3(0.0, 1.5, 0.0))
		"plateau":
			cam.look_at_from_position(Vector3(-22.0, 11.0, 30.0), Vector3(0.0, 2.0, 0.0))
		"waypoints":
			cam.fov = 70.0
			cam.look_at_from_position(Vector3(0.0, 110.0, 12.0), Vector3(0.0, 0.0, 0.0))
	cam.current = true


func _exit_tree() -> void:
	if _rig != null:
		_rig.teardown()
