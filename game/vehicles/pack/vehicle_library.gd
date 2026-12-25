## Online vehicle library client (T-027b, ADR 0023 items 1 and 8): fetches the curated
## `catalog.json`, downloads one pack `.zip` at a time (size capped by `packs.max_download_mb`),
## then hands it to `PackInstaller` (sha256 + full validation, atomic). Thumbnails are fetched on
## request. Add it to the tree where it is used (library screen; T-027c lobby).
## Catalog URL order: the in-game setting (`LibraryServer`, T-027d) > in debug builds the text file
## `user://vehicle_library_url.txt` (emulator / local server tests) > the project setting
## `car_wars/vehicle_library_url`. Requests to the catalog's host carry the API key (T-027d).
## Catalog errors: `LIB_NO_URL`, `LIB_OFFLINE`, `LIB_UNAUTHORIZED` (HTTP 401/403), `LIB_BAD_CATALOG`.
## Public: signals `catalog_loaded(error)`, `install_progress(id, fraction)`,
## `install_finished(id, problems)`, `thumb_loaded(id, texture)`; `entries`, `busy_id`,
## `catalog_url()`, `fetch_catalog()`, `load_catalog_text(text)`, `entry(id)`, `status(entry)`,
## `install(entry) -> bool`, `install_from_file(entry, zip_path) -> PackedStringArray`,
## `cancel()`, `fetch_thumb(entry)`. Status: `STATUS_DOWNLOAD/INSTALLED/UPDATE/UNSUPPORTED`.
class_name VehicleLibrary
extends Node

signal catalog_loaded(error: String)
signal install_progress(id: String, fraction: float)
signal install_finished(id: String, problems: PackedStringArray)
signal thumb_loaded(id: String, texture: Texture2D)

const SETTING: String = "car_wars/vehicle_library_url"
const URL_OVERRIDE_FILE: String = "user://vehicle_library_url.txt"
const DOWNLOAD_DIR: String = "user://vehicle_packs_downloads"
const STATUS_DOWNLOAD: String = "download"
const STATUS_INSTALLED: String = "installed"
const STATUS_UPDATE: String = "update"
const STATUS_UNSUPPORTED: String = "unsupported"

var entries: Array[Dictionary] = []
var busy_id: String = ""
var packs_root: String = PackLoader.PACKS_DIR
var download_dir: String = DOWNLOAD_DIR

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
	var typed: String = LibraryServer.url()
	if not typed.is_empty():
		return typed
	if OS.is_debug_build() and FileAccess.file_exists(URL_OVERRIDE_FILE):
		var text: String = FileAccess.get_file_as_string(URL_OVERRIDE_FILE).strip_edges()
		if not text.is_empty():
			return text
	return str(ProjectSettings.get_setting(SETTING, ""))


func fetch_catalog() -> void:
	var url: String = catalog_url()
	_catalog_req.cancel_request()
	if url.is_empty():
		catalog_loaded.emit("LIB_NO_URL")
	elif _catalog_req.request(url, _headers(url)) != OK:
		catalog_loaded.emit("LIB_OFFLINE")


## Tests / offline use: parse catalog text directly.
func load_catalog_text(text: String) -> String:
	var parsed: Dictionary = LibraryCatalog.parse(text)
	entries = parsed["entries"]
	if entries.is_empty() and not (parsed["problems"] as PackedStringArray).is_empty():
		return "LIB_BAD_CATALOG"
	return ""


func entry(id: String) -> Dictionary:
	for e: Dictionary in entries:
		if e["id"] == id:
			return e
	return {}


func status(e: Dictionary) -> String:
	if not LibraryCatalog.supported(e):
		return STATUS_UNSUPPORTED
	var have: int = PackInstaller.installed_version(str(e["id"]), packs_root)
	if have == 0:
		return STATUS_DOWNLOAD
	return STATUS_UPDATE if have < int(e["version"]) else STATUS_INSTALLED


## Starts the download of `e`; false if another install runs, it is unsupported or too large.
func install(e: Dictionary) -> bool:
	if not busy_id.is_empty() or not LibraryCatalog.supported(e):
		return false
	var cap: int = Tuning.get_int("packs.max_download_mb") * PackLoader.MB
	if int(e["size_bytes"]) > cap:
		install_finished.emit(str(e["id"]), PackedStringArray(["download: pack larger than allowed"]))
		return false
	DirAccess.make_dir_recursive_absolute(download_dir)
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
	return PackInstaller.install_zip(zip_path, str(e["id"]), str(e["sha256"]), packs_root)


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
	var problems: PackedStringArray = PackedStringArray()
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
	var img: Image = Image.new()
	if not e.is_empty() and result == HTTPRequest.RESULT_SUCCESS and code == 200 \
			and img.load_png_from_buffer(body) == OK:
		thumb_loaded.emit(str(e["id"]), ImageTexture.create_from_image(img))
	_next_thumb()


func _finish_busy() -> void:
	busy_id = ""
	_busy_entry = {}


func _headers(request_url: String) -> PackedStringArray:
	var headers: PackedStringArray = LibraryServer.headers_for(request_url, catalog_url(), LibraryServer.api_key())
	headers.append(LibraryCatalog.caps_header())
	return headers


func _zip_path(id: String) -> String:
	return download_dir.path_join("%s.zip" % id)


func _new_request(done: Callable) -> HTTPRequest:
	var req: HTTPRequest = HTTPRequest.new()
	req.use_threads = true
	add_child(req)
	req.request_completed.connect(done)
	return req
