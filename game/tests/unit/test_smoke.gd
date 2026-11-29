## Smoke test: project settings that ADR 0002/0006/0013 rely on are in effect.
extends TestCase


func test_physics_settings() -> void:
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics", "engine")
	assert_eq(Engine.physics_ticks_per_second, 60, "ticks")
	assert_true(ProjectSettings.get_setting("physics/common/physics_interpolation") as bool,
			"physics interpolation")


func test_collision_layer_names() -> void:
	var names: PackedStringArray = PackedStringArray(["world", "vehicles", "props", "pickups",
			"projectiles", "debris", "hazards", "barriers"])
	for i: int in names.size():
		var key: String = "layer_names/3d_physics/layer_%d" % (i + 1)
		assert_eq(ProjectSettings.get_setting(key), names[i], key)


func test_strict_typing_is_error() -> void:
	assert_eq(ProjectSettings.get_setting("debug/gdscript/warnings/untyped_declaration"), 2,
			"untyped_declaration")


func test_translations_loaded() -> void:
	TranslationServer.set_locale("pl")
	assert_eq(tr("BOOT_SUBTITLE"), "Silnik uruchomiony", "pl")
	TranslationServer.set_locale("en")
	assert_eq(tr("BOOT_SUBTITLE"), "Engine bootstrap OK", "en")
