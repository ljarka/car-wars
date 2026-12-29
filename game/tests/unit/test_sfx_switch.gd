## Settings → Sound effects: mutes every sound player except the music, and the saved choice counts.
extends TestCase

const TEST_PROFILE: String = "user://test_sfx_switch.json"
const SOURCE_DIRS: PackedStringArray = [
	"res://sim", "res://ui", "res://arenas", "res://missions", "res://core", "res://vehicles", "res://net",
]


func after_each() -> void:
	AudioCatalog.set_sfx_enabled(true)
	if FileAccess.file_exists(TEST_PROFILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PROFILE))


func _muted() -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioCatalog.SFX_BUS))


func test_switch_mutes_effects_at_once() -> void:
	assert_true(AudioServer.get_bus_index(AudioCatalog.SFX_BUS) > 0, "SFX bus exists")
	var screen: SettingsScreen = (load("res://ui/settings_screen.tscn") as PackedScene).instantiate() as SettingsScreen
	screen.set_profile(ProfileStore.new(TEST_PROFILE))
	add_child(screen)
	screen._toggle_sfx()
	assert_true(_muted(), "off mutes")
	assert_false(AudioServer.is_bus_mute(0), "Master (music) keeps playing")
	screen._toggle_sfx()
	assert_false(_muted(), "on again")
	screen.queue_free()


func test_only_music_stays_off_the_sfx_bus() -> void:
	var ad := AudioDirector.new()
	add_child(ad)
	for p: Node in ad.find_children("*", "", true, false):
		if p is AudioStreamPlayer or p is AudioStreamPlayer3D:
			var want: StringName = &"Master" if p == ad._music else AudioCatalog.SFX_BUS
			assert_eq(StringName(p.get("bus")), want, "bus of %s" % p.get_path())
	ad.queue_free()


## A sound player added later without the bus would ignore the switch.
func test_every_script_with_a_sound_player_uses_the_bus() -> void:
	var made: int = 0
	for dir: String in SOURCE_DIRS:
		made += _scan(dir)
	assert_true(made >= 8, "found the scripts that make sound players")


func _scan(dir: String) -> int:
	var made: int = 0
	for sub: String in DirAccess.get_directories_at(dir):
		made += _scan(dir.path_join(sub))
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() != "gd":
			continue
		var text: String = FileAccess.get_file_as_string(dir.path_join(file))
		if text.contains("AudioStreamPlayer.new()") or text.contains("AudioStreamPlayer3D.new()"):
			made += 1
			assert_true(text.contains("AudioCatalog.SFX_BUS"), "%s puts its sounds on the SFX bus" % file)
	return made
