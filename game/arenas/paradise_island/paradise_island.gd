## `arena:paradise_island` (T-060, game-design §7.2 item 6): an uninhabited tropical island. A
## lookout hill with two waterfalls (Golden Crate on top), palm groves, two stone arches, a wrecked
## sailing ship, and a shallow turquoise lagoon (`Ocean`) that slows cars, closed by a reef. Built
## from `layout.json` (written by `tools/assets/island_kit/make_layout.py`) through `ArenaBuilder`;
## the ground is a height map (`HeightmapGround`). Public: `REF_ID`, `ARENA_ID`, `show_waypoints`,
## `layout`, `arena_root`.
class_name ParadiseIsland
extends Node3D

const REF_ID: String = "arena:paradise_island"
const ARENA_ID: String = "paradise_island"

## Draw the bot waypoint graph (lines + node ids) for captures.
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null


func _ready() -> void:
	layout = ArenaRegistry.load_layout(ARENA_ID)
	arena_root = ArenaBuilder.build(self, layout)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))
