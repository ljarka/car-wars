## OEM UX hint banner & structured 2P diagnostics helper for `WirelessLobby` / `LobbyJoinPanel`
## (specs/networking.md §5.1, §6, T-024). Pure `classify_hint` + `classify_error` allow desktop
## unit tests to cover every Android OEM edge case without a device.
## Public: `classify_hint(avail, perms_ok, bt_on, loc_on, last_err)`, `classify_error(reason)`,
## `refresh_from_bridge(last_err)`, `build_debug_snapshot(link, net_battle, is_host)`.
class_name LobbyOemHints
extends VBoxContainer

const ACTION_NONE: String = ""
const ACTION_SETTINGS: String = "settings"
const ACTION_BLUETOOTH: String = "bluetooth"
const ACTION_LOCATION: String = "location"

var _label: Label = null
var _btn: Button = null
var _action: String = ACTION_NONE


func _ready() -> void:
	visible = false
	add_theme_constant_override("separation", 8)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.25))
	add_child(_label)
	_btn = Button.new()
	_btn.custom_minimum_size = Vector2(0, 52)
	_btn.add_theme_font_size_override("font_size", 22)
	_btn.pressed.connect(_on_action_pressed)
	add_child(_btn)


## Pure OEM hint selector: returns `{"text_key": String, "action": String}`.
static func classify_hint(avail: String, perms_ok: bool, bt_on: bool, loc_on: bool,
		last_err: String = "") -> Dictionary:
	var err_cat: String = classify_error(last_err)
	if avail == "update_required" or err_cat == "play_services_update":
		return {"text_key": "LOBBY_OEM_GMS_UPDATE", "action": ACTION_NONE}
	if avail == "disabled" or err_cat == "nearby_disabled":
		return {"text_key": "LOBBY_OEM_NEARBY_DISABLED", "action": ACTION_SETTINGS}
	if not perms_ok:
		return {"text_key": "LOBBY_OEM_PERMS_DENIED", "action": ACTION_SETTINGS}
	if not bt_on:
		return {"text_key": "LOBBY_OEM_BT_OFF", "action": ACTION_BLUETOOTH}
	if not loc_on:
		return {"text_key": "LOBBY_OEM_LOC_OFF", "action": ACTION_LOCATION}
	return {"text_key": "", "action": ACTION_NONE}


static func classify_error(reason: String) -> String:
	var lower: String = reason.to_lower()
	if lower.begins_with("play_services_update") or lower.contains("service_version"):
		return "play_services_update"
	if lower.begins_with("nearby_disabled") or lower.contains("bluetooth") or lower.contains("disabled"):
		return "nearby_disabled"
	if lower.begins_with("already_active"):
		return "already_active"
	return ""


func apply_hint(hint: Dictionary) -> void:
	var key: String = str(hint.get("text_key", ""))
	_action = str(hint.get("action", ACTION_NONE))
	if key == "":
		visible = false
		return
	visible = true
	if _label != null:
		_label.text = tr(key)
	if _btn != null:
		_btn.visible = _action != ACTION_NONE
		if _action == ACTION_BLUETOOTH:
			_btn.text = tr("LOBBY_BTN_ENABLE_BT")
		elif _action == ACTION_LOCATION:
			_btn.text = tr("LOBBY_BTN_ENABLE_LOC")
		elif _action == ACTION_SETTINGS:
			_btn.text = tr("LOBBY_BTN_OPEN_SETTINGS")


func refresh_from_bridge(last_err: String = "") -> void:
	if AndroidBridge == null or not AndroidBridge.is_available():
		if last_err == "":
			visible = false
			return
		apply_hint(classify_hint("ok", true, true, true, last_err))
		return
	var hint: Dictionary = classify_hint(
		AndroidBridge.nearby_availability(),
		AndroidBridge.has_wireless_permissions(),
		AndroidBridge.is_bluetooth_enabled(),
		AndroidBridge.is_location_enabled(),
		last_err,
	)
	apply_hint(hint)


func _on_action_pressed() -> void:
	if AndroidBridge == null or not AndroidBridge.is_available():
		return
	if _action == ACTION_BLUETOOTH:
		AndroidBridge.request_enable_bluetooth()
	elif _action == ACTION_LOCATION:
		AndroidBridge.open_location_settings()
	elif _action == ACTION_SETTINGS:
		AndroidBridge.open_app_settings()


## Builds structured 2P diagnostics merged into `DebugOverlay.extra_snapshot` (`COPY FOR AI`).
static func build_debug_snapshot(link: NetLink, net_battle: NetBattle, is_host: bool) -> Dictionary:
	var ld: Dictionary = link.diagnostics() if link != null else {}
	var deg: LinkDegradation = net_battle.active_degradation() if net_battle != null else null
	var dd: Dictionary = deg.diagnostics() if deg != null else {}
	var stale: int = net_battle.stale_packet_drops() if net_battle != null else 0
	var rtt_str: String = "n/a"
	if net_battle != null and net_battle.guest_session != null:
		rtt_str = "%.1f ms (p95 %.1f ms)" % [net_battle.guest_session.rtt_ms, float(dd.get("rtt_p95_ms", 0.0))]
	var diag_line: String = "`transport=%s` `stage=%d/%d` `degrade=%d` `recover=%d` `drops=%.1f%%` `bp_drops=%d` `stale=%d` `reconnects=%d` `fsm_err=%d`" % [
		str(ld.get("transport", "none")),
		int(dd.get("stage", 0)), int(dd.get("max_stage", 0)),
		int(dd.get("degrade_count", 0)), int(dd.get("recover_count", 0)),
		float(dd.get("drop_pct", 0.0)), int(ld.get("backpressure_drops", 0)),
		stale, int(ld.get("reconnect_attempts", 0)), int(ld.get("fsm_invalid_transitions", 0)),
	]
	return {
		"mode": "2P (%s)" % ("HOST" if is_host else "GUEST"),
		"rtt": rtt_str,
		"bandwidth": str(ld.get("bandwidth_quality", 0)),
		"net_diag": diag_line,
	}


static func lobby_status_key(ms: MatchSession, _is_host: bool) -> String:
	if ms == null:
		return "LOBBY_WAIT_PEER"
	if not ms.lobby_complete:
		return "NET_HELLO_WAIT"
	if ms.optimizing or ms.peer_optimizing:
		return "LOBBY_OPTIMIZING"
	return "LOBBY_WAIT_PICK"  # the panel only shows once the local pick is confirmed (READY)


static func reject_reason_key(reason: String) -> String:
	if reason == "incompatible_session_tuning":
		return "LOBBY_REJECT_SESSION"
	if reason == "incompatible_vehicle_pack":
		return "LOBBY_REJECT_PACK"
	if reason == "lobby_full":
		return "NET_REJECT_FULL"
	return "LOBBY_REJECT_UPDATE"


static func log_net(event: String, data: Dictionary) -> void:
	if FlightLog != null:
		FlightLog.note(FlightRecorder.Category.NET, "%s %s" % [event, JSON.stringify(data)])
