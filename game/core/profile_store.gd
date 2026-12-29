## Local player profile & stats store (`user://profile.json`, T-019, specs/game-design.md §1).
## Atomic write via temp file + rename, `schema_version` + `migrate()`, corrupted-file recovery.
## Single source of truth: tilt preset, tilt on/off & debug gestures live only in `TuningConfig`
## (`controls.gyro_max_tilt_deg`, `controls.tilt_enabled`, `controls.debug_gestures`).
## Pure `RefCounted` — zero scene-tree dependencies.
class_name ProfileStore
extends RefCounted

const DEFAULT_PATH: String = "user://profile.json"
const SCHEMA_VERSION: int = 1
const MAX_NICKNAME_LEN: int = 16
const DEFAULT_NICKNAME: String = "Driver"
const DEFAULT_CAR: String = "crusher"

const QUALITY_PRESETS: Array = ["auto", "high", "low"]
const LANGUAGES: Array = ["auto", "en", "pl"]
const TILT_PRESETS: Array = ["tight", "normal", "wide"]
const TILT_DEGREES: Dictionary = {"tight": 25.0, "normal": 35.0, "wide": 45.0}

var path: String = DEFAULT_PATH
var schema_version: int = SCHEMA_VERSION
var nickname: String = DEFAULT_NICKNAME
var preferred_car: String = DEFAULT_CAR
var audio_sfx: bool = true
var audio_music: bool = true
var haptics_enabled: bool = true
var debug_overlay: bool = false
var quality_preset: String = "auto"
## T-068: single graphics options changed on top of the preset (`GraphicsOptions`); empty = plain preset.
var graphics: Dictionary = {}
var language: String = "auto"
var wins: int = 0
var losses: int = 0
## T-054 Mission Mode: best stars per mission id (0..3) and the adaptive math level (1..4).
var mission_stars: Dictionary = {}
var learn_level: int = 1
## T-063 Solo tournament: the run in progress and the best finished one.
var tournament: TournamentProgress = TournamentProgress.new()
var recovered_from_corruption: bool = false
var last_error: String = ""


func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path


static func load_default() -> ProfileStore:
	var store: ProfileStore = ProfileStore.new(DEFAULT_PATH)
	store.load_from_disk()
	return store


func reset_defaults() -> void:
	schema_version = SCHEMA_VERSION
	nickname = DEFAULT_NICKNAME
	preferred_car = DEFAULT_CAR
	audio_sfx = true
	audio_music = true
	haptics_enabled = true
	debug_overlay = false
	quality_preset = "auto"
	graphics = {}
	language = "auto"
	wins = 0
	losses = 0
	mission_stars = {}
	learn_level = 1
	tournament = TournamentProgress.new()


func load_from_disk() -> bool:
	recovered_from_corruption = false
	last_error = ""
	reset_defaults()
	if not FileAccess.file_exists(path):
		return false
	var raw_text: String = FileAccess.get_file_as_string(path)
	if raw_text.strip_edges().is_empty():
		recovered_from_corruption = true
		last_error = "empty profile file"
		return false
	var parser: JSON = JSON.new()
	if parser.parse(raw_text) != OK or not (parser.data is Dictionary):
		recovered_from_corruption = true
		last_error = "corrupted profile JSON"
		return false
	var migrated: Dictionary = migrate(parser.data as Dictionary)
	from_dict(migrated)
	return true


func save() -> bool:
	last_error = ""
	var dir_path: String = path.get_base_dir()
	if not dir_path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path))
	var tmp_path: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		last_error = "cannot open temp profile for write"
		return false
	f.store_string(JSON.stringify(to_dict(), "\t") + "\n")
	f.flush()
	f.close()
	var err: Error = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(tmp_path), ProjectSettings.globalize_path(path))
	if err != OK:
		last_error = "atomic rename failed (%d)" % err
		return false
	return true


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"nickname": sanitize_nickname(nickname),
		"preferred_car": preferred_car if not preferred_car.is_empty() else DEFAULT_CAR,
		"audio_sfx": audio_sfx,
		"audio_music": audio_music,
		"haptics_enabled": haptics_enabled,
		"debug_overlay": debug_overlay,
		"quality_preset": quality_preset if quality_preset in QUALITY_PRESETS else "auto",
		"graphics": GraphicsOptions.sanitize(graphics),
		"language": language if language in LANGUAGES else "auto",
		"wins": maxi(0, wins),
		"losses": maxi(0, losses),
		"mission_stars": mission_stars.duplicate(),
		"learn_level": clampi(learn_level, 1, 4),
		"tournament": tournament.to_dict(),
	}


