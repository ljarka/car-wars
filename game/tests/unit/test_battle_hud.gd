## Unit tests for `BattleHud` and `PauseMenu` (T-017b):
## HP + delayed drain, weapon card + ammo + Special charge pips, round pips, `INCOMING!` warning
## from snapshot `MISSILE_LOCKED_WARNING` and mortar `weapon_fired`, countdown + KO banner,
## Special rect reaching `TouchZones`, Pause menu signals, and EN+PL translation keys.
extends TestCase

const HUD_SCENE: String = "res://ui/hud/battle_hud.tscn"
const PAUSE_SCENE: String = "res://ui/pause_menu.tscn"
const REQUIRED_KEYS: PackedStringArray = [
	"HUD_P1", "HUD_P2", "HUD_EMPTY", "HUD_SPECIAL", "HUD_INCOMING", "HUD_GO", "HUD_KO",
	"HUD_SUDDEN_DEATH", "HUD_ROUND_WIN", "HUD_ROUND_LOSS", "HUD_ROUND_DRAW",
	"HUD_VICTORY", "HUD_DEFEAT", "PAUSE_QUIT", "PAUSE_CONTROLS", "CONTROLS_TITLE", "CONTROLS_BACK",
]

var _hud: BattleHud = null
var _pause: PauseMenu = null
var _ctrl: PlayerInputController = null
var _auth: Node = null


func after_each() -> void:
	for n: Node in [_hud, _pause, _ctrl, _auth]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_hud = null
	_pause = null
	_ctrl = null
	_auth = null
	TranslationServer.set_locale("en")
	Authority.reset()


func test_hud_reflects_hp_loadout_pips_warnings_and_banners() -> void:
	_auth = (load("res://sim/authority.gd") as GDScript).new() as Node
	add_child(_auth)
	_hud = (load(HUD_SCENE) as PackedScene).instantiate() as BattleHud
	add_child(_hud)
	_hud.bind_combat(null, 0, _auth)
	await await_process_frames(1)
	# HP + delayed drain.
	_hud.apply_hp(0, 100, 100)
	_hud.apply_hp(0, 40, 100)
	var hp_bar: ProgressBar = _hud.top_bar.get_node("P1/BarWrap/Hp") as ProgressBar
	var drain_bar: ProgressBar = _hud.top_bar.get_node("P1/BarWrap/Drain") as ProgressBar
	assert_near(hp_bar.value, 40.0, 0.1, "HP bar drops immediately")
	assert_true(drain_bar.value > 40.0, "drain bar trails behind")
	# TopBar spans the full viewport so Timer is centered with P1 left and P2 right.
	var vw: float = _hud.get_viewport().get_visible_rect().size.x
	assert_near(_hud.top_bar.size.x, vw, 1.0, "TopBar fills viewport width")
	var p1_rect: Rect2 = (_hud.top_bar.get_node("P1") as Control).get_global_rect()
	var p2_rect: Rect2 = (_hud.top_bar.get_node("P2") as Control).get_global_rect()
	var t_rect: Rect2 = (_hud.top_bar.get_node("Timer") as Control).get_global_rect()
	assert_near(t_rect.get_center().x, vw * 0.5, 2.0, "Timer centered horizontally")
	assert_true(p1_rect.position.x > 0.0 and p1_rect.end.x < vw * 0.5, "P1 HP bar on left of center")
	assert_true(p2_rect.position.x > vw * 0.5 and p2_rect.end.x < vw, "P2 HP bar on right of center")
	# Loadout + Special charge pips.
	_hud.apply_loadout(0, WeaponRegistry.SKY_MORTAR, 3, 1, 2)
	assert_true((_hud.get_node("Root/Card/Box/Text") as Label).text.ends_with("· 3"), "ammo shown")
	assert_eq((_hud.get_node("Root/Special/Box/Charges") as Label).text, "● ○", "1 of 2 special pips")
	_hud.apply_loadout(0, WeaponRegistry.NONE, 0, 0, 2)
	assert_eq((_hud.get_node("Root/Card/Box/Text") as Label).text, tr("HUD_EMPTY"), "EMPTY shown")
	# Round pips.
	_hud.set_score(1, 0, 2)
	assert_eq((_hud.top_bar.get_node("Pips") as Label).text, "● ○  ·  ○ ○", "round pips updated")
	# Incoming warning from replicated snapshot flag.
	var snap := SnapshotState.new()
	snap.set_flag(0, SnapshotState.Flag.MISSILE_LOCKED_WARNING, true)
	_auth.call("apply_snapshot", snap, snap)
	assert_true((_hud.top_bar.get_node("Incoming") as Control).visible, "INCOMING shown from missile flag")
	snap.set_flag(0, SnapshotState.Flag.MISSILE_LOCKED_WARNING, false)
	_auth.call("apply_snapshot", snap, snap)
	assert_false((_hud.top_bar.get_node("Incoming") as Control).visible, "INCOMING clears when flag clears")
	# Incoming warning from opponent Sky Mortar `weapon_fired` event.
	_auth.call("emit", &"weapon_fired", {
		"player_slot": 1, "weapon_id": WeaponRegistry.SKY_MORTAR,
		"origin": Vector3.ZERO, "dir": Vector3.FORWARD, "target_pos": Vector3.ZERO, "proj_id": 9,
	})
	assert_true((_hud.top_bar.get_node("Incoming") as Control).visible, "INCOMING shown on opponent mortar")
	# Countdown + KO banner.
	_hud.show_countdown(3)
	assert_eq((_hud.top_bar.get_node("Banner/Label") as Label).text, "3", "countdown 3")
	_hud.show_countdown(0)
	assert_eq((_hud.top_bar.get_node("Banner/Label") as Label).text, tr("HUD_GO"), "countdown GO!")
	_auth.call("emit", &"hit_confirmed", {"target": 1, "dmg": 50, "hp_after": 0, "pos": Vector3.ZERO, "source": "test"})
	assert_eq((_hud.top_bar.get_node("Banner/Label") as Label).text, tr("HUD_KO"), "KO banner on lethal hit")


