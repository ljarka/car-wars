## Car catalogue (ADR 0008 item 4, T-013): id -> scene, canonical `veh:` id, tuning prefix, Special id
## and Special charges. Adding a car = a folder under `vehicles/` + one entry here.
## Public: `PROTOTYPE`, `CRUSHER`, `ids()`, `has(id)`, `scene_path(id)`, `ref_id(id)`,
## `tuning_prefix(id)`, `special_id(id)`, `special_charges(id)`, `name_key(id)`,
## `instantiate(id, paint_slot) -> ChassisPhysics`.
class_name VehicleRegistry
extends RefCounted

const PROTOTYPE: String = "prototype"
const CRUSHER: String = "crusher"
const INTERCEPTOR: String = "interceptor"
const BRUISER: String = "bruiser"
const VIPER: String = "viper"
const ENTRIES: Dictionary = {
	"prototype": {"ref": "veh:prototype", "scene": "res://vehicles/prototype/prototype_car.tscn",
		"special": "spc:star_cannon", "charges": 1, "name": "VEH_PROTOTYPE"},
	"crusher": {"ref": "veh:crusher", "scene": "res://vehicles/crusher/crusher_car.tscn",
		"special": "spc:compactor", "charges": 1, "name": "VEH_CRUSHER"},
	"interceptor": {"ref": "veh:interceptor", "scene": "res://vehicles/interceptor/interceptor_car.tscn",
		"special": "spc:twin_plasma", "charges": 1, "name": "VEH_INTERCEPTOR"},
	"bruiser": {"ref": "veh:bruiser", "scene": "res://vehicles/bruiser/bruiser_car.tscn",
		"special": "spc:bass_quake", "charges": 1, "name": "VEH_BRUISER"},
	"viper": {"ref": "veh:viper", "scene": "res://vehicles/viper/viper_car.tscn",
		"special": "spc:swarm_storm", "charges": 1, "name": "VEH_VIPER"},
}


static func ids() -> PackedStringArray:
	return PackedStringArray(ENTRIES.keys())


static func has(id: String) -> bool:
	return ENTRIES.has(id)


static func scene_path(id: String) -> String:
	return str(_entry(id)["scene"])


static func ref_id(id: String) -> String:
	return str(_entry(id)["ref"])


static func tuning_prefix(id: String) -> String:
	return "vehicles.%s." % (id if has(id) else PROTOTYPE)


## `""` when the car has no Special yet (the prototype).
static func special_id(id: String) -> String:
	return str(_entry(id)["special"])


static func special_charges(id: String) -> int:
	return int(_entry(id)["charges"])


static func name_key(id: String) -> String:
	return str(_entry(id)["name"])


## A ready-to-add car with its P1 / P2 paint slot set (unknown ids fall back to the prototype).
static func instantiate(id: String, paint_slot: int) -> ChassisPhysics:
	var car: ChassisPhysics = (load(scene_path(id)) as PackedScene).instantiate() as ChassisPhysics
	var visual: Node = car.get_node_or_null("Visual")
	if visual != null:
		visual.set("paint_slot", paint_slot)
	return car


static func _entry(id: String) -> Dictionary:
	return ENTRIES.get(id, ENTRIES[PROTOTYPE])
