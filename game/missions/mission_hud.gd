## Mission Mode HUD (T-054): big readable text for an 8-year-old. A top bar with the task and the
## live counter, a DONE button (knock missions), a centre card (intro: task + GO; result: BRAVO /
## ALMOST + the right equation + stars + TRY AGAIN / NEXT; summary: total stars + MENU),
## `DriveControls` and an `EdgeArrow` to the goal. Presentation only; buttons emit signals.
## Public: signals `go_pressed`, `done_pressed`, `retry_pressed`, `next_pressed`, `back_pressed`;
## `bind(host)`, `set_target(node)`, `show_intro(index, total, text)`, `show_running(goal)`,
## `update_progress(goal)`, `show_result(info)`, `show_summary(stars, max_stars)`, `card_open()`.
class_name MissionHud
extends CanvasLayer

signal go_pressed
signal done_pressed
signal retry_pressed
signal next_pressed
signal back_pressed

const THEME_PATH: String = "res://ui/theme/carwars_theme.tres"
const TEXT_PX: int = 38
const PILL_PX: int = 28
const TITLE_PX: int = 56
const STARS_PX: int = 72
const AUTO_HIDE_S: float = 5.0

var _root: Control = null
var _bar: PanelContainer = null
var _pill: Button = null
var _task: Label = null
var _counter: Label = null
var _done_btn: Button = null
var _card: PanelContainer = null
var _title: Label = null
var _body: Label = null
var _stars: Label = null
var _primary: Button = null
var _secondary: Button = null
var _controls: DriveControls = null
var _arrow: EdgeArrow = null
var _minimap: MissionMinimap = null
var _task_text: String = ""
var _pill_prefix: String = ""
var _count_suffix: String = ""
var _bar_active: bool = false
var _bar_expanded: bool = false
var _bar_timer: float = 0.0
var _cam: Camera3D = null
var _car: Node3D = null
var _primary_signal: Signal


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = load(THEME_PATH) as Theme
	add_child(_root)
	_controls = DriveControls.new()
	_arrow = EdgeArrow.new()
	_minimap = MissionMinimap.new()
	for ch: Node in [_controls, _arrow, _minimap]:
		_root.add_child(ch)
	_bar = PanelContainer.new()
	_place(_bar, Control.PRESET_CENTER_TOP, -560.0, 16.0, 560.0, 0.0)
	_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_bar.gui_input.connect(_on_bar_input)
	_root.add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(row)
	_task = _label(TEXT_PX)
	_task.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_counter = _label(TEXT_PX)
	_counter.modulate = Color(1.0, 0.85, 0.3)
	row.add_child(_task)
	row.add_child(_counter)
	_pill = Button.new()
	_place(_pill, Control.PRESET_CENTER_TOP, -140.0, 12.0, 140.0, 66.0)
	_pill.focus_mode = Control.FOCUS_NONE
	_pill.add_theme_font_size_override("font_size", PILL_PX)
	_pill.pressed.connect(toggle_bar)
	_root.add_child(_pill)
	_done_btn = _button("MISSION_DONE", done_pressed)
	_place(_done_btn, Control.PRESET_CENTER_RIGHT, -300.0, -170.0, -40.0, -70.0)
	_root.add_child(_done_btn)
	_build_card()
	_show_bar(false)


func _process(delta: float) -> void:
	if _bar_active and _bar_expanded and _bar_timer > 0.0:
		_bar_timer -= delta
		if _bar_timer <= 0.0:
			_set_bar_expanded(false)


func _exit_tree() -> void:
	_root = null


func bind(host: Node) -> void:
	var controller: PlayerInputController = host.get("controller") as PlayerInputController
	_controls.bind(controller, func() -> BoostMeter:
		return host.call("boost_meter", 0) if is_instance_valid(host) else null)
	_cam = (host.get("camera") as ChaseCamera).camera
	_car = host.call("get_car", 0) as Node3D
	var arena_node: Node = host.get("arena") as Node
	var layout: Dictionary = arena_node.get("layout") as Dictionary if arena_node != null and arena_node.get("layout") is Dictionary else {}
	_minimap.setup(layout, _car)


## The arrow and minimap point at `node` (null = no target).
func set_target(node: Node3D, zones: Array[Vector3] = []) -> void:
	_arrow.set_targets(_cam, _car, node)
	_arrow.visible = node != null
	if _minimap != null:
		_minimap.set_target_pos(node.global_position if node != null else Vector3.ZERO, node != null, zones)


func card_open() -> bool:
	return _card.visible


func show_intro(index: int, total: int, text: String) -> void:
	_pill_prefix = "%d/%d" % [index + 1, total]
	_count_suffix = ""
	_card.visible = false
	set_task_text(text)


func show_running(goal: MissionGoal) -> void:
	_card.visible = false
	_show_bar(true, true, AUTO_HIDE_S)
	_task.modulate = Color.WHITE
	_task.text = _task_text
	_done_btn.visible = goal != null and goal.needs_done_button()
	update_progress(goal)


func set_task_text(text: String) -> void:
	_task_text = "%s · %s" % [_pill_prefix, text]
	_task.modulate = Color.WHITE
	_task.text = _task_text
	_show_bar(true, true, AUTO_HIDE_S)


