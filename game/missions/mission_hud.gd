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
const TITLE_PX: int = 56
const STARS_PX: int = 72

var _root: Control = null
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
var _task_text: String = ""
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
	_root.add_child(_controls)
	_arrow = EdgeArrow.new()
	_root.add_child(_arrow)
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.offset_left = -560.0
	bar.offset_right = 560.0
	bar.offset_top = 16.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	bar.add_child(row)
	_task = _label(TEXT_PX)
	_task.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_task)
	_counter = _label(TEXT_PX)
	_counter.modulate = Color(1.0, 0.85, 0.3)
	row.add_child(_counter)
	_done_btn = _button("MISSION_DONE", done_pressed)
	_done_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_done_btn.offset_left = -300.0
	_done_btn.offset_right = -40.0
	_done_btn.offset_top = -170.0
	_done_btn.offset_bottom = -70.0
	_root.add_child(_done_btn)
	_build_card()
	_show_bar(false)


func _exit_tree() -> void:
	_root = null


func bind(host: Node) -> void:
	var controller: PlayerInputController = host.get("controller") as PlayerInputController
	_controls.bind(controller, func() -> BoostMeter:
		return host.call("boost_meter", 0) if is_instance_valid(host) else null)
	_cam = (host.get("camera") as ChaseCamera).camera
	_car = host.call("get_car", 0) as Node3D


## The arrow points at `node` (null = no arrow).
func set_target(node: Node3D) -> void:
	_arrow.set_targets(_cam, _car, node)
	_arrow.visible = node != null


func card_open() -> bool:
	return _card.visible


func show_intro(index: int, total: int, text: String) -> void:
	_task_text = "%d/%d · %s" % [index + 1, total, text]
	_card.visible = false
	_show_bar(true)
	_task.modulate = Color.WHITE
	_task.text = _task_text


func show_running(goal: MissionGoal) -> void:
	_card.visible = false
	_show_bar(true)
	_task.modulate = Color.WHITE
	_task.text = _task_text
	_done_btn.visible = goal != null and goal.needs_done_button()
	update_progress(goal)


func update_progress(goal: MissionGoal) -> void:
	var knock: bool = goal != null and goal.kind == "knock_count"
	_counter.visible = knock
	if knock:
		_counter.text = tr("MISSION_COUNT") % goal.count


func show_result(info: Dictionary) -> void:
	_card.visible = false
	_show_bar(true)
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
	if str(info.get("kind", "")) == "knock_count":
		what = tr("MISSION_KNOCK_WRONG") % [eq, int(info.get("count", 0))]
	elif int(info.get("picked", -1)) >= 0:
		what = tr("MISSION_PICK_WRONG") % [eq, int(info.get("picked", -1))]
	_task.modulate = Color(1.0, 0.72, 0.35)
	_task.text = "%s %s" % [tr("MISSION_ALMOST"), what]


func show_summary(stars: int, max_stars: int) -> void:
	_show_bar(false)
	_open_card(tr("MISSION_ALL_DONE"), tr("MISSION_STARS") % [stars, max_stars], "★".repeat(stars),
			"MISSION_BACK", back_pressed, "", Signal())


func _star_text(n: int, of: int) -> String:
	return "★".repeat(n) + "☆".repeat(maxi(0, of - n))


func _show_bar(on: bool) -> void:
	(_task.get_parent().get_parent() as Control).visible = on
	_done_btn.visible = on and _done_btn.visible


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
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.offset_left = -520.0
	_card.offset_right = 520.0
	# Lower half: the gate / circles (green = right, red = picked) stay visible above the card.
	_card.offset_top = -30.0
	_card.offset_bottom = 330.0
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
