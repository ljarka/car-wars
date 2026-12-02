## Capture scene (T-016): Scrapyard Ring or Rooftop Helipad with both roster cars on spawns and
## live pads / props (`CombatRig`). `mode`: `overview`, `spawn`, `center`.
extends Node3D

@export_enum("scrapyard_ring", "rooftop_helipad") var arena_id: String = "scrapyard_ring"
@export_enum("overview", "spawn", "center") var mode: String = "overview"

var _rig: CombatRig = null


func _ready() -> void:
	var arena: Node3D = (load(ArenaRegistry.scene_path(arena_id)) as PackedScene).instantiate() as Node3D
	add_child(arena)
	var layout: Dictionary = arena.get("layout")
	var spawns: Array[Transform3D] = ArenaBuilder.spawn_points(layout)
	var cars: Array[ChassisPhysics] = []
	var picks: PackedStringArray = ["crusher", "viper"] if arena_id == "scrapyard_ring" else ["interceptor", "bruiser"]
	for slot: int in 2:
		var car: ChassisPhysics = VehicleRegistry.instantiate(picks[slot], slot)
		car.transform = spawns[slot]
		add_child(car)
		cars.append(car)
	_rig = CombatRig.new()
	add_child(_rig)
	_rig.setup(cars, [BoostMeter.new(Tuning.config), BoostMeter.new(Tuning.config)],
			ArenaBuilder.pad_specs(layout), 5, null, ArenaBuilder.prop_specs(layout))
	var cam := Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	match mode:
		"overview":
			cam.look_at_from_position(Vector3(68.0, 56.0, 92.0), Vector3(0.0, 1.0, 2.0))
		"spawn":
			cam.look_at_from_position(spawns[0].origin + Vector3(0.0, 3.6, 8.5), Vector3(0.0, 1.5, 0.0))
		"center":
			if arena_id == "scrapyard_ring":
				cam.look_at_from_position(Vector3(-24.0, 12.0, 26.0), Vector3(0.0, 0.5, 0.0))
			else:
				cam.look_at_from_position(Vector3(-26.0, 14.0, 28.0), Vector3(0.0, 1.4, 0.0))
	cam.current = true


func _exit_tree() -> void:
	if _rig != null:
		_rig.teardown()
