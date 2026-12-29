## Model textures stay compressed on the phone (T-066). Godot extracts a model's textures with
## `compress/mode=0` (8 times the GPU memory of ETC2); its editor switches them only when they are
## first drawn there, which never happens in a headless import. New model: set mode 2, re-import.
extends TestCase

const ROOT: String = "res://assets"
const VRAM_COMPRESSED: int = 2


func test_model_textures_are_vram_compressed() -> void:
	var checked: int = 0
	for path: String in _import_files(ROOT):
		var cfg: ConfigFile = ConfigFile.new()
		assert_eq(cfg.load(path), OK, path)
		# Only textures that Godot extracted from a model carry the generator's checksum.
		if not cfg.has_section_key("remap", "generator_parameters"):
			continue
		if not bool(cfg.get_value("params", "mipmaps/generate", false)):
			continue
		checked += 1
		assert_eq(int(cfg.get_value("params", "compress/mode", 0)), VRAM_COMPRESSED, path)
		var meta: Dictionary = cfg.get_value("remap", "metadata", {})
		assert_true(bool(meta.get("vram_texture", false)), path + " vram_texture")
		assert_true(cfg.has_section_key("remap", "path.etc2"), path + " path.etc2")
	assert_true(checked > 60, "found the model textures")


func _import_files(dir: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".import"):
			found.append(dir.path_join(file))
	for sub: String in DirAccess.get_directories_at(dir):
		found.append_array(_import_files(dir.path_join(sub)))
	return found
