## Arena catalogue (T-015, ADR 0008 item 4): id -> canonical `arena:` id, `layout.json`, arena scene
## and name key. Adding an arena = a folder under `arenas/` + one entry here.
## Public (static): `DESERT_CANYON`, `SCRAPYARD_RING`, `ROOFTOP_HELIPAD`, `PRAIRIE_FARM`, `WARSAW_BEMOWO`, `ids()`,
## `has(id)`, `ref_id(id)`, `layout_path(id)`, `scene_path(id)`, `name_key(id)`, `load_layout(id) -> Dictionary`.
class_name ArenaRegistry
extends RefCounted

const DESERT_CANYON: String = "desert_canyon"
const SCRAPYARD_RING: String = "scrapyard_ring"
const ROOFTOP_HELIPAD: String = "rooftop_helipad"
const PRAIRIE_FARM: String = "prairie_farm"
const WARSAW_BEMOWO: String = "warsaw_bemowo"
const ENTRIES: Dictionary = {
	"desert_canyon": {"ref": "arena:desert_canyon", "layout": "res://arenas/desert_canyon/layout.json",
		"scene": "res://arenas/desert_canyon/desert_canyon.tscn", "name": "ARENA_DESERT_CANYON"},
	"scrapyard_ring": {"ref": "arena:scrapyard_ring", "layout": "res://arenas/scrapyard_ring/layout.json",
		"scene": "res://arenas/scrapyard_ring/scrapyard_ring.tscn", "name": "ARENA_SCRAPYARD_RING"},
	"rooftop_helipad": {"ref": "arena:rooftop_helipad", "layout": "res://arenas/rooftop_helipad/layout.json",
		"scene": "res://arenas/rooftop_helipad/rooftop_helipad.tscn", "name": "ARENA_ROOFTOP_HELIPAD"},
	"prairie_farm": {"ref": "arena:prairie_farm", "layout": "res://arenas/prairie_farm/layout.json",
		"scene": "res://arenas/prairie_farm/prairie_farm.tscn", "name": "ARENA_PRAIRIE_FARM"},
	"warsaw_bemowo": {"ref": "arena:warsaw_bemowo", "layout": "res://arenas/warsaw_bemowo/layout.json",
		"scene": "res://arenas/warsaw_bemowo/warsaw_bemowo.tscn", "name": "ARENA_WARSAW_BEMOWO"},
}


static func ids() -> PackedStringArray:
	return PackedStringArray(ENTRIES.keys())


static func has(id: String) -> bool:
	return ENTRIES.has(id)


static func ref_id(id: String) -> String:
	return str(_entry(id)["ref"])


static func layout_path(id: String) -> String:
	return str(_entry(id)["layout"])


static func scene_path(id: String) -> String:
	return str(_entry(id)["scene"])


static func name_key(id: String) -> String:
	return str(_entry(id)["name"])


static func load_layout(id: String) -> Dictionary:
	return LayoutSchema.load_file(layout_path(id))


static func _entry(id: String) -> Dictionary:
	return ENTRIES.get(id, ENTRIES[DESERT_CANYON])