func update_progress(goal: MissionGoal) -> void:
	var kind: String = goal.kind if goal != null else ""
	_counter.visible = kind == "knock_count" or kind == "fly_rings" or (kind == "paint_shop" and goal.stage >= MissionGoal.STAGE_COLLECT_COINS)
	if kind == "fly_rings":
		_counter.text = "%d / %d" % [goal.count, goal.target()]
		_count_suffix = " · %d/%d" % [goal.count, goal.target()]
	elif kind == "paint_shop" and goal.stage >= MissionGoal.STAGE_COLLECT_COINS:
		_counter.text = "%d / %d zł" % [goal.count, goal.target()]
		_count_suffix = " · %d/%d zł" % [goal.count, goal.target()]
	elif kind == "knock_count":
		_counter.text = tr("MISSION_COUNT") % goal.count
		_count_suffix = " · %d" % goal.count
	else:
		_count_suffix = ""
	if _pill != null:
		_pill.text = "%s%s ▼" % [_pill_prefix if not _pill_prefix.is_empty() else "?", _count_suffix]


func show_result(info: Dictionary) -> void:
	_card.visible = false
	_show_bar(true, true, 0.0)
	_done_btn.visible = false
	_counter.visible = false
	var stars: int = int(info.get("stars", 0))
	var eq: String = str(info.get("equation", ""))
	if bool(info.get("passed", false)):
		var suffix: String = "  " + eq if not eq.is_empty() else ""
		_task.modulate = Color(0.45, 1.0, 0.55)
		_task.text = "%s %s%s" % [tr("MISSION_BRAVO"), _star_text(stars, 3), suffix]
		return
	var what: String = eq
	var rkind: String = str(info.get("kind", ""))
	if rkind == "knock_count":
		what = tr("MISSION_KNOCK_WRONG") % [eq, int(info.get("count", 0))]
	elif rkind == "paint_shop":
		what = "%d zł ≠ %s" % [int(info.get("picked", 0)), eq]
	elif int(info.get("picked", -1)) >= 0:
		what = tr("MISSION_PICK_WRONG") % [eq, int(info.get("picked", -1))]
	_task.modulate = Color(1.0, 0.72, 0.35)
	_task.text = "%s %s" % [tr("MISSION_ALMOST"), what]


func show_summary(stars: int, max_stars: int) -> void:
	_show_bar(false)
	var avg: float = float(stars) / float(maxi(1, max_stars / 3))
	var avg_stars: String = _star_text(clampi(roundi(avg), 0, 3), 3)
	var body: String = "%s  (%.1f / 3.0)" % [tr("MISSION_STARS") % [stars, max_stars], avg]
	_open_card(tr("MISSION_ALL_DONE"), body, avg_stars, "MISSION_BACK", back_pressed, "", Signal())


func toggle_bar() -> void:
	if not _bar_active:
		return
	_set_bar_expanded(not _bar_expanded, AUTO_HIDE_S)


func _on_bar_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
		_set_bar_expanded(false)


func _star_text(n: int, of: int) -> String:
	return "★".repeat(n) + "☆".repeat(maxi(0, of - n))


func _show_bar(on: bool, expanded: bool = true, auto_hide_s: float = 0.0) -> void:
	_bar_active = on
	_done_btn.visible = on and _done_btn.visible
	_set_bar_expanded(on and expanded, auto_hide_s if on else 0.0)


func _set_bar_expanded(expanded: bool, auto_hide_s: float = 0.0) -> void:
	_bar_expanded = expanded
	_bar.visible = _bar_active and expanded
	_pill.visible = _bar_active and not expanded
	_bar_timer = auto_hide_s if expanded else 0.0
	if _pill != null:
		_pill.text = "%s%s ▼" % [_pill_prefix if not _pill_prefix.is_empty() else "?", _count_suffix]


func _open_card(title: String, body: String, stars: String, primary_key: String, primary: Signal,
		secondary_key: String, secondary: Signal) -> void:
	_title.text = title
	_body.text = body
	_body.visible = not body.is_empty()
	_stars.text = stars
	_stars.visible = not stars.is_empty()
	_primary.text = tr(primary_key)
	_primary_signal = primary
	_secondary.visible = not secondary_key.is_empty()
	if _secondary.visible:
		_secondary.text = tr(secondary_key)
		_secondary.set_meta("signal", secondary)
	_card.visible = true


func _build_card() -> void:
	_card = PanelContainer.new()
	_place(_card, Control.PRESET_CENTER, -520.0, -30.0, 520.0, 330.0)
	_root.add_child(_card)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	_card.add_child(box)
	_title = _label(TITLE_PX)
	_body = _label(TEXT_PX)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stars = _label(STARS_PX)
	_stars.modulate = Color(1.0, 0.82, 0.2)
	for l: Label in [_title, _body, _stars]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 30)
	box.add_child(buttons)
	_secondary = _button("MISSION_RETRY", Signal())
	_secondary.pressed.connect(func() -> void: (_secondary.get_meta("signal") as Signal).emit())
	_primary = _button("MISSION_GO", Signal())
	_primary.pressed.connect(func() -> void: _primary_signal.emit())
	buttons.add_child(_secondary)
	buttons.add_child(_primary)
	_card.visible = false


func _place(c: Control, preset: Control.LayoutPreset, l: float, t: float, r: float, b: float) -> void:
	c.set_anchors_and_offsets_preset(preset)
	c.offset_left = l
	c.offset_top = t
	c.offset_right = r
	if b != 0.0:
		c.offset_bottom = b


func _label(px: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.06))
	l.add_theme_constant_override("outline_size", 10)
	return l


func _button(key: String, sig: Signal) -> Button:
	var b := Button.new()
	b.text = tr(key)
	b.custom_minimum_size = Vector2(260.0, 100.0)
	b.add_theme_font_size_override("font_size", TEXT_PX)
	if not sig.is_null():
		b.pressed.connect(func() -> void: sig.emit())
	return b
