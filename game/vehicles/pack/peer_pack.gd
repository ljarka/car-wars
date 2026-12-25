## The opponent's vehicle pack in 2P (T-027c, ADR 0023 item 6). `spec_of` turns an installed pack
## into the small `pack_spec` sent in `lobby_state`; `register` turns a received (untrusted) spec
## into a transient car `pack.<id>@peer`: the pack's physics, Special and name with the base car's
## visual at the pack's length. It is never written to disk and never listed by `pack_ids()`.
## Public (static): `MAX_SPEC_BYTES`, `spec_of(vehicle_id) -> Dictionary` ({} = not a pack),
## `parse(raw) -> PackManifest` (null = malformed), `register(raw) -> String` (transient vehicle
## id, "" = malformed), `sim_hash(vehicle_id) -> String` (what both phones must agree on; the same
## for `pack.<id>` and `pack.<id>@peer`, "" = not a pack).
class_name PeerPack
extends RefCounted

const MAX_SPEC_BYTES: int = 2048
const SPEC_KEYS: PackedStringArray = ["id", "version", "sha256", "name", "base", "chassis",
	"special", "charges", "physics"]


static func spec_of(vehicle_id: String) -> Dictionary:
	var m: PackManifest = VehicleRegistry.pack_manifest(vehicle_id)
	if m == null or m.peer:
		return {}
	var physics: Dictionary = {}
	for field: String in Tuning.config.packs.fields():
		physics[field] = Tuning.config.packs.value("vehicles.%s.%s" % [vehicle_id, field])
	return {"id": m.id, "version": m.version, "name": m.name, "base": m.base, "chassis": m.chassis,
		"special": m.special, "charges": m.charges, "physics": physics,
		"sha256": PackInstaller.installed_sha256(VehicleRegistry.pack_dir(vehicle_id))}


static func parse(raw: Variant) -> PackManifest:
	if not raw is Dictionary:
		return null
	var spec: Dictionary = raw
	if JSON.stringify(spec).to_utf8_buffer().size() > MAX_SPEC_BYTES or not spec.has_all(SPEC_KEYS):
		return null
	if not _sha_valid(spec["sha256"]):
		return null
	var data: Dictionary = spec.duplicate(true)
	data["format"] = PackManifest.FORMAT
	data["model"] = "model.glb"  # required by the manifest format; a transient pack has no model
	var m: PackManifest = PackManifest.new()
	if not m.parse(JSON.stringify(data, "", true, true)).is_empty():
		return null
	m.peer = true
	return m


static func register(raw: Variant) -> String:
	var m: PackManifest = parse(raw)
	if m == null or not Tuning.config.packs.register(m.vehicle_id(), m.physics).is_empty():
		return ""
	VehicleRegistry.register_pack(m, null, "")
	return m.vehicle_id()


static func sim_hash(vehicle_id: String) -> String:
	var m: PackManifest = VehicleRegistry.pack_manifest(vehicle_id)
	if m == null:
		return ""
	var lines: PackedStringArray = PackedStringArray([m.id, m.base, m.chassis, m.special, str(m.charges)])
	for field: String in Tuning.config.packs.fields():
		lines.append("%s=%s" % [field, TuningSchema.format_value(
			Tuning.config.packs.value("vehicles.%s.%s" % [vehicle_id, field]))])
	return "\n".join(lines).sha256_text()


## `""` = the sender installed the pack before the game stored checksums.
static func _sha_valid(value: Variant) -> bool:
	if not value is String:
		return false
	var sha: String = value
	return sha.is_empty() or (sha.length() == LibraryCatalog.SHA256_HEX_CHARS and sha.is_valid_hex_number())
