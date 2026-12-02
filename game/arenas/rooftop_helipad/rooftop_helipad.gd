## `arena:rooftop_helipad` (T-016, game-design §7.2): dusk skyscraper roof with a raised central
## `H` helipad (Golden Crate), corner ramps, HVAC blocks, explosive barrels, breakable perimeter
## guardrails and a `FallOffZone` below the open edge (-35 HP, nearest spawn, 1 s invulnerability).
## Public: `REF_ID`, `ARENA_ID`, `FALL_OFF_Y`, `FALL_OFF_SIZE`, `show_waypoints`, `layout`,
## `arena_root`, `fall_off_zone`, `setup_hazards(cars, hulls, spawns, authority)`.
class_name RooftopHelipad
extends Node3D

const REF_ID: String = "arena:rooftop_helipad"
const ARENA_ID: String = "rooftop_helipad"
const FALL_OFF_Y: float = -15.0  # top at -10 < weapons.compactor_fall_y (-8)
const FALL_OFF_SIZE: Vector3 = Vector3(400.0, 10.0, 400.0)

## Draw the bot waypoint graph (lines + node ids) for captures.
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null
var fall_off_zone: FallOffZone = null


func _ready() -> void:
	layout = ArenaRegistry.load_layout(ARENA_ID)
	arena_root = ArenaBuilder.build(self, layout)
	fall_off_zone = FallOffZone.new()
	fall_off_zone.name = "FallOffZone"
	fall_off_zone.position = Vector3(0.0, FALL_OFF_Y, 0.0)
	add_child(fall_off_zone)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))


func setup_hazards(cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		spawns: Array[Transform3D], authority: Node = null) -> void:
	if fall_off_zone != null:
		fall_off_zone.setup(cars, hulls, spawns, FALL_OFF_SIZE, authority)
