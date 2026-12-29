## Audio asset catalogue for `AudioDirector`: ElevenLabs-generated per-car engines, weapons,
## Specials, realistic body impacts, suspension landings, water splash, guardrails, explosions,
## pickups and 1970s funk-rock arena music (`tools/assets/sfx/generate_elevenlabs.py`).
## Public (static): `engine_for(vehicle_id)` (a vehicle pack sounds like its base car), `weapon_for(weapon_id)`, `special_for(ref_id)`,
## `load_stream(path, loop)`, `set_sfx_enabled(on)` (Settings switch: mutes the SFX bus), plus path constants.
class_name AudioCatalog
extends RefCounted

## Every sound player except the music sits on this bus (`default_bus_layout.tres`).
const SFX_BUS: StringName = &"SFX"
const SFX_DIR: String = "res://assets/generated/sfx/"
const MUSIC_TRACKS: PackedStringArray = [
	SFX_DIR + "music_arena.mp3",
	SFX_DIR + "music_arena_1.mp3",
	SFX_DIR + "music_arena_2.mp3",
	SFX_DIR + "music_arena_3.mp3",
]
const BOOST_IGNITE: String = SFX_DIR + "boost_ignite.mp3"
const KO_BOOM: String = SFX_DIR + "ko_boom.mp3"
const PICKUP_CRATE: String = SFX_DIR + "pickup_crate.mp3"
const GUARDRAIL_BREAK: String = SFX_DIR + "guardrail_break.mp3"
const WATER_SPLASH: String = SFX_DIR + "water_splash.mp3"
const SPC_COMPACTOR: String = SFX_DIR + "spc_compactor.mp3"
const SPC_COMPACTOR_CRUSH: String = SFX_DIR + "spc_compactor_crush.mp3"
const INCOMING_ALARM: String = SFX_DIR + "incoming_alarm.mp3"
const UI_DENIED: String = SFX_DIR + "ui_denied.mp3"
const COUNTDOWN_BEEP: String = SFX_DIR + "countdown_beep.mp3"
const COUNTDOWN_GO: String = SFX_DIR + "countdown_go.mp3"

const IMPACT_LIGHT: PackedStringArray = [
	SFX_DIR + "impact_light_0.mp3",
	SFX_DIR + "impact_light_1.mp3",
]
const IMPACT_HEAVY: PackedStringArray = [
	SFX_DIR + "impact_heavy_0.mp3",
	SFX_DIR + "impact_heavy_1.mp3",
]
## Own shots that hit (T-067): bright metal ticks (CC0 Kenney), clear over the gun on a phone speaker.
const HIT_TICKS: PackedStringArray = [
	"res://assets/kenney_impact-sounds/impactMetal_light_000.ogg",
	"res://assets/kenney_impact-sounds/impactMetal_light_001.ogg",
	"res://assets/kenney_impact-sounds/impactMetal_light_002.ogg",
	"res://assets/kenney_impact-sounds/impactMetal_light_003.ogg",
	"res://assets/kenney_impact-sounds/impactMetal_light_004.ogg",
]
## `KO_BOOM` is nearly all bass, which a phone speaker cannot play: a crack and torn metal on top.
const KO_LAYERS: Dictionary = {
	SFX_DIR + "explosion_0.mp3": 1.0,
	SFX_DIR + "impact_heavy_1.mp3": 0.0,
}
const SUSPENSION: PackedStringArray = [
	SFX_DIR + "suspension_land_0.mp3",
	SFX_DIR + "suspension_land_1.mp3",
]
const GARAGE_DROP: PackedStringArray = [
	SFX_DIR + "garage_drop_0.mp3",
	SFX_DIR + "garage_drop_1.mp3",
]
const GARAGE_DROPS: Dictionary = {
	"prototype": SFX_DIR + "garage_drop_0.mp3",
	"crusher": SFX_DIR + "garage_drop_crusher.mp3",
	"interceptor": SFX_DIR + "garage_drop_interceptor.mp3",
	"bruiser": SFX_DIR + "garage_drop_1.mp3",
	"viper": SFX_DIR + "garage_drop_viper.mp3",
}
const EXPLOSIONS: PackedStringArray = [
	SFX_DIR + "explosion_0.mp3",
	SFX_DIR + "explosion_1.mp3",
]

