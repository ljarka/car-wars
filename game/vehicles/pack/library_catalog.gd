## The online vehicle library's `catalog.json` (T-027b, ADR 0023 item 8), built by
## `tools/vehicle_packs/build_catalog.py`:
## `{"format": 1, "packs": [{"id", "name", "version", "format", "base", "chassis", "special",
##   "size_bytes", "sha256", "url", "thumb_url", "physics": {...}}]}`.
## `url` / `thumb_url` may be relative to the catalog's own URL. Entries with a newer pack
## `format` than this game reads are kept but marked unsupported ("update the game").
## Public (static): `FORMAT`, `parse(text) -> {entries: Array[Dictionary], problems}`,
## `supported(entry) -> bool`, `resolve(catalog_url, url) -> String`.
class_name LibraryCatalog
extends RefCounted

const FORMAT: int = 1
const SHA256_HEX_CHARS: int = 64


static func parse(text: String) -> Dictionary:
	var problems: PackedStringArray = PackedStringArray()
	var entries: Array[Dictionary] = []
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		problems.append("catalog: not a JSON object")
		return {"entries": entries, "problems": problems}
	var data: Dictionary = json.data
	if PackManifest.int_of(data, "format") != FORMAT or not data.get("packs") is Array:
		problems.append("catalog: unsupported catalog format")
		return {"entries": entries, "problems": problems}
	var seen: Dictionary = {}
	for raw: Variant in data["packs"]:
		var entry: Dictionary = _entry(raw)
		if entry.is_empty() or seen.has(entry["id"]):
			problems.append("catalog: skipped a malformed or duplicate entry")
			continue
		seen[entry["id"]] = true
		entries.append(entry)
	return {"entries": entries, "problems": problems}


static func supported(entry: Dictionary) -> bool:
	return int(entry.get("format", 0)) <= PackManifest.FORMAT


static func resolve(catalog_url: String, url: String) -> String:
	if url.begins_with("http://") or url.begins_with("https://") or catalog_url.is_empty():
		return url
	return catalog_url.get_base_dir().path_join(url)


static func _entry(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var d: Dictionary = raw
	var out: Dictionary = {"id": str(d.get("id", "")), "name": str(d.get("name", "")),
		"version": PackManifest.int_of(d, "version"), "format": PackManifest.int_of(d, "format"),
		"base": str(d.get("base", "")), "chassis": str(d.get("chassis", "")),
		"special": str(d.get("special", "")), "size_bytes": PackManifest.int_of(d, "size_bytes"),
		"sha256": str(d.get("sha256", "")).to_lower(), "url": str(d.get("url", "")),
		"thumb_url": str(d.get("thumb_url", "")),
		"physics": d.get("physics") if d.get("physics") is Dictionary else {}}
	var ok: bool = PackManifest.valid_id(out["id"]) and not str(out["name"]).is_empty() \
		and int(out["version"]) >= 1 and int(out["format"]) >= 1 and int(out["size_bytes"]) > 0 \
		and str(out["sha256"]).length() == SHA256_HEX_CHARS and str(out["sha256"]).is_valid_hex_number() \
		and not str(out["url"]).is_empty()
	return out if ok else {}
