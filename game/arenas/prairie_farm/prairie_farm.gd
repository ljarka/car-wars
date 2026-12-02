## `arena:prairie_farm` (T-016b, ADR 0017, game-design §7.2 item 4): 1970s Midwest farm in late
## afternoon light (`farm_palette.tres`) with two drive-through red barns (Golden Crate inside the
## central barn), three shallow slowing ponds, silos, windmill, hay bales, ranch-fence perimeter,
## and two earthen jump berms. Built from `layout.json` through `ArenaBuilder`.
## Public: `REF_ID`, `ARENA_ID`, `show_waypoints`, `layout`, `arena_root`.
class_name PrairieFarm
extends Node3D

const REF_ID: String = "arena:prairie_farm"
const ARENA_ID: String = "prairie_farm"

## Draw the bot waypoint graph (lines + node ids) for captures.
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null


func _ready() -> void:
	layout = ArenaRegistry.load_layout(ARENA_ID)
	arena_root = ArenaBuilder.build(self, layout)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))