func from_dict(d: Dictionary) -> void:
	schema_version = int(d.get("schema_version", SCHEMA_VERSION))
	nickname = sanitize_nickname(str(d.get("nickname", DEFAULT_NICKNAME)))
	var car_v: String = str(d.get("preferred_car", DEFAULT_CAR)).strip_edges()
	preferred_car = car_v if not car_v.is_empty() else DEFAULT_CAR
	audio_sfx = bool(d.get("audio_sfx", true))
	audio_music = bool(d.get("audio_music", true))
	haptics_enabled = bool(d.get("haptics_enabled", true))
	debug_overlay = bool(d.get("debug_overlay", false))
	var q: String = str(d.get("quality_preset", "auto")).to_lower()
	quality_preset = q if q in QUALITY_PRESETS else "auto"
	graphics = {}
	var clean_gfx: Dictionary = GraphicsOptions.sanitize(d.get("graphics"))
	for gk: String in clean_gfx:
		set_graphics(gk, clean_gfx[gk])
	var lang: String = str(d.get("language", "auto")).to_lower()
	language = lang if lang in LANGUAGES else "auto"
	wins = maxi(0, int(d.get("wins", 0)))
	losses = maxi(0, int(d.get("losses", 0)))
	mission_stars = {}
	var ms: Variant = d.get("mission_stars", {})
	if ms is Dictionary:
		for k: Variant in ms:
			mission_stars[str(k)] = clampi(int(ms[k]), 0, 3)
	learn_level = clampi(int(d.get("learn_level", 1)), 1, 4)
	tournament = TournamentProgress.new()
	var run: Variant = d.get("tournament", {})
	if run is Dictionary:
		tournament.from_dict(run as Dictionary)


func record_match(won: bool) -> void:
	if won:
		wins += 1
	else:
		losses += 1


func apply_locale() -> String:
	var target: String = language
	if target == "auto":
		var env_loc: String = OS.get_environment("CARWARS_LOCALE").strip_edges().to_lower()
		var os_lang: String = env_loc if not env_loc.is_empty() else OS.get_locale_language().to_lower()
		target = "pl" if os_lang.begins_with("pl") else "en"
	elif target != "pl":
		target = "en"
	TranslationServer.set_locale(target)
	return target


static func sanitize_nickname(raw: String) -> String:
	var clean: String = raw.strip_edges()
	if clean.is_empty():
		return DEFAULT_NICKNAME
	if clean.length() > MAX_NICKNAME_LEN:
		clean = clean.substr(0, MAX_NICKNAME_LEN)
	return clean


## Upgrades older profile dictionaries to `SCHEMA_VERSION` without dropping stats.
static func migrate(raw: Dictionary) -> Dictionary:
	var out: Dictionary = raw.duplicate(true)
	var ver: int = int(out.get("schema_version", 0))
	if ver < 1:
		if out.has("player_name") and not out.has("nickname"):
			out["nickname"] = out["player_name"]
		if out.has("vehicle") and not out.has("preferred_car"):
			out["preferred_car"] = out["vehicle"]
		if out.has("quality") and not out.has("quality_preset"):
			out["quality_preset"] = out["quality"]
		if out.has("lang") and not out.has("language"):
			out["language"] = out["lang"]
		# Strip legacy duplicates of local tuning keys (single source of truth is TuningConfig).
		out.erase("tilt_preset")
		out.erase("tilt_enabled")
		out.erase("debug_gestures")
		out["schema_version"] = 1
	return out


## Single-source-of-truth helpers bridging Settings UI to local `TuningConfig` keys.
static func tilt_preset_of(tuning: TuningConfig) -> String:
	if tuning == null:
		return "normal"
	var deg: float = tuning.get_float("controls.gyro_max_tilt_deg")
	if deg <= 29.0:
		return "tight"
	if deg >= 41.0:
		return "wide"
	return "normal"


static func apply_tilt_preset(tuning: TuningConfig, preset: String) -> void:
	if tuning == null:
		return
	var key: String = preset if TILT_DEGREES.has(preset) else "normal"
	tuning.set_value("controls.gyro_max_tilt_deg", float(TILT_DEGREES[key]))


## The options in force: the preset with the player's own changes on top.
func graphics_values() -> Dictionary:
	return GraphicsOptions.resolve(quality_preset, graphics)


## Changes one option; unknown keys are ignored, values are sanitized, and a value equal to the
## preset's is not stored as a change.
func set_graphics(key: String, value: Variant) -> void:
	var clean: Dictionary = GraphicsOptions.sanitize({key: value})
	if not clean.has(key):
		return
	graphics.erase(key)
	var base: Variant = graphics_values()[key]
	if not GraphicsOptions.values_equal(key, base, clean[key]):
		graphics[key] = clean[key]


## Applies the graphics options (T-038, T-068): sun shadows, glow and particle counts through local
## `vfx.*` keys, render scale and edge smoothing on `root`. `set_flags` = false at boot so that a
## `TUNE` override of the `vfx.*` keys is kept while the player is on a plain Auto / High.
func apply_quality(tuning: TuningConfig, root: Viewport, set_flags: bool,
		flag_setter: Callable = Callable()) -> void:
	var own: bool = quality_preset == "low" or not graphics.is_empty()
	GraphicsOptions.apply(graphics_values(), tuning, root, set_flags or own, flag_setter)


static func apply_tilt_enabled(tuning: TuningConfig, on: bool) -> void:
	if tuning != null:
		tuning.set_value("controls.tilt_enabled", on)


static func apply_debug_gestures(tuning: TuningConfig, on: bool) -> void:
	if tuning != null:
		tuning.set_value("controls.debug_gestures", on)
