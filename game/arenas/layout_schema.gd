## `layout.json` schema (T-015, specs/game-design.md §7.1, ADR 0008 item 2): validation of an arena
## layout against the common arena contract, plus typed readers used by `ArenaBuilder`.
## Layout keys: `id` (`arena:*`), `size_m` [w, d], `ground` {size_m, material, heightmap?: EXR path, T-060}, `spawns`
## [{slot, pos, yaw_deg}], `pads` [{id, kind: crate|repair|boost|special|drone, pos}], `props`
## [{id, kind: fuel_barrel|gas_pump|guardrail, pos, yaw_deg?, length_m?, drop?}], `terrain`
## [{type: box|ramp|cylinder|hill, pos, size, yaw_deg?, material, crest?}], `prefabs` [{scene, pos, yaw_deg?}],
## `scenery` [{scene, pos, yaw_deg?, scale?}] (visual only), `waypoints` {nodes [{id, pos}],
## edges [{a, b, type: drive|ramp|jump, oneway?}]}. Ramp `pos` = centre of the low edge, rising
## `size.y` over `size.z` along local -Z. Hill (T-045) `pos` = centre of its elliptical base
## (`size.x` x `size.z`), peak `size.y` at local `crest` [x, z] (default the centre).
## Public (static): `MATERIALS`, `PREFABS`, `validate(layout, contract := true) -> PackedStringArray`,
## `vec3(value) -> Vector3`, `load_file(path) -> Dictionary` (empty on a parse error).
class_name LayoutSchema
extends RefCounted

const MATERIALS: Dictionary = {
	"ground": "res://assets/look/surface_ground.tres", "rock": "res://assets/look/surface_rock.tres",
	"concrete": "res://assets/look/surface_concrete.tres", "ramp": "res://assets/look/surface_ramp.tres",
	"metal": "res://assets/look/surface_metal.tres", "accent": "res://assets/look/surface_accent.tres",
	"grass": "res://assets/look/surface_grass.tres", "snow": "res://assets/look/surface_snow.tres",
	"island": "res://assets/look/island_ground.tres",
}
const PREFABS: Dictionary = {
	"wall": "res://arenas/prefabs/wall.tscn", "pillar": "res://arenas/prefabs/pillar.tscn",
	"mound": "res://arenas/prefabs/ramp.tscn", "barn": "res://arenas/prefabs/barn.tscn",
	"water_pool": "res://arenas/prefabs/water_pool.tscn",
	"open_container": "res://arenas/prefabs/open_container.tscn",
	"garage_door": "res://arenas/prefabs/garage_door.tscn",
	"conveyor_belt": "res://arenas/prefabs/conveyor_belt.tscn",
	"car_lift": "res://arenas/prefabs/car_lift.tscn",
	"balloon_lift": "res://arenas/prefabs/balloon_lift.tscn",
	"oil_slick": "res://arenas/prefabs/oil_slick.tscn",
	"ice_zone": "res://arenas/prefabs/ice_zone.tscn",
	"ocean": "res://arenas/prefabs/ocean.tscn", "waterfall": "res://arenas/prefabs/waterfall.tscn",
}
const PAD_KINDS: PackedStringArray = ["crate", "repair", "boost", "special", "drone"]
const PROP_KINDS: PackedStringArray = ["fuel_barrel", "gas_pump", "guardrail", "hay_bale", "lamp_post", "gas_station"]
const TERRAIN_TYPES: PackedStringArray = ["box", "ramp", "cylinder", "hill"]
const ROAD_STYLES: PackedStringArray = ["dirt", "asphalt", "hazard", "edge_glow", "snow"]
const EDGE_TYPES: PackedStringArray = ["drive", "ramp", "jump"]
const MAX_PADS: int = 16
const MAX_PROPS: int = 48
const MIN_WAYPOINTS: int = 16
const MAX_MISSION_SIZE_M: float = 340.0
## Contract counts per pad kind: [min, max] (§7.1; `special` = the Golden Crate hotspot).
const PAD_COUNTS: Dictionary = {"crate": [4, 6], "special": [1, 1], "repair": [2, 2], "boost": [2, 4]}


static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


static func vec3(value: Variant) -> Vector3:
	if value is Array and (value as Array).size() == 3:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return Vector3.ZERO