func test_special_rect_feeds_touch_zones() -> void:
	_ctrl = PlayerInputController.new()
	add_child(_ctrl)
	_hud = (load(HUD_SCENE) as PackedScene).instantiate() as BattleHud
	add_child(_hud)
	_hud.set("_controller", _ctrl)
	await await_process_frames(2)
	var sp_rect: Rect2 = (_hud.get_node("Root/Special") as Control).get_global_rect()
	assert_true(_ctrl.zones.special_rect.size.x > 10.0, "special_rect populated")
	assert_near(_ctrl.zones.special_rect.position.x, sp_rect.position.x, 1.0, "special_rect matches node")


func test_pause_menu_and_translations_en_pl() -> void:
	_pause = (load(PAUSE_SCENE) as PackedScene).instantiate() as PauseMenu
	add_child(_pause)
	assert_false(_pause.is_panel_open(), "panel starts closed")
	_pause.show_panel(true)
	assert_true(_pause.is_panel_open(), "panel opens")
	var got: Dictionary = {"resume": false, "quit": false}
	_pause.resume_requested.connect(func() -> void: got["resume"] = true)
	_pause.quit_requested.connect(func() -> void: got["quit"] = true)
	(_pause.get_node("Root/Backdrop/Panel/Box/ResumeBtn") as Button).pressed.emit()
	(_pause.get_node("Root/Backdrop/Panel/Box/QuitBtn") as Button).pressed.emit()
	assert_true(got["resume"], "resume signal emitted")
	assert_true(got["quit"], "quit signal emitted")
	# Controls submenu: tilt toggle + re-center gated on tilt, back returns to the main page.
	var tilt_before: bool = Tuning.get_bool("controls.tilt_enabled")
	(_pause.get_node("Root/Backdrop/Panel/Box/ControlsBtn") as Button).pressed.emit()
	assert_true((_pause.get_node("Root/Backdrop/Panel/ControlsPage") as Control).visible,
		"controls page opens")
	assert_false((_pause.get_node("Root/Backdrop/Panel/Box") as Control).visible, "main page hidden")
	var recenter: Button = _pause.get_node("Root/Backdrop/Panel/ControlsPage/RecenterBtn")
	assert_eq(recenter.disabled, not tilt_before, "re-center enabled only while tilt is on")
	_pause.recenter_requested.connect(func() -> void: got["recenter"] = true)
	if not recenter.disabled:
		recenter.pressed.emit()
		assert_true(got.get("recenter", false), "re-center signal forwarded")
	(_pause.get_node("Root/Backdrop/Panel/ControlsPage/BackBtn") as Button).pressed.emit()
	assert_true((_pause.get_node("Root/Backdrop/Panel/Box") as Control).visible,
		"back returns to the main page")
	_pause.show_panel(false)
	_pause.show_panel(true)
	assert_true((_pause.get_node("Root/Backdrop/Panel/Box") as Control).visible,
		"re-opening starts on the main page")
	Tuning.set_value("controls.tilt_enabled", tilt_before)
	for loc: String in ["en", "pl"]:
		TranslationServer.set_locale(loc)
		for key: String in REQUIRED_KEYS:
			var val: String = tr(key)
			assert_true(val != key and not val.is_empty(), "%s translated in %s" % [key, loc])
