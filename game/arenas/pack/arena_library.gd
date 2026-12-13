## Online arena library client (T-056b, mirrors `VehicleLibrary`): fetches `<server>/arenas/catalog.json`
## using the same `LibraryServer` URL + API key as the Vehicle Library, downloads one arena `.zip`
## at a time, and installs it via `ArenaPackInstaller` (SHA-256 + full validation, atomic).
## Public: signals `catalog_loaded(error)`, `install_progress(id, fraction)`,
## `install_finished(id, problems)`, `thumb_loaded(id, texture)`; `entries`, `busy_id`, `packs_root`,
## `override_url`, `catalog_url()`, `fetch_catalog()`, `load_catalog_text(text)`, `parse_catalog(text)`,
## `entry(id)`, `status(e)`, `install(e) -> bool`, `install_from_file(e, zip) -> PackedStringArray`,
## `uninstall(id) -> bool`, `cancel()`, `fetch_thumb(e)`.
class_name ArenaLibrary
extends Node

signal catalog_loaded(error: String)
signal install_progress(id: String, fraction: float)
signal install_finished(id: String, problems: PackedStringArray)
signal thumb_loaded(id: String, texture: Texture2D)

const DOWNLOAD_DIR: String = "user://arena_packs_downloads"
const FORMAT: int = 1
const SHA256_HEX_CHARS: int = 64
const MAX_DOWNLOAD_MB: int = 64
const STATUS_DOWNLOAD: String = "download"
const STATUS_INSTALLED: String = "installed"
const STATUS_UPDATE: String = "update"
const STATUS_UNSUPPORTED: String = "unsupported"

var entries: Array[Dictionary] = []
var busy_id: String = ""
var packs_root: String = ArenaPackLoader.PACKS_DIR
## Optional test override (takes precedence over `LibraryServer.url()`).
var override_url: String = ""

var _catalog_req: HTTPRequest = null
var _pack_req: HTTPRequest = null
var _thumb_queue: Array[Dictionary] = []
var _thumb_req: HTTPRequest = null
var _busy_entry: Dictionary = {}


func _ready() -> void:
	_catalog_req = _new_request(_on_catalog_done)
	_pack_req = _new_request(_on_pack_done)
	_thumb_req = _new_request(_on_thumb_done)


func _process(_delta: float) -> void:
	if busy_id.is_empty():
		return
	var total: int = maxi(int(_busy_entry.get("size_bytes", 1)), 1)
	install_progress.emit(busy_id, clampf(float(_pack_req.get_downloaded_bytes()) / total, 0.0, 1.0))


func catalog_url() -> String:
	if not override_url.is_empty():
		return override_url
	var base: String = LibraryServer.url()
	if base.is_empty() and OS.is_debug_build() and FileAccess.file_exists(VehicleLibrary.URL_OVERRIDE_FILE):
		base = FileAccess.get_file_as_string(VehicleLibrary.URL_OVERRIDE_FILE).strip_edges()
	if base.is_empty():
		base = str(ProjectSettings.get_setting(VehicleLibrary.SETTING, ""))
	if base.is_empty():
		return ""
	return base.get_base_dir().path_join("arenas/catalog.json")


func fetch_catalog() -> void:
	var url: String = catalog_url()
	_catalog_req.cancel_request()
	if url.is_empty():
		catalog_loaded.emit("LIB_NO_URL")
	elif _catalog_req.request(url, _headers(url)) != OK:
		catalog_loaded.emit("LIB_OFFLINE")


func load_catalog_text(text: String) -> String:
	var parsed: Dictionary = parse_catalog(text)
	entries = parsed["entries"]
	if entries.is_empty() and not (parsed["problems"] as PackedStringArray).is_empty():
		return "LIB_BAD_CATALOG"
	return ""


static func parse_catalog(text: String) -> Dictionary:
	var problems := PackedStringArray()
	var out: Array[Dictionary] = []
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		problems.append("arena catalog: not a JSON object")
		return {"entries": out, "problems": problems}
	var data: Dictionary = json.data as Dictionary
	if int(data.get("format", 0)) != FORMAT or not (data.get("packs") is Array):
		problems.append("arena catalog: unsupported catalog format")
		return {"entries": out, "problems": problems}
	var seen: Dictionary = {}
	for raw: Variant in data["packs"]:
		var e: Dictionary = _parse_entry(raw)
		if e.is_empty() or seen.has(e["id"]):
			problems.append("arena catalog: skipped malformed or duplicate entry")
			continue
		seen[e["id"]] = true
		out.append(e)
	return {"entries": out, "problems": problems}