## Problems found (empty = valid). `contract` adds the §7.1 counts (off for the test sandbox).
## `missions_only` layouts (T-055) may be up to 340 m wide and omit combat-only pad counts.
## `pack_dir` enables `pack://assets/*.glb` scenery checks for downloaded arena packs (T-056a).
static func validate(layout: Dictionary, contract: bool = true, pack_dir: String = "") -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var missions_only: bool = bool(layout.get("missions_only", false))
	var max_size: float = MAX_MISSION_SIZE_M if missions_only else 180.0
	if not str(layout.get("id", "")).begins_with("arena:"):
		out.append("id must start with arena:")
	var size: Array = layout.get("size_m", [])
	if size.size() != 2:
		out.append("size_m must be [w, d]")
	elif contract and (float(size[0]) < 110.0 or float(size[0]) > max_size or float(size[1]) < 110.0 or float(size[1]) > max_size):
		out.append("size_m %s outside the 110-%d m contract" % [str(size), int(max_size)])
	_check_spawns(layout.get("spawns", []), out)
	_check_pads(layout.get("pads", []), contract and not missions_only, out)
	_check_props(layout.get("props", []), out)
	for t: Variant in layout.get("terrain", []):
		var d: Dictionary = t if t is Dictionary else {}
		if not TERRAIN_TYPES.has(str(d.get("type", ""))) or not MATERIALS.has(str(d.get("material", ""))) \
				or (d.get("size", []) as Array).size() != 3:
			out.append("bad terrain entry %s" % str(t))
	for p: Variant in layout.get("prefabs", []):
		if not (p is Dictionary) or not PREFABS.has(str((p as Dictionary).get("scene", ""))):
			out.append("unknown prefab %s" % str(p))
	for s: Variant in layout.get("scenery", []):
		if not (s is Dictionary):
			out.append("missing scenery %s" % str(s))
			continue
		var spath: String = str((s as Dictionary).get("scene", ""))
		if spath.begins_with("pack://"):
			var rel: String = spath.trim_prefix("pack://")
			if pack_dir.is_empty() or not ArenaPackArchive.is_allowed_entry(rel) or not rel.ends_with(".glb") or not FileAccess.file_exists(pack_dir.path_join(rel)):
				out.append("missing pack scenery %s" % str(s))
		elif not ResourceLoader.exists(spath):
			out.append("missing scenery %s" % str(s))
	for r: Variant in layout.get("roads", []):
		var rd: Dictionary = r if r is Dictionary else {}
		if (rd.get("pos", []) as Array).size() != 3 or (rd.get("size", []) as Array).size() != 2 \
				or not ROAD_STYLES.has(str(rd.get("style", "dirt"))):
			out.append("bad road entry %s" % str(r))
	if contract or layout.has("waypoints"):
		_check_waypoints(layout.get("waypoints", {}), out)
	return out


static func _check_spawns(spawns: Array, out: PackedStringArray) -> void:
	var slots: Array[int] = []
	for s: Variant in spawns:
		slots.append(int((s as Dictionary).get("slot", -1)) if s is Dictionary else -1)
	slots.sort()
	if slots != [0, 1]:
		out.append("spawns must be slots 0 and 1 (got %s)" % str(slots))


static func _check_pads(pads: Array, contract: bool, out: PackedStringArray) -> void:
	var ids: Dictionary = {}
	var counts: Dictionary = {}
	for p: Variant in pads:
		var d: Dictionary = p if p is Dictionary else {}
		var id: int = int(d.get("id", -1))
		var kind: String = str(d.get("kind", ""))
		if id < 0 or id >= MAX_PADS or ids.has(id):
			out.append("pad id %d not unique in 0..%d" % [id, MAX_PADS - 1])
		if not PAD_KINDS.has(kind):
			out.append("pad %d has unknown kind %s" % [id, kind])
		ids[id] = true
		counts[kind] = int(counts.get(kind, 0)) + 1
	if contract:
		for kind: String in PAD_COUNTS:
			var n: int = int(counts.get(kind, 0))
			if n < int(PAD_COUNTS[kind][0]) or n > int(PAD_COUNTS[kind][1]):
				out.append("%d %s pads, contract %s" % [n, kind, str(PAD_COUNTS[kind])])


static func _check_props(props: Array, out: PackedStringArray) -> void:
	if props.size() > MAX_PROPS:
		out.append("%d props > %d (u64 bitmask)" % [props.size(), MAX_PROPS])
	var ids: Dictionary = {}
	for p: Variant in props:
		var d: Dictionary = p if p is Dictionary else {}
		var id: int = int(d.get("id", -1))
		if id < 0 or id >= MAX_PROPS or ids.has(id):
			out.append("prop id %d not unique in 0..%d" % [id, MAX_PROPS - 1])
		if not PROP_KINDS.has(str(d.get("kind", ""))):
			out.append("prop %d has unknown kind %s" % [id, str(d.get("kind", ""))])
		ids[id] = true


static func _check_waypoints(wp: Variant, out: PackedStringArray) -> void:
	var d: Dictionary = wp if wp is Dictionary else {}
	var nodes: Array = d.get("nodes", [])
	if nodes.size() < MIN_WAYPOINTS:
		out.append("%d waypoint nodes < %d" % [nodes.size(), MIN_WAYPOINTS])
	var ids: Dictionary = {}
	for n: Variant in nodes:
		var id: int = int((n as Dictionary).get("id", -1)) if n is Dictionary else -1
		if id < 0 or ids.has(id):
			out.append("waypoint id %d not unique" % id)
		ids[id] = true
	var types: Dictionary = {}
	for e: Variant in d.get("edges", []):
		var ed: Dictionary = e if e is Dictionary else {}
		if not ids.has(int(ed.get("a", -1))) or not ids.has(int(ed.get("b", -1))) \
				or not EDGE_TYPES.has(str(ed.get("type", ""))):
			out.append("bad waypoint edge %s" % str(e))
		types[str(ed.get("type", ""))] = true
	if not (types.has("ramp") and types.has("jump")):
		out.append("waypoint graph needs ramp and jump links")
	if nodes.size() >= 2 and not WaypointPath.from_layout(d).is_strongly_connected():
		out.append("waypoint graph not strongly connected")
