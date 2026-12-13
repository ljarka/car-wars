## `arena:education_town` (T-055): 300 x 300 m learning town (`missions_only`, excluded from
## battle Arena Select) with 6 owner-picked mission zones: Number Islands, Numbered Rooftops,
## Number Skittles, Answer Drawbridge, Coin Street, and Paint Workshop. Built from `layout.json`
## (`tools/assets/education_town/make_layout.py`) via `ArenaBuilder` + `EducationTownZones`.
## Public: `REF_ID`, `ARENA_ID`, `show_waypoints`, `layout`, `arena_root`, `zones_root`.
class_name EducationTown
extends Node3D

const REF_ID: String = "arena:education_town"
const ARENA_ID: String = "education_town"

## Draw the waypoint graph (lines + node ids) for captures.
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null
var zones_root: Node3D = null


func _ready() -> void:
	layout = ArenaRegistry.load_layout(ARENA_ID)
	arena_root = ArenaBuilder.build(self, layout)
	zones_root = EducationTownZones.build(arena_root, layout.get("zones", {}) as Dictionary)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))
