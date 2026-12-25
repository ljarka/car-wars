## Handshake validation and `match_start` payload builder for `MatchSession` (T-022): keeps
## `match_session.gd` cleanly below the 300-line cap.
## Public (static): `validate_hello(msg) -> String`, `encode_hello_bytes(player_name)`,
## `build_match_start(arena_id, host_car, guest_car, packs, mode) -> Dictionary` (Host),
## `accept_match_start(msg, packs) -> String` (Guest: checks + applies the session tuning).
class_name SessionHandshake
extends RefCounted


static func encode_hello_bytes(player_name: String) -> PackedByteArray:
	var app: String = str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	if app == "":
		app = "0.0.0"
	return NetCodecReliable.encode_hello(app, player_name,
			Tuning.config.sim_schema_hash(), Tuning.config.sim_defaults_hash())


## Empty string = compatible; non-empty = `reject` reason code.
static func validate_hello(msg: Dictionary) -> String:
	if int(msg["protocol_version"]) != NetCodecReliable.PROTOCOL_VERSION:
		return "incompatible_protocol"
	if str(msg["sim_schema_hash"]) != Tuning.config.sim_schema_hash():
		return "incompatible_tuning_schema"
	if str(msg["sim_defaults_hash"]) != Tuning.config.sim_defaults_hash():
		return "incompatible_tuning_defaults"
	return ""


static func build_match_start(arena_id: String, host_car: String, guest_car: String,
		packs: LobbyPackSync, mode: LobbyMode = null) -> Dictionary:
	var mid: String = NetCodecReliable.random_match_id()
	var diff: Dictionary = Tuning.config.host_sim_diff()
	var seed_val: int = randi()
	var cfg_hash: String = Tuning.config.sim_config_hash()
	var msg: Dictionary = {
		"match_id": mid, "arena": arena_id, "host_car": host_car, "guest_car": guest_car,
		"seed": seed_val, "tuning_diff": diff, "sim_config_hash": cfg_hash,
	}
	var bots: PackedStringArray = mode.bot_cars(host_car, guest_car, seed_val) if mode != null \
			else PackedStringArray()
	if not bots.is_empty():
		msg["bots"] = Array(bots)
	return {
		"msg": msg,
		"bytes": NetCodecReliable.encode_match_start(
				mid, arena_id, host_car, guest_car, seed_val, diff, cfg_hash, packs.hashes(msg, true), bots),
	}


## Empty string = accepted, session tuning active; non-empty = `reject` reason code.
static func accept_match_start(msg: Dictionary, packs: LobbyPackSync) -> String:
	if not packs.matches(msg, false):
		return "incompatible_vehicle_pack"
	if msg.has("bots") and not LobbyMode.valid_bots(msg["bots"]):
		return "incompatible_protocol"
	var problems: PackedStringArray = Tuning.begin_session(msg["tuning_diff"] as Dictionary)
	if not problems.is_empty() or Tuning.config.sim_config_hash() != str(msg["sim_config_hash"]):
		Tuning.end_session()
		return "incompatible_session_tuning"
	return ""
