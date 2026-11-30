## Windowed smoke (T-006b): `COPY FOR AI` on desktop puts valid Markdown on the OS clipboard and
## writes the `.md` + a non-empty `.png` screenshot (the headless tiers cannot check either).
extends TestCase

const TEST_DIR: String = "user://smoke_bug_reports"
const FRAMES: int = 5


func test_copy_for_ai_clipboard_and_files() -> void:
	var overlay: CanvasLayer = get_node("/root/DebugOverlay")
	overlay.set("report_dir_override", TEST_DIR)
	overlay.call("toggle")
	await await_process_frames(FRAMES)
	var saved_clipboard: String = DisplayServer.clipboard_get()
	var result: Dictionary = overlay.call("export_report")
	var clip: String = DisplayServer.clipboard_get()
	DisplayServer.clipboard_set(saved_clipboard)
	overlay.call("toggle")
	overlay.set("report_dir_override", "")
	assert_true(clip.begins_with("### Car Wars Diagnostic Report\n"), "clipboard holds the snippet")
	assert_eq(clip, result["markdown"], "clipboard == report")
	assert_true(FileAccess.file_exists(result["md_path"]), ".md written")
	var png: String = result["png_path"]
	assert_true(png != "" and FileAccess.file_exists(png), ".png screenshot written")
	if png != "":
		var image: Image = Image.load_from_file(png)
		assert_true(image != null and image.get_width() > 0, "screenshot loads")
	for f: String in DirAccess.get_files_at(TEST_DIR):
		DirAccess.remove_absolute(TEST_DIR + "/" + f)
	DirAccess.remove_absolute(TEST_DIR)
