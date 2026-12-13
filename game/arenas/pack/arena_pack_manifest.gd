## Parsed `manifest.json` of a downloadable arena pack (T-056a, mirrors `PackManifest` / ADR 0023).
## Data only: format 1, id -> `pack.<id>`, display name, integer version >= 1, built-in `LookPalette`
## key (`warsaw`, `farm`, `desert`, `scrapyard`, `rooftop`), and `missions_only` flag.
## Public: `FORMAT`, `PALETTES`, `id`, `arena_id`, `display_name`, `version`, `palette`,
## `missions_only`, `description`, `parse(text)`, `from_dict(d)`, `valid_id(id)`, `palette_path()`.
class_name ArenaPackManifest
extends RefCounted

const FORMAT: int = 1
const PALETTES: Dictionary = {
	"warsaw": "res://assets/look/warsaw_palette.tres",
	"funfair": "res://assets/look/funfair_palette.tres",
	"farm": "res://assets/look/farm_palette.tres",
	"desert": "res://assets/look/sandbox_palette.tres",
	"scrapyard": "res://assets/look/scrapyard_palette.tres",
	"rooftop": "res://assets/look/rooftop_palette.tres",
}

var id: String = ""
var arena_id: String = ""
var display_name: String = ""
var version: int = 1
var palette: String = "warsaw"
var missions_only: bool = false
var description: String = ""


static func valid_id(raw: String) -> bool:
	if raw.length() < 2 or raw.length() > 32:
		return false
	for i: int in raw.length():
		var c: int = raw.unicode_at(i)
		var ok: bool = (c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95
		if not ok or (i == 0 and (c < 97 or c > 122)):
			return false
	return true


static func parse(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {"manifest": null, "problems": PackedStringArray(["manifest: invalid JSON"])}
	return from_dict(parsed as Dictionary)


static func from_dict(d: Dictionary) -> Dictionary:
	var problems := PackedStringArray()
	if int(d.get("format", 0)) != FORMAT:
		problems.append("manifest: format must be %d" % FORMAT)
	var raw_id: String = str(d.get("id", ""))
	if not valid_id(raw_id):
		problems.append("manifest: invalid id '%s' (lowercase a-z, 0-9, _, 2..32 chars)" % raw_id)
	var dname: String = str(d.get("name", "")).strip_edges()
	if dname.is_empty() or dname.length() > 40:
		problems.append("manifest: name must be 1..40 chars")
	var ver: int = int(d.get("version", 0))
	if ver < 1:
		problems.append("manifest: version must be >= 1")
	var pal: String = str(d.get("palette", "warsaw"))
	if not PALETTES.has(pal):
		problems.append("manifest: unknown palette '%s'" % pal)
	if not problems.is_empty():
		return {"manifest": null, "problems": problems}
	var m := ArenaPackManifest.new()
	m.id = raw_id
	m.arena_id = "pack.%s" % raw_id
	m.display_name = dname
	m.version = ver
	m.palette = pal
	m.missions_only = bool(d.get("missions_only", false))
	m.description = str(d.get("description", "")).strip_edges().left(120)
	return {"manifest": m, "problems": problems}


func palette_path() -> String:
	return str(PALETTES.get(palette, PALETTES["warsaw"]))
