## Credits (T-036, ADR 0003 amendment): every CC BY row of `LICENSE-ASSETS.md` is credited on the
## in-game Credits panel, and Settings → Credits opens it; Back closes it before leaving Settings.
extends TestCase

const LICENSES: String = "res://assets/LICENSE-ASSETS.md"
const SETTINGS: String = "res://ui/settings_screen.tscn"


func test_every_cc_by_asset_is_credited() -> void:
	var text: String = FileAccess.get_file_as_string(LICENSES)
	assert_true(not text.is_empty(), "LICENSE-ASSETS.md readable")
	var credits: String = CreditsPanel.credits_text()
	var cc_by_rows: int = 0
	for line: String in text.split("\n"):
		if not line.begins_with("|") or not line.contains("CC BY"):
			continue
		cc_by_rows += 1
		var url_match: RegExMatch = RegEx.create_from_string("https://[^ )|]+").search(line)
		assert_true(url_match != null, "CC BY row has a source URL: " + line)
		if url_match == null:
			continue
		var uid: String = url_match.get_string().rsplit("-", true, 1)[-1]
		assert_true(credits.contains(uid), "credited on the Credits panel: " + url_match.get_string())
	assert_true(cc_by_rows >= 2, "both CC BY packs listed in LICENSE-ASSETS.md")


func test_settings_opens_and_back_closes_credits() -> void:
	var s: SettingsScreen = (load(SETTINGS) as PackedScene).instantiate() as SettingsScreen
	add_child(s)
	await await_process_frames(1)
	var panel: CreditsPanel = s.credits_panel()
	assert_true(panel != null and not panel.visible, "credits hidden at start")
	var left_settings: Array[bool] = [false]
	s.back_requested.connect(func() -> void: left_settings[0] = true)
	s.open_credits()
	assert_true(panel.visible, "credits open")
	assert_true(panel.credits_text().contains("Jagobo"), "Jagobo credited")
	assert_true(panel.credits_text().contains("Elbolillo"), "Elbolillo credited")
	s._on_back()
	assert_true(not panel.visible, "Back closes the credits first")
	assert_true(not left_settings[0], "Back did not leave Settings while credits were open")
	s._on_back()
	assert_true(left_settings[0], "second Back leaves Settings")
	s.queue_free()
