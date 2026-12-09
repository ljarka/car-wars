## Vehicle Library server settings typed in the game (T-027d): catalog URL + optional API key,
## kept in the app-private `user://vehicle_library.cfg`. The key is sent only to the catalog's own
## scheme + host + port (`headers_for`), so an absolute pack url on another host never sees it.
## Public: `CONFIG_PATH`, static `path` (tests point it elsewhere), `url()`, `api_key()`,
## `save(url, api_key) -> bool` (false = not an http(s) URL), `clear()`, `valid_url(url)`,
## `origin(url)`, `headers_for(request_url, catalog_url, api_key) -> PackedStringArray`.
class_name LibraryServer
extends RefCounted

const CONFIG_PATH: String = "user://vehicle_library.cfg"
const SECTION: String = "server"

static var path: String = CONFIG_PATH


static func url() -> String:
	return str(_load().get_value(SECTION, "url", "")).strip_edges()


static func api_key() -> String:
	return str(_load().get_value(SECTION, "api_key", "")).strip_edges()


## Empty `server_url` clears the in-game URL (falls back to the built-in one).
static func save(server_url: String, key: String) -> bool:
	var u: String = server_url.strip_edges()
	if not u.is_empty() and not valid_url(u):
		return false
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value(SECTION, "url", u)
	cfg.set_value(SECTION, "api_key", key.strip_edges())
	return cfg.save(path) == OK


static func clear() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


static func valid_url(u: String) -> bool:
	var lower: String = u.to_lower()
	for scheme: String in ["http://", "https://"]:
		if lower.begins_with(scheme) and lower.length() > scheme.length():
			return true
	return false


## `scheme://host[:port]` lower-cased, "" when `u` is not an http(s) URL.
static func origin(u: String) -> String:
	if not valid_url(u):
		return ""
	var scheme_end: int = u.find("://") + 3
	var rest: String = u.substr(scheme_end)
	for sep: String in ["/", "?", "#"]:
		var cut: int = rest.find(sep)
		if cut >= 0:
			rest = rest.substr(0, cut)
	return (u.substr(0, scheme_end) + rest.get_slice("@", rest.get_slice_count("@") - 1)).to_lower()


static func headers_for(request_url: String, catalog_url: String, key: String) -> PackedStringArray:
	var headers: PackedStringArray = PackedStringArray()
	if key.is_empty() or origin(request_url).is_empty() or origin(request_url) != origin(catalog_url):
		return headers
	headers.append("Authorization: Bearer " + key)
	headers.append("X-API-Key: " + key)
	return headers


static func _load() -> ConfigFile:
	var cfg: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(path):
		cfg.load(path)
	return cfg
