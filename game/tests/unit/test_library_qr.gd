## Unit tests for `QrEncoder`, `QrReedSolomon`, and `LibraryServerShare`: verifies QR versions
## 1–14 (ECC M), finder/timing/dark-module geometry, PNG image output with quiet zone, and share
## URI / URL / JSON round-trips and rejection of invalid payloads.
extends TestCase


func test_share_uri_round_trip() -> void:
	var uri: String = LibraryServerShare.encode("192.168.0.10:8765", "long-secret_key+123/==")
	assert_true(uri.begins_with("carwars://library?u="), "uses carwars://library scheme")
	var decoded: Dictionary = LibraryServerShare.decode(uri)
	assert_true(bool(decoded["ok"]), "decoded ok")
	assert_eq(decoded["url"], "http://192.168.0.10:8765/catalog.json", "url normalized")
	assert_eq(decoded["api_key"], "long-secret_key+123/==", "special chars in key preserved")


func test_share_without_key_and_fallbacks() -> void:
	var uri: String = LibraryServerShare.encode("https://cars.example.com/lib", "")
	assert_false(uri.contains("&k="), "empty key omitted from uri")
	var d_uri: Dictionary = LibraryServerShare.decode(uri)
	assert_true(bool(d_uri["ok"]), "uri without key ok")
	assert_eq(d_uri["url"], "https://cars.example.com/lib/catalog.json", "url decoded")
	assert_eq(d_uri["api_key"], "", "empty key")
	var d_http: Dictionary = LibraryServerShare.decode("https://cars.example.com/packs")
	assert_true(bool(d_http["ok"]), "plain https url accepted")
	assert_eq(d_http["url"], "https://cars.example.com/packs/catalog.json", "plain url normalized")
	var d_json: Dictionary = LibraryServerShare.decode('{"url":"http://10.0.0.5:8765","api_key":"k9"}')
	assert_true(bool(d_json["ok"]), "json payload accepted")
	assert_eq(d_json["url"], "http://10.0.0.5:8765/catalog.json", "json url normalized")
	assert_eq(d_json["api_key"], "k9", "json api_key decoded")


func test_share_rejects_invalid_inputs() -> void:
	assert_eq(LibraryServerShare.encode("", "k"), "", "empty url not encoded")
	assert_eq(LibraryServerShare.encode("not a url", "k"), "", "bad url not encoded")
	for bad: String in ["", "hello world", "ftp://example.com/x", "carwars://library",
			"carwars://library?k=onlykey", "{}"]:
		var d: Dictionary = LibraryServerShare.decode(bad)
		assert_false(bool(d["ok"]), "rejected: %s" % bad)
		assert_eq(d["error"], "LIB_QR_INVALID", "error key")


func test_qr_encoder_versions_and_geometry() -> void:
	var short_qr: Dictionary = QrEncoder.encode("hi")
	assert_eq(int(short_qr["version"]), 1, "short text uses version 1")
	assert_eq(int(short_qr["size"]), 21, "v1 is 21x21")
	var m1: PackedByteArray = short_qr["modules"] as PackedByteArray
	assert_eq(m1.size(), 21 * 21, "module buffer size")
	assert_eq(m1[0], 1, "top-left finder corner is dark")
	assert_eq(m1[1 * 21 + 1], 0, "top-left finder inner ring is light")
	assert_eq(m1[3 * 21 + 3], 1, "top-left finder center is dark")
	assert_eq(m1[(21 - 8) * 21 + 8], 1, "dark module set")
	var long_key: String = "k".repeat(180)
	var long_uri: String = LibraryServerShare.encode("https://cars.example.com/catalog.json", long_key)
	var long_qr: Dictionary = QrEncoder.encode(long_uri)
	assert_true(int(long_qr["version"]) >= 10, "long payload selects version >= 10 (16-bit len)")
	var v7_qr: Dictionary = QrEncoder.encode("x".repeat(110))
	assert_eq(int(v7_qr["version"]), 7, "110 bytes selects version 7")
	var v7_s: int = int(v7_qr["size"])
	var v7_m: PackedByteArray = v7_qr["modules"] as PackedByteArray
	assert_eq(v7_m[6 * v7_s + 22], 1, "v7 alignment center on timing row is dark")
	assert_eq(v7_m[5 * v7_s + 22], 0, "v7 alignment inner ring on timing row is light")
	assert_eq(v7_m[4 * v7_s + 22], 1, "v7 alignment outer ring on timing row is dark")
	assert_eq(QrEncoder.encode(""), {}, "empty rejected")
	assert_eq(QrEncoder.encode("x".repeat(400)), {}, "over capacity rejected")


func test_qr_to_image_dimensions_and_quiet_zone() -> void:
	var img: Image = QrEncoder.to_image("carwars://library?u=http%3A%2F%2F1.2.3.4", 4, 4)
	assert_true(img != null, "image created")
	var qr: Dictionary = QrEncoder.encode("carwars://library?u=http%3A%2F%2F1.2.3.4")
	var expected_px: int = (int(qr["size"]) + 8) * 4
	assert_eq(img.get_width(), expected_px, "width includes quiet zone")
	assert_eq(img.get_height(), expected_px, "height includes quiet zone")
	assert_eq(img.get_pixel(0, 0), Color.WHITE, "top-left quiet zone is white")
	assert_eq(img.get_pixel(4 * 4, 4 * 4), Color.BLACK, "top-left finder pixel is black")
