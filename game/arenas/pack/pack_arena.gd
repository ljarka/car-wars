## Generic arena scene for downloaded arena packs (T-056a): loads the pack's `layout.json` and
## selected `LookPalette`, runs `ArenaBuilder.build` (resolving `pack://assets/*.glb` scenery),
## and optionally builds `EducationTownZones` when `layout.zones` is present.
## Public: `arena_id`, `show_waypoints`, `layout`, `arena_root`, `zones_root`, `configure(id)`.
class_name PackArena
extends Node3D

@export var arena_id: String = ""
@export var show_waypoints: bool = false

var layout: Dictionary = {}
var arena_root: Node3D = null
var zones_root: Node3D = null


func configure(p_arena_id: String) -> void:
	arena_id = p_arena_id


func _ready() -> void:
	if arena_id.is_empty() or not ArenaRegistry.has(arena_id):
		return
	var manifest: ArenaPackManifest = ArenaRegistry.pack_manifest(arena_id)
	var look: ArenaLook = get_node_or_null("Look") as ArenaLook
	if manifest != null and look != null:
		var pal: LookPalette = load(manifest.palette_path()) as LookPalette
		if pal != null:
			look.apply(pal)
	layout = ArenaRegistry.load_layout(arena_id)
	arena_root = ArenaBuilder.build(self, layout, ArenaRegistry.pack_dir(arena_id))
	var zones: Variant = layout.get("zones", null)
	if zones is Dictionary and not (zones as Dictionary).is_empty():
		zones_root = EducationTownZones.build(arena_root, zones as Dictionary)
	if show_waypoints:
		ArenaBuilder.debug_draw(self, ArenaBuilder.waypoints(layout))
