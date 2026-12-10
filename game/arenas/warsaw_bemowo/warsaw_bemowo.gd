## `arena:warsaw_bemowo` (T-033): a daytime Warsaw housing estate (`warsaw_palette.tres`) — rows
## of 10-storey prefab blocks around a park (paths, basketball court, playground), parking rows
## by the side streets, and a modern white tower on a podium with a drive-through car park and a
## roof courtyard reached by a ramp. Built from `layout.json` (written by
## `tools/assets/warsaw_kit/make_layout.py`) through `ArenaBuilder`.
## Public: `REF_ID`, `ARENA_ID`, `show_waypoints`, `layout`, `arena_root`.
class_name WarsawBemowo
extends Node3D

const REF_ID: String = "arena:warsaw_bemowo"
const ARENA_ID: String = "warsaw_bemowo"

## Draw the bot waypoint graph (lines + node ids) for captures.
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null


func _ready() -> void:
	layout = ArenaRegistry.load_layout(ARENA_ID)
	arena_root = ArenaBuilder.build(self, layout)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))