static func _parse_entry(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var d: Dictionary = raw as Dictionary
	var out: Dictionary = {
		"id": str(d.get("id", "")),
		"name": str(d.get("name", "")).strip_edges(),
		"version": int(d.get("version", 0)),
		"format": int(d.get("format", 0)),
		"palette": str(d.get("palette", "warsaw")),
		"missions_only": bool(d.get("missions_only", false)),
		"has_missions": bool(d.get("has_missions", false)),
		"description": str(d.get("description", "")).strip_edges(),
		"size_bytes": int(d.get("size_bytes", 0)),
		"sha256": str(d.get("sha256", "")).to_lower(),
		"url": str(d.get("url", "")),
		"thumb_url": str(d.get("thumb_url", "")),
	}
	var ok: bool = ArenaPackManifest.valid_id(str(out["id"])) and not str(out["name"]).is_empty() \
		and int(out["version"]) >= 1 and int(out["format"]) >= 1 and int(out["size_bytes"]) > 0 \
		and str(out["sha256"]).length() == SHA256_HEX_CHARS and str(out["sha256"]).is_valid_hex_number() \
		and not str(out["url"]).is_empty()
	return out if ok else {}


func entry(id: String) -> Dictionary:
	for e: Dictionary in entries:
		if str(e["id"]) == id:
			return e
	return {}


func status(e: Dictionary) -> String:
	if int(e.get("format", 0)) > ArenaPackManifest.FORMAT:
		return STATUS_UNSUPPORTED
	var have: int = ArenaPackInstaller.installed_version(str(e["id"]), packs_root)
	if have == 0:
		return STATUS_DOWNLOAD
	return STATUS_UPDATE if have < int(e["version"]) else STATUS_INSTALLED


func install(e: Dictionary) -> bool:
	if not busy_id.is_empty() or status(e) == STATUS_UNSUPPORTED:
		return false
	var cap: int = MAX_DOWNLOAD_MB * PackLoader.MB
	if int(e["size_bytes"]) > cap:
		install_finished.emit(str(e["id"]), PackedStringArray(["download: pack larger than allowed"]))
		return false
	DirAccess.make_dir_recursive_absolute(DOWNLOAD_DIR)
	_pack_req.download_file = _zip_path(str(e["id"]))
	_pack_req.body_size_limit = cap
	var zip_url: String = LibraryCatalog.resolve(catalog_url(), str(e["url"]))
	if _pack_req.request(zip_url, _headers(zip_url)) != OK:
		install_finished.emit(str(e["id"]), PackedStringArray(["download: cannot start"]))
		return false
	busy_id = str(e["id"])
	_busy_entry = e
	return true


func install_from_file(e: Dictionary, zip_path: String) -> PackedStringArray:
	return ArenaPackInstaller.install_zip(zip_path, str(e["id"]), str(e["sha256"]), packs_root)


func uninstall(id: String) -> bool:
	return ArenaPackInstaller.uninstall("pack.%s" % id, packs_root)


func cancel() -> void:
	if busy_id.is_empty():
		return
	_pack_req.cancel_request()
	var id: String = busy_id
	_finish_busy()
	install_finished.emit(id, PackedStringArray(["download: cancelled"]))


func fetch_thumb(e: Dictionary) -> void:
	if str(e.get("thumb_url", "")).is_empty():
		return
	_thumb_queue.append(e)
	if _thumb_queue.size() == 1:
		_next_thumb()


func _on_catalog_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and (code == 401 or code == 403):
		catalog_loaded.emit("LIB_UNAUTHORIZED")
	elif result != HTTPRequest.RESULT_SUCCESS or code != 200:
		catalog_loaded.emit("LIB_OFFLINE")
	else:
		catalog_loaded.emit(load_catalog_text(body.get_string_from_utf8()))


func _on_pack_done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var e: Dictionary = _busy_entry
	var id: String = busy_id
	_finish_busy()
	if id.is_empty():
		return
	var problems := PackedStringArray()
	if result == HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED:
		problems.append("download: pack larger than allowed")
	elif result != HTTPRequest.RESULT_SUCCESS or code != 200:
		problems.append("download: failed (%d / HTTP %d)" % [result, code])
	else:
		problems = install_from_file(e, _zip_path(id))
	DirAccess.remove_absolute(_zip_path(id))
	install_finished.emit(id, problems)


func _next_thumb() -> void:
	while not _thumb_queue.is_empty():
		var e: Dictionary = _thumb_queue[0]
		var thumb_url: String = LibraryCatalog.resolve(catalog_url(), str(e["thumb_url"]))
		if _thumb_req.request(thumb_url, _headers(thumb_url)) == OK:
			return
		_thumb_queue.pop_front()


func _on_thumb_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var e: Dictionary = _thumb_queue.pop_front() if not _thumb_queue.is_empty() else {}
	var img := Image.new()
	if not e.is_empty() and result == HTTPRequest.RESULT_SUCCESS and code == 200 \
			and img.load_png_from_buffer(body) == OK:
		thumb_loaded.emit(str(e["id"]), ImageTexture.create_from_image(img))
	_next_thumb()


func _finish_busy() -> void:
	busy_id = ""
	_busy_entry = {}


func _headers(request_url: String) -> PackedStringArray:
	return LibraryServer.headers_for(request_url, catalog_url(), LibraryServer.api_key())


func _zip_path(id: String) -> String:
	return DOWNLOAD_DIR.path_join("%s.zip" % id)


func _new_request(done: Callable) -> HTTPRequest:
	var req := HTTPRequest.new()
	req.use_threads = true
	add_child(req)
	req.request_completed.connect(done)
	return req
