## `arena:frost_pass` (T-057, game-design §7.2 item 5): sunny winter mountain pass. A railway
## crosses the arena along Z = 0 from tunnel to tunnel, over a frozen lake (`IceZone`, slippery)
## with the Golden Crate on the track; two bridges span the track, chalets and snowy pines give
## cover. Built from `layout.json` (written by `tools/assets/alpine_kit/make_layout.py`) through
## `ArenaBuilder`. Public: `REF_ID`, `ARENA_ID`, `show_waypoints`, `layout`, `arena_root`,
## `train` (`Train`, T-058), `setup_hazards(cars, hulls, spawns, authority)`.
class_name FrostPass
extends Node3D

const REF_ID: String = "arena:frost_pass"
const ARENA_ID: String = "frost_pass"

## Draw the bot waypoint graph (lines + node ids) for captures.
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null
@onready var train: Train = $Train


func _ready() -> void:
	layout = ArenaRegistry.load_layout(ARENA_ID)
	arena_root = ArenaBuilder.build(self, layout)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))


func setup_hazards(cars: Array[ChassisPhysics], hulls: Array[DamageHull],
		_spawns: Array[Transform3D], authority: Node = null) -> void:
	train.setup(cars, hulls, authority)
