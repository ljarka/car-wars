## T-023 Shared Lobby setup page: Host / Find-Host 1-tap actions (lazy Nearby permission gate,
## T-024 will add location/Bluetooth hooks), the deduped discovered-host list (`NetHostList`),
## Join-by-IP (emulator hint `10.0.2.2`) and the empty-list fallback after
## `net.host_list_empty_after_s` (guidance + Retry / Help, specs/networking.md §6).
## Public: signals `host_requested`, `scan_requested`, `join_entry_requested(entry)`,
## `join_ip_requested(ip)`, `back_requested`; `set_status(text)`, `update_hosts(hosts)`,
## `set_scanning(on)`.
class_name LobbyJoinPanel
extends PanelContainer

signal host_requested()
signal scan_requested()
signal join_entry_requested(entry: Dictionary)
signal join_ip_requested(ip: String)
signal back_requested()

var _status: Label = null
var _hosts_list: NetHostList = null
var _oem_hints: LobbyOemHints = null
var _guidance: VBoxContainer = null
var _empty_label: Label = null
var _help_label: Label = null
var _ip_edit: LineEdit = null
var _gate: NetPermissionGate = NetPermissionGate.new()
var _scanning: bool = false
var _scan_start_ms: float = 0.0
var _host_count: int = 0
var _guidance_shown: bool = false
var _had_failure: bool = false
var _last_nearby_error: String = ""


## The gate is added here (not in `_ready`) so it is freed with the panel even outside the tree.
func _init() -> void:
	add_child(_gate)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var card := StyleBoxFlat.new()
	card.bg_color = Color(0.11, 0.07, 0.05, 0.94)
	card.border_color = Color(0.95, 0.45, 0.1, 1)
	card.set_border_width_all(4)
	card.set_corner_radius_all(18)
	card.set_content_margin_all(30.0)
	add_theme_stylebox_override("panel", card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var title := Label.new()
	title.text = tr("LOBBY_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1, 0.72, 0.2))
	box.add_child(title)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 24)
	box.add_child(_status)
	_oem_hints = LobbyOemHints.new()
	box.add_child(_oem_hints)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 14)
	box.add_child(actions)
	var host_btn := _big_button(tr("LOBBY_HOST"))
	host_btn.pressed.connect(func() -> void: _request("host"))
	actions.add_child(host_btn)
	var scan_btn := _big_button(tr("LOBBY_SCAN"))
	scan_btn.pressed.connect(func() -> void: _request("scan"))
	actions.add_child(scan_btn)
	_hosts_list = NetHostList.new()
	_hosts_list.custom_minimum_size = Vector2(0, 170)
	_hosts_list.join_requested.connect(func(e: Dictionary) -> void: join_entry_requested.emit(e))
	box.add_child(_hosts_list)
	_guidance = VBoxContainer.new()
	_guidance.visible = false
	_guidance.add_theme_constant_override("separation", 8)
	box.add_child(_guidance)
	_empty_label = Label.new()
	_empty_label.text = tr("LOBBY_EMPTY_TITLE")
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_label.add_theme_font_size_override("font_size", 22)
	_guidance.add_child(_empty_label)
	_help_label = Label.new()
	_help_label.text = tr("LOBBY_EMPTY_HELP")
	_help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_label.add_theme_font_size_override("font_size", 20)
	_help_label.visible = false
	_guidance.add_child(_help_label)
	var guide_row := HBoxContainer.new()
	guide_row.alignment = BoxContainer.ALIGNMENT_CENTER
	guide_row.add_theme_constant_override("separation", 12)
	_guidance.add_child(guide_row)
	var retry_btn := _big_button(tr("LOBBY_RETRY"))
	retry_btn.pressed.connect(func() -> void: scan_requested.emit())
	guide_row.add_child(retry_btn)
	var help_btn := _big_button(tr("LOBBY_HELP"))
	help_btn.pressed.connect(func() -> void: _help_label.visible = not _help_label.visible)
	guide_row.add_child(help_btn)
	var manual := HBoxContainer.new()
	manual.add_theme_constant_override("separation", 10)
	box.add_child(manual)
	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = tr("LOBBY_IP_HINT")
	_ip_edit.custom_minimum_size = Vector2(0, 56)
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ip_edit.add_theme_font_size_override("font_size", 24)
	_ip_edit.text = NetLink.load_last_ip()
	manual.add_child(_ip_edit)
	var join_btn := _big_button(tr("NET_JOIN_IP_BTN"))
	join_btn.custom_minimum_size = Vector2(180, 56)
	join_btn.pressed.connect(_manual_join)
	manual.add_child(join_btn)
	var back_btn := _big_button(tr("SETTINGS_BACK"))
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	box.add_child(back_btn)
	_gate.run.connect(_emit_action)
	_gate.status.connect(_on_gate_status)
	if AndroidBridge != null and not AndroidBridge.app_resumed.is_connected(_refresh_oem_hints):
		AndroidBridge.app_resumed.connect(_refresh_oem_hints)
	_refresh_oem_hints()


func _exit_tree() -> void:
	if AndroidBridge != null and AndroidBridge.app_resumed.is_connected(_refresh_oem_hints):
		AndroidBridge.app_resumed.disconnect(_refresh_oem_hints)


func _big_button(text: String) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 68)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 28)
	return btn


func set_status(text: String) -> void:
	if _status != null:
		_status.text = text


func update_hosts(hosts: Array[Dictionary]) -> void:
	_host_count = hosts.size()
	if _hosts_list != null:
		_hosts_list.rebuild(hosts)
	if _host_count > 0:
		_guidance_shown = false
		if _guidance != null:
			_guidance.visible = false


func set_scanning(on: bool) -> void:
	_scanning = on
	_scan_start_ms = RealClock.now_ms()
	_guidance_shown = false
	if _guidance != null:
		_guidance.visible = false


func report_failure(nearby_error: String = "") -> void:
	_had_failure = true
	if nearby_error != "":
		_last_nearby_error = nearby_error
	_refresh_oem_hints()


func clear_failure() -> void:
	_had_failure = false
	_last_nearby_error = ""
	_refresh_oem_hints()


func _process(_delta: float) -> void:
	if not _scanning or _guidance_shown or _host_count > 0 or _guidance == null:
		return
	if RealClock.now_ms() - _scan_start_ms >= Tuning.get_float("net.host_list_empty_after_s") * 1000.0:
		_guidance_shown = true
		if _empty_label != null:
			_empty_label.text = tr("LOBBY_EMPTY_AFTER_FAIL") if _had_failure else tr("LOBBY_EMPTY_TITLE")
		_guidance.visible = true


func _on_gate_status(key: String) -> void:
	set_status(tr(key))
	if key == "NET_PERM_DENIED_LAN_ONLY":
		_had_failure = true
	_refresh_oem_hints()


func _refresh_oem_hints() -> void:
	if _oem_hints != null:
		_oem_hints.refresh_from_bridge(_last_nearby_error)


func _request(action: String) -> void:
	_gate.request(action)


func _emit_action(action: String) -> void:
	if action == "host":
		host_requested.emit()
	else:
		scan_requested.emit()


func _manual_join() -> void:
	var ip: String = _ip_edit.text.strip_edges()
	if ip == "":
		set_status(tr("NET_ERR_EMPTY_IP"))
		return
	NetLink.save_last_ip(ip)
	join_ip_requested.emit(ip)