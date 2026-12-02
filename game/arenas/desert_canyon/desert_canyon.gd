## `arena:desert_canyon` (T-015, game-design §7.2): red-rock canyon floor with a central rock
## plateau (Golden Crate) reached by two opposing jump ramps, drop-off jumps east / west, four
## sandstone pillars, barrel clusters and two gas pumps hiding pads. The scene holds only the look
## (`ArenaLook`: environment + sun); terrain, prefabs and scenery come from `layout.json` through
## `ArenaBuilder`. Pads / props / spawns / waypoints are read from `layout` by the match scene.
## Public: `REF_ID`, `ARENA_ID`, `show_waypoints`, `layout`, `arena_root`.
class_name DesertCanyon
extends Node3D

const REF_ID: String = "arena:desert_canyon"
const ARENA_ID: String = "desert_canyon"

## Draw the bot waypoint graph (lines + node ids) for captures.
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null


func _ready() -> void:
	layout = ArenaRegistry.load_layout(ARENA_ID)
	arena_root = ArenaBuilder.build(self, layout)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))