const ENGINES: Dictionary = {
	"prototype": SFX_DIR + "engine_prototype.wav",
	"crusher": SFX_DIR + "engine_crusher.wav",
	"interceptor": SFX_DIR + "engine_interceptor.wav",
	"bruiser": SFX_DIR + "engine_bruiser.wav",
	"viper": SFX_DIR + "engine_viper.wav",
}
const WEAPONS: Dictionary = {
	WeaponRegistry.MACHINE_GUN: SFX_DIR + "wpn_machine_gun.mp3",
	WeaponRegistry.AUTOCANNON: SFX_DIR + "wpn_autocannon.mp3",
	WeaponRegistry.SKY_MORTAR: SFX_DIR + "wpn_sky_mortar.mp3",
	WeaponRegistry.HOMING_MISSILE: SFX_DIR + "wpn_homing_missile.mp3",
	WeaponRegistry.ROCKET_SALVO: SFX_DIR + "wpn_rocket_salvo.mp3",
	WeaponRegistry.MINE: SFX_DIR + "wpn_mine_drop.mp3",
}
const SPECIALS: Dictionary = {
	"spc:compactor": SFX_DIR + "spc_compactor.mp3",
	"spc:twin_plasma": SFX_DIR + "spc_twin_plasma.mp3",
	"spc:bass_quake": SFX_DIR + "spc_bass_quake.mp3",
	"spc:swarm_storm": SFX_DIR + "spc_swarm_storm.mp3",
	"spc:star_cannon": SFX_DIR + "spc_star_cannon.mp3",
}


static func engine_for(vehicle_id: String) -> String:
	return str(ENGINES.get(VehicleRegistry.base_id(vehicle_id), ENGINES["prototype"]))


static func garage_drop_for(vehicle_id: String) -> String:
	return str(GARAGE_DROPS.get(VehicleRegistry.base_id(vehicle_id), GARAGE_DROPS["prototype"]))


static func weapon_for(weapon_id: int) -> String:
	return str(WEAPONS.get(weapon_id, ""))


static func special_for(special_ref: String) -> String:
	return str(SPECIALS.get(special_ref, ""))


## Maps stateless sim events to `{path, db, pitch}` for `AudioDirector._play_oneshot` (empty = none).
static func event_oneshot(kind: StringName, data: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	match kind:
		&"weapon_fired":
			var wid: int = int(data.get("weapon_id", 0))
			var db: float = -3.0 if wid in [WeaponRegistry.MACHINE_GUN, WeaponRegistry.AUTOCANNON] else -2.0
			return {"path": weapon_for(wid), "db": db, "pitch": rng.randf_range(0.96, 1.04)}
		&"special_fired":
			return {"path": special_for(str(data.get("special", ""))), "db": 1.5, "pitch": 1.0}
		&"compactor_grab":
			var ph: String = str(data.get("phase", ""))
			if ph == "crush":
				return {"path": SPC_COMPACTOR_CRUSH, "db": 1.5, "pitch": 1.0}
			if ph == "grab" or ph == "whiff":
				return {"path": SPC_COMPACTOR, "db": 1.0, "pitch": 1.0}
		&"pickup_collected":
			return {"path": PICKUP_CRATE, "db": -3.0, "pitch": rng.randf_range(0.96, 1.05)}
		&"prop_destroyed":
			var pkind: String = str(data.get("kind", ""))
			if pkind == "guardrail":
				return {"path": GUARDRAIL_BREAK, "db": -1.0, "pitch": rng.randf_range(0.92, 1.08)}
			if pkind == "gas_station":
				return {"path": KO_BOOM, "db": 4.0, "pitch": rng.randf_range(0.72, 0.8)}  # on top of the burst explosions
			if pkind == "lamp_post":
				return {"path": GUARDRAIL_BREAK, "db": -3.0, "pitch": rng.randf_range(0.7, 0.82)}
			if pkind == "hay_bale":
				return {"path": IMPACT_LIGHT[0], "db": -5.0, "pitch": rng.randf_range(1.25, 1.42)}
	return {}


static func set_sfx_enabled(on: bool) -> void:
	var idx: int = AudioServer.get_bus_index(SFX_BUS)
	if idx >= 0:
		AudioServer.set_bus_mute(idx, not on)


static func load_stream(path: String, loop: bool = false) -> AudioStream:
	if path.is_empty():
		return null
	var stream: AudioStream = load(path) as AudioStream
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop
	elif stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		if loop:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))
		else:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream
