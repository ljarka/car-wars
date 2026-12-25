## Car catalogue (ADR 0008 item 4, T-013): id -> scene, canonical `veh:` id, tuning prefix, Special id
## and Special charges. Adding a car = a folder under `vehicles/` + one entry here.
## Vehicle packs (ADR 0023, T-027a) register at runtime as `pack.<id>` on top of a roster `base`.
## Public: `PROTOTYPE`, `CRUSHER`, `ids()` (roster only), `has(id)`, `scene_path(id)`, `ref_id(id)`,
## `tuning_prefix(id)`, `special_id(id)`, `special_charges(id)`, `name_key(id)` (a pack's raw
## name), `base_id(id)`, `instantiate(id, paint_slot) -> ChassisPhysics`; packs:
## `register_pack(manifest, model, dir)`, `unregister_pack(vehicle_id)`, `pack_ids()`, `is_pack(id)`,
## `pack_manifest(id)`, `pack_dir(id)`.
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
		"special": "spc:twin_plasma", "charges": 2, "name": "VEH_INTERCEPTOR"},
	"bruiser": {"ref": "veh:bruiser", "scene": "res://vehicles/bruiser/bruiser_car.tscn",
		"special": "spc:bass_quake", "charges": 2, "name": "VEH_BRUISER"},
	"viper": {"ref": "veh:viper", "scene": "res://vehicles/viper/viper_car.tscn",
		"special": "spc:swarm_storm", "charges": 1, "name": "VEH_VIPER"},
}

## `pack.<id>` -> {manifest: PackManifest, model: PackedScene, dir: String}.
static var _packs: Dictionary = {}


static func ids() -> PackedStringArray:
	return PackedStringArray(ENTRIES.keys())


static func has(id: String) -> bool:
	return ENTRIES.has(id) or _packs.has(id)


static func scene_path(id: String) -> String:
	return str(_entry(id)["scene"])


static func ref_id(id: String) -> String:
	return "veh:" + id if _packs.has(id) else str(_entry(id)["ref"])


static func tuning_prefix(id: String) -> String:
	return "vehicles.%s." % (id if has(id) else PROTOTYPE)


## `""` when the car has no Special yet (the prototype).
static func special_id(id: String) -> String:
	return pack_manifest(id).special if _packs.has(id) else str(_entry(id)["special"])


static func special_charges(id: String) -> int:
	return pack_manifest(id).charges if _packs.has(id) else int(_entry(id)["charges"])


## Translation key of a roster car; a pack's own display name (`tr()` returns it unchanged).
static func name_key(id: String) -> String:
	return pack_manifest(id).name if _packs.has(id) else str(_entry(id)["name"])


## The roster car a pack builds on (its scene, mounts, audio); a roster id returns itself.
static func base_id(id: String) -> String:
	if _packs.has(id):
		return pack_manifest(id).base
	return id if ENTRIES.has(id) else PROTOTYPE


static func is_pack(id: String) -> bool:
	return _packs.has(id)


## Installed packs only: a 2P opponent's transient `pack.<id>@peer` is not listed.
static func pack_ids() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for id: String in _packs.keys():
		if not pack_manifest(id).peer:
			out.append(id)
	out.sort()
	return out


static func pack_manifest(id: String) -> PackManifest:
	return (_packs[id] as Dictionary)["manifest"] if _packs.has(id) else null


static func pack_dir(id: String) -> String:
	return str((_packs[id] as Dictionary)["dir"]) if _packs.has(id) else ""


## Adds (or replaces) a validated pack; its physics must already be in `Tuning.config.packs`
## (`PackLoader` does both). `model` is the fitted-ready glTF scene; null = the base car's own
## model at the pack's length (`PeerPack`).
static func register_pack(manifest: PackManifest, model: PackedScene, dir: String) -> void:
	_packs[manifest.vehicle_id()] = {"manifest": manifest, "model": model, "dir": dir}


static func unregister_pack(vehicle_id: String) -> void:
	_packs.erase(vehicle_id)


## A ready-to-add car with its P1 / P2 paint slot set (unknown ids fall back to the prototype).
static func instantiate(id: String, paint_slot: int) -> ChassisPhysics:
	var car: ChassisPhysics = (load(scene_path(id)) as PackedScene).instantiate() as ChassisPhysics
	var visual: Node = car.get_node_or_null("Visual")
	if visual != null:
		visual.set("paint_slot", paint_slot)
	if _packs.has(id):
		car.vehicle_id = id
		var model: PackedScene = (_packs[id] as Dictionary)["model"] as PackedScene
		if model == null:
			PackVisualFit.apply_base(car, pack_manifest(id))
		else:
			PackVisualFit.apply(car, pack_manifest(id), model.instantiate() as Node3D)
	return car


static func _entry(id: String) -> Dictionary:
	return ENTRIES.get(base_id(id), ENTRIES[PROTOTYPE])
