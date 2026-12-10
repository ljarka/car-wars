## Sandbox world pick (T-034): which ground the sandbox drives on. `TEST_FIELD` (default) keeps the
## sandbox's own flat field; any `ArenaRegistry` id swaps the field's Look / Ground / Props /
## Scenery for that arena scene, and spawns, pads, props, waypoints and hazards come from its layout.
## Public (static): `TEST_FIELD`, `arena_id`, `arena`, `prepare(sandbox, layout_path)`,
## `pad_specs()`, `prop_specs()`, `waypoints()`, `setup_hazards(...)`.
class_name SandboxWorld
extends RefCounted

const TEST_FIELD: String = "sandbox"
const FIELD_NODES: PackedStringArray = ["Look", "Ground", "Props", "Scenery"]

static var arena_id: String = TEST_FIELD
## The instanced arena while one is chosen, else null (the test field).
static var arena: Node3D = null


static func uses_arena() -> bool:
	return arena_id != TEST_FIELD and ArenaRegistry.has(arena_id)


## Swaps the test field for the chosen arena (if any) and returns the spawn points.
static func prepare(sandbox: Node3D, layout_path: String) -> Array[Transform3D]:
	arena = null
	if not uses_arena():
		var json: JSON = JSON.new()
		if json.parse(FileAccess.get_file_as_string(layout_path)) != OK:
			push_error("Sandbox: invalid %s: %s" % [layout_path, json.get_error_message()])
			return [Transform3D.IDENTITY, Transform3D.IDENTITY]
		return ArenaBuilder.spawn_points(json.data as Dictionary)
	for node_name: String in FIELD_NODES:
		var n: Node = sandbox.get_node_or_null(NodePath(node_name))
		if n != null:
			sandbox.remove_child(n)
			n.queue_free()
	arena = (load(ArenaRegistry.scene_path(arena_id)) as PackedScene).instantiate() as Node3D
	arena.name = "Arena"
	sandbox.add_child(arena)
	return ArenaBuilder.spawn_points(_layout())


static func pad_specs() -> Array[Dictionary]:
	if arena == null:
		return CombatRig.SANDBOX_PADS
	return ArenaBuilder.pad_specs(_layout())


static func prop_specs() -> Array[Dictionary]:
	var none: Array[Dictionary] = []
	return ArenaBuilder.prop_specs(_layout()) if arena != null else none


## Bot route for the TUNE bot toggle; null on the test field (the bot chases directly).
static func waypoints() -> WaypointPath:
	if arena == null:
		return null
	return ArenaBuilder.waypoints(_layout())


static func setup_hazards(cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		spawns: Array[Transform3D]) -> void:
	if arena != null and arena.has_method(&"setup_hazards"):
		arena.call(&"setup_hazards", cars, hulls, spawns, Authority)


static func _layout() -> Dictionary:
	return arena.get("layout") as Dictionary if arena != null else {}
