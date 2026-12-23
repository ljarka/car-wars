## Shareable QR payload codec for Vehicle/Arena Library server settings: packs the server URL and
## optional API key into a compact URI (`carwars://library?u=...&k=...`) so another phone can scan
## one QR code instead of typing a long API key. Also accepts plain http(s) URLs or JSON objects
## (`{"url", "api_key"}`) when decoding.
## Public: `SCHEME_PREFIX`, `encode(server_url, api_key) -> String`,
## `decode(payload) -> Dictionary` (`{ok, url, api_key}` or `{ok: false, error}`),
## `active_url() -> String`.
class_name LibraryServerShare
extends RefCounted

const SCHEME_PREFIX: String = "carwars://library"


static func encode(server_url: String, api_key: String) -> String:
	var u: String = LibraryServer.normalize(server_url)
	if u.is_empty() or not LibraryServer.valid_url(u):
		return ""
	var out: String = SCHEME_PREFIX + "?u=" + u.uri_encode()
	var k: String = api_key.strip_edges()
	if not k.is_empty():
		out += "&k=" + k.uri_encode()
	return out


static func decode(payload: String) -> Dictionary:
	var text: String = payload.strip_edges()
	if text.is_empty():
		return _err()
	var lower: String = text.to_lower()
	if lower.begins_with(SCHEME_PREFIX):
		return _decode_uri(text)
	if lower.begins_with("http://") or lower.begins_with("https://"):
		return _result(text, "")
	if text.begins_with("{"):
		return _decode_json(text)
	return _err()


## Returns the currently active library catalog URL (saved `LibraryServer.url()` > debug override
## file > project setting), so a phone connected via any source can share it.
static func active_url() -> String:
	var saved: String = LibraryServer.url()
	if not saved.is_empty():
		return saved
	if OS.is_debug_build() and FileAccess.file_exists(VehicleLibrary.URL_OVERRIDE_FILE):
		var file_url: String = FileAccess.get_file_as_string(VehicleLibrary.URL_OVERRIDE_FILE).strip_edges()
		if not file_url.is_empty():
			return file_url
	return str(ProjectSettings.get_setting(VehicleLibrary.SETTING, "")).strip_edges()


static func _decode_uri(text: String) -> Dictionary:
	var q: int = text.find("?")
	if q < 0:
		return _err()
	var url_val: String = ""
	var key_val: String = ""
	for pair: String in text.substr(q + 1).split("&", false):
		var eq: int = pair.find("=")
		if eq <= 0:
			continue
		var k: String = pair.substr(0, eq).to_lower()
		var v: String = pair.substr(eq + 1).uri_decode()
		if k == "u" or k == "url":
			url_val = v
		elif k == "k" or k == "key" or k == "api_key":
			key_val = v
	return _result(url_val, key_val)


static func _decode_json(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return _err()
	var d: Dictionary = parsed as Dictionary
	var u: String = str(d.get("url", d.get("u", "")))
	var k: String = str(d.get("api_key", d.get("key", d.get("k", ""))))
	return _result(u, k)


static func _result(raw_url: String, raw_key: String) -> Dictionary:
	var u: String = LibraryServer.normalize(raw_url)
	if u.is_empty() or not LibraryServer.valid_url(u):
		return _err()
	return {"ok": true, "url": u, "api_key": raw_key.strip_edges()}


static func _err() -> Dictionary:
	return {"ok": false, "error": "LIB_QR_INVALID"}
