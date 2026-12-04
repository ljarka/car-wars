## Unit tests for the shared `ControlsSubmenu` (owner request 2026-12-04): the tilt/stick toggle
## writes `controls.tilt_enabled` live, Re-center is enabled ONLY while tilt is on, back / re-center
## emit intents, and an external tuning change refreshes the page.
extends TestCase

const SUBMENU_SCENE: String = "res://ui/controls_submenu.tscn"

var _menu: ControlsSubmenu = null
var _tilt_before: bool = true


func before_each() -> void:
	_tilt_before = Tuning.get_bool("controls.tilt_enabled")
	_menu = (load(SUBMENU_SCENE) as PackedScene).instantiate() as ControlsSubmenu
	add_child(_menu)


func after_each() -> void:
	Tuning.set_value("controls.tilt_enabled", _tilt_before)
	Tuning.save_now()
	if _menu != null and is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null


func test_recenter_disabled_exactly_when_tilt_off() -> void:
	var recenter: Button = _menu.get_node("RecenterBtn")
	Tuning.set_value("controls.tilt_enabled", false)
	assert_true(recenter.disabled, "re-center disabled with tilt off")
	Tuning.set_value("controls.tilt_enabled", true)
	assert_false(recenter.disabled, "re-center enabled with tilt on")


func test_steer_toggle_writes_tuning_and_emits() -> void:
	var seen: Array[bool] = []
	_menu.tilt_toggled.connect(func(on: bool) -> void: seen.append(on))
	var steer: Button = _menu.get_node("SteerBtn")
	steer.pressed.emit()
	assert_eq(Tuning.get_bool("controls.tilt_enabled"), not _tilt_before, "toggle written to Tuning")
	assert_eq(seen.size(), 1, "tilt_toggled emitted once")
	assert_eq(seen[0], not _tilt_before, "tilt_toggled carries the new state")
	assert_true((_menu.get_node("RecenterBtn") as Button).disabled == _tilt_before,
		"re-center gating follows the new state")
	steer.pressed.emit()
	assert_eq(Tuning.get_bool("controls.tilt_enabled"), _tilt_before, "second press toggles back")


func test_recenter_and_back_emit_intents() -> void:
	Tuning.set_value("controls.tilt_enabled", true)
	var got: Dictionary = {"recenter": false, "back": false}
	_menu.recenter_requested.connect(func() -> void: got["recenter"] = true)
	_menu.back_requested.connect(func() -> void: got["back"] = true)
	(_menu.get_node("RecenterBtn") as Button).pressed.emit()
	(_menu.get_node("BackBtn") as Button).pressed.emit()
	assert_true(got["recenter"], "re-center intent emitted")
	assert_true(got["back"], "back intent emitted")


func test_labels_follow_locale_and_state() -> void:
	Tuning.set_value("controls.tilt_enabled", true)
	TranslationServer.set_locale("pl")
	_menu.refresh()
	assert_eq((_menu.get_node("Title") as Label).text, "Zmiana sterowania", "PL title")
	assert_true((_menu.get_node("SteerBtn") as Button).text.contains("Żyroskop"), "PL tilt label")
	Tuning.set_value("controls.tilt_enabled", false)
	assert_true((_menu.get_node("SteerBtn") as Button).text.contains("Drążek"),
		"external tuning change refreshes the label")
	TranslationServer.set_locale("en")
