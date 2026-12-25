## Arena catalogue (T-015, ADR 0008 item 4): id -> canonical `arena:` id, `layout.json`, arena scene
## and name key. `missions_only` arenas (T-055) stay out of `ids()` (battle Arena Select) and are
## listed in `all_ids()`. Runtime arena packs (T-056a) register dynamically into `_packs`.
## Public (static): `DESERT_CANYON`, `SCRAPYARD_RING`, `ROOFTOP_HELIPAD`, `PRAIRIE_FARM`,
## `FROST_PASS`, `PARADISE_ISLAND`, `EDUCATION_TOWN`, `ids(include_packs := true)`, `all_ids()`, `pack_ids()`,
## `is_missions_only(id)`, `is_pack(id)`, `pack_manifest(id)`, `pack_dir(id)`, `register_pack`,
## `unregister_pack`, `instantiate(id) -> Node3D`, `has(id)`, `ref_id(id)`, `layout_path(id)`,
## `scene_path(id)`, `name_key(id)`, `load_layout(id) -> Dictionary`.
class_name ArenaRegistry
extends RefCounted

const DESERT_CANYON: String = "desert_canyon"
const SCRAPYARD_RING: String = "scrapyard_ring"
const ROOFTOP_HELIPAD: String = "rooftop_helipad"
const PRAIRIE_FARM: String = "prairie_farm"
const FROST_PASS: String = "frost_pass"
const PARADISE_ISLAND: String = "paradise_island"
const EDUCATION_TOWN: String = "education_town"
const PACK_SCENE: String = "res://arenas/pack/pack_arena.tscn"
const ENTRIES: Dictionary = {
	"desert_canyon": {"ref": "arena:desert_canyon", "layout": "res://arenas/desert_canyon/layout.json",
		"scene": "res://arenas/desert_canyon/desert_canyon.tscn", "name": "ARENA_DESERT_CANYON"},
	"scrapyard_ring": {"ref": "arena:scrapyard_ring", "layout": "res://arenas/scrapyard_ring/layout.json",
		"scene": "res://arenas/scrapyard_ring/scrapyard_ring.tscn", "name": "ARENA_SCRAPYARD_RING"},
	"rooftop_helipad": {"ref": "arena:rooftop_helipad", "layout": "res://arenas/rooftop_helipad/layout.json",
		"scene": "res://arenas/rooftop_helipad/rooftop_helipad.tscn", "name": "ARENA_ROOFTOP_HELIPAD"},
	"prairie_farm": {"ref": "arena:prairie_farm", "layout": "res://arenas/prairie_farm/layout.json",
		"scene": "res://arenas/prairie_farm/prairie_farm.tscn", "name": "ARENA_PRAIRIE_FARM"},
	"frost_pass": {"ref": "arena:frost_pass", "layout": "res://arenas/frost_pass/layout.json",
		"scene": "res://arenas/frost_pass/frost_pass.tscn", "name": "ARENA_FROST_PASS"},
	"paradise_island": {"ref": "arena:paradise_island", "layout": "res://arenas/paradise_island/layout.json",
		"scene": "res://arenas/paradise_island/paradise_island.tscn", "name": "ARENA_PARADISE_ISLAND"},
	"education_town": {"ref": "arena:education_town", "layout": "res://arenas/education_town/layout.json",
		"scene": "res://arenas/education_town/education_town.tscn", "name": "ARENA_EDUCATION_TOWN",
		"missions_only": true, "has_missions": true},
}

static var _packs: Dictionary = {}


static func register_pack(manifest: ArenaPackManifest, dir_path: String) -> void:
	_packs[manifest.arena_id] = {
		"ref": "arena:%s" % manifest.arena_id,
		"layout": dir_path.path_join("layout.json"),
		"scene": PACK_SCENE,
		"name": manifest.display_name,
		"missions_only": manifest.missions_only,
		"has_missions": FileAccess.file_exists(dir_path.path_join("missions.json")),
		"pack": true,
		"manifest": manifest,
		"dir": dir_path,
	}


static func unregister_pack(id: String) -> void:
	_packs.erase(id)


## Battle arenas only (excludes `missions_only` arenas). Set `include_packs = false` for 2P.
static func ids(include_packs: bool = true) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in ENTRIES:
		if not bool((ENTRIES[id] as Dictionary).get("missions_only", false)):
			out.append(id)
	if include_packs:
		for id: String in _packs:
			if not bool((_packs[id] as Dictionary).get("missions_only", false)):
				out.append(id)
	return out


## Arenas shown in Mission Mode: `missions_only` arenas first (e.g. Education Town + packs),
## followed by built-in arenas that ship a mission set (e.g. Warsaw).
static func mission_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in ENTRIES:
		if bool((ENTRIES[id] as Dictionary).get("missions_only", false)):
			out.append(id)
	for id: String in _packs:
		if bool((_packs[id] as Dictionary).get("missions_only", false)):
			out.append(id)
	for id: String in ENTRIES:
		var d: Dictionary = ENTRIES[id] as Dictionary
		if bool(d.get("has_missions", false)) and not bool(d.get("missions_only", false)):
			out.append(id)
	for id: String in _packs:
		var pd: Dictionary = _packs[id] as Dictionary
		if bool(pd.get("has_missions", false)) and not bool(pd.get("missions_only", false)):
			out.append(id)
	return out


## Every registered arena, including `missions_only` arenas and loaded packs.
static func all_ids() -> PackedStringArray:
	var out := PackedStringArray(ENTRIES.keys())
	for id: String in _packs:
		out.append(id)
	return out


static func pack_ids() -> PackedStringArray:
	return PackedStringArray(_packs.keys())


static func is_missions_only(id: String) -> bool:
	return bool(_entry(id).get("missions_only", false))


static func is_pack(id: String) -> bool:
	return _packs.has(id)


static func pack_manifest(id: String) -> ArenaPackManifest:
	return _packs[id]["manifest"] as ArenaPackManifest if _packs.has(id) else null


static func pack_dir(id: String) -> String:
	return str(_packs[id]["dir"]) if _packs.has(id) else ""


static func has(id: String) -> bool:
	return ENTRIES.has(id) or _packs.has(id)


static func instantiate(id: String) -> Node3D:
	var node: Node3D = (load(scene_path(id)) as PackedScene).instantiate() as Node3D
	if is_pack(id) and node.has_method("configure"):
		node.call("configure", id)
	return node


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
	if _packs.has(id):
		return _packs[id] as Dictionary
	return ENTRIES.get(id, ENTRIES[DESERT_CANYON]) as Dictionary
