## `arena:scrapyard_ring` (T-016, game-design §7.2): industrial scrapyard with shipping containers,
## a sunken central pit with 4 entry ramps (Golden Crate ringed by barrels), and a raised perimeter
## ring with 4 Boost Pads. The scene holds only the look (`ArenaLook`); terrain, prefabs and scenery
## come from `layout.json` through `ArenaBuilder`.
## Public: `REF_ID`, `ARENA_ID`, `show_waypoints`, `layout`, `arena_root`.
class_name ScrapyardRing
extends Node3D

const REF_ID: String = "arena:scrapyard_ring"
const ARENA_ID: String = "scrapyard_ring"

## Draw the bot waypoint graph (lines + node ids) for captures.
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null


func _ready() -> void:
	layout = ArenaRegistry.load_layout(ARENA_ID)
	arena_root = ArenaBuilder.build(self, layout)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))
