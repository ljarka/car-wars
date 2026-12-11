## `ui:debug_overlay` — autoload `DebugOverlay` (docs/debug-protocol.md, ADR 0007): toggleable `DBG`
## panel (`F3`, or a 3-finger tap while `controls.debug_gestures` is on) with FPS, screen/arena
## IDs, net placeholder, tilt/rotation/alignment, throttle, the last 12 `FlightLog` events,
## category chips, the `TUNE` pill (opens `TuningPanel`) and **`COPY FOR AI`**: Markdown snippet to
## the clipboard + `report_<YYYYMMDD_HHMMSS>.md/.png` in the bug-report dir (newest 20 pairs).
## Public: `REF_ID`, `toggle()`, `handle_input(event)`, `attach_input(controller)`,
## `extra_snapshot` (Callable `() -> Dictionary` merged into the report: arena, round, players…),
## `category`, `build_markdown() -> String`, `export_report() -> Dictionary`, `report_dir()`,
## `report_dir_override` (tests).
extends CanvasLayer

const REF_ID: String = "ui:debug_overlay"
const REPORT_KEEP: int = 20
const EVENTS_SHOWN: int = 12
const TAP_FINGERS: int = 3
const REPORT_PREFIX: String = "report_"
const DESKTOP_REPORT_DIR: String = "user://bug_reports"
const ANDROID_REPORT_SUBDIR: String = "/bug_reports"
## Canonical category names written into reports (not translated) -> chip label key.
const CATEGORIES: Dictionary = {
	"Physics/Controls": "DBG_CAT_PHYSICS", "Weapon/Special": "DBG_CAT_WEAPON",
	"Camera/SlowMo": "DBG_CAT_CAMERA", "Network/2P": "DBG_CAT_NETWORK", "UI/Visual": "DBG_CAT_VISUAL",
}
const MS_PER_S: float = 1000.0
## Minimum distance (canvas px) between the panel and the screen / safe-area edge.
const EDGE_PADDING: int = 24

var extra_snapshot: Callable = Callable()
var category: String = "Physics/Controls"
var report_dir_override: String = ""

var _controller: Node = null
var _touches: Dictionary = {}

@onready var _safe: MarginContainer = $Safe
@onready var _info: Label = $Safe/Panel/Box/Info
@onready var _events: Label = $Safe/Panel/Box/Events
@onready var _status: Label = $Safe/Panel/Box/Status
@onready var _chips: HFlowContainer = $Safe/Panel/Box/Chips
@onready var _title: Label = $Safe/Panel/Box/Header/Title
@onready var _tune: Button = $Safe/Panel/Box/Header/Tune
@onready var _close: Button = $Safe/Panel/Box/Header/Close
@onready var _events_title: Label = $Safe/Panel/Box/EventsTitle
@onready var _copy: Button = $Safe/Panel/Box/Copy
@onready var _timer: Timer = $Refresh


func _ready() -> void:
	_title.text = tr("DBG_TITLE")
	_tune.text = tr("DBG_TUNE")
	_events_title.text = tr("DBG_EVENTS") % EVENTS_SHOWN
	_copy.text = tr("DBG_COPY_FOR_AI")
	_copy.pressed.connect(func() -> void: export_report())
	_close.pressed.connect(toggle)
	_tune.disabled = false
	_tune.pressed.connect(func() -> void: TuningPanel.toggle())
	var names: Array = CATEGORIES.keys()
	for i: int in names.size():
		var chip: Button = _chips.get_child(i)
		var canonical: String = names[i]
		chip.text = tr(CATEGORIES[canonical])
		chip.toggled.connect(func(on: bool) -> void: _on_chip(on, canonical))
	_timer.timeout.connect(_refresh)
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _input(event: InputEvent) -> void:
	handle_input(event)


## F3 / `toggle_debug` toggles; a 3-finger tap toggles while `controls.debug_gestures` is on.
func handle_input(event: InputEvent) -> void:
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if not touch.pressed:
			_touches.erase(touch.index)
			return
		_touches[touch.index] = true
		if _touches.size() == TAP_FINGERS and Tuning.get_bool("controls.debug_gestures"):
			toggle()
		return
	if not event.is_echo() and event.is_action_pressed(&"toggle_debug"):
		toggle()


func toggle() -> void:
	visible = not visible
	if visible:
		_status.text = ""
		_refresh()


## Reads tilt/throttle from a `PlayerInputController` and logs its gestures to `FlightLog`.
func attach_input(controller: Node) -> void:
	_controller = controller
	FlightLog.attach_input(controller)


func report_dir() -> String:
	if report_dir_override != "":
		return report_dir_override
	if AndroidBridge.is_available():
		return AndroidBridge.external_files_dir() + ANDROID_REPORT_SUBDIR
	return DESKTOP_REPORT_DIR


func build_markdown() -> String:
	var md: String = FlightLog.recorder.format_markdown_report(category, _snapshot())
	var crash: String = _latest_crash()
	if crash != "":
		md += "\n\n## Last hard crash (previous session)\n\n" + crash
	return md


## Newest `crash_*.txt` written by the Android plugin's uncaught-exception handler before the
## process died (empty when there was none): a hard crash survives into the next COPY FOR AI.
func _latest_crash() -> String:
	var dir: String = report_dir()
	var da: DirAccess = DirAccess.open(dir)
	if da == null:
		return ""
	var newest: String = ""
	for f: String in da.get_files():
		if f.begins_with("crash_") and f.ends_with(".txt") and f > newest:
			newest = f
	if newest == "":
		return ""
	return FileAccess.get_file_as_string(dir.path_join(newest))


## Copies the snippet and writes `.md` (+ `.png` when a renderer exists). Returns
## `{markdown, md_path, png_path}` (`png_path` empty without a screenshot).
func export_report() -> Dictionary:
	var markdown: String = build_markdown()
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(markdown)
	var dir: String = report_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var base: String = _unique_base(dir)
	var result: Dictionary = {"markdown": markdown, "md_path": base + ".md", "png_path": ""}
	var file: FileAccess = FileAccess.open(base + ".md", FileAccess.WRITE)
	if file == null:
		push_error("DebugOverlay: cannot write %s.md" % base)
		return result
	file.store_string(markdown)
	file.close()
	if DisplayServer.get_name() != "headless":
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and not image.is_empty() and image.save_png(base + ".png") == OK:
			result["png_path"] = base + ".png"
	_rotate(dir)
	_status.text = tr("DBG_COPIED") % base.get_file()
	return result


func _snapshot() -> Dictionary:
	var fps: float = Engine.get_frames_per_second()
	var snap: Dictionary = {
		"version": _version(),
		"commit": "dev", "package": _package(),
		"device": "%s (%s %s)" % [OS.get_model_name(), OS.get_name(), OS.get_version()],
		"fps": "%.1f" % fps, "frame_ms": "%.1f" % (MS_PER_S / fps if fps > 0.0 else 0.0),
		"screen": _screen_id(), "arena": "n/a", "round": "n/a",
		"time_scale": "%.2f" % Engine.time_scale, "time_scale_reason": "n/a",
		"mode": "SOLO" if Authority.is_authority else "2P (GUEST)", "rtt": "n/a", "bandwidth": "n/a",
		"sim_schema_hash": Tuning.config.sim_schema_hash(),
		"sim_defaults_hash": Tuning.config.sim_defaults_hash(),
		"tuning_diff_keys": Tuning.config.overrides().size(), "input": _input_line(), "players": [],
		"render": _render_line(),
	}
	if extra_snapshot.is_valid():
		snap.merge(extra_snapshot.call(), true)
	return snap


func _version() -> String:
	var v: String = str(ProjectSettings.get_setting("application/config/version", ""))
	return v if v != "" else "dev"


func _input_line() -> String:
	var rotation: int = AndroidBridge.display_rotation()
	if _controller == null or not is_instance_valid(_controller):
		return "`controller=none` `rotation=%d`" % rotation
	var gyro: GyroProcessor = _controller.get("gyro")
	var g: Vector3 = gyro.raw_gravity
	var input: PlayerInput = _controller.call("current_input")
	return ("`gravity_raw=(%.2f, %.2f, %.2f)` `rotation=%d` `screen_aligned=%s` `tilt=%+.1f°` " +
		"`zero=%+.1f°` `steer=%+.2f` `throttle=%+.2f` `boost=%d`") % [g.x, g.y, g.z, rotation,
		str(gyro.screen_aligned), gyro.filtered_roll_deg, gyro.neutral_deg, gyro.steer,
		input.throttle, input.boost_counter]


func _screen_id() -> String:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return "ui:none"
	var ref: Variant = scene.get("REF_ID")
	if ref is String:
		return ref
	return "ui:" + scene.scene_file_path.get_file().get_basename()


func _package() -> String:
	var found: RegExMatch = RegEx.create_from_string("/Android/data/([^/]+)/").search(
		AndroidBridge.external_files_dir())
	return found.get_string(1) if found != null else "desktop"


func _unique_base(dir: String) -> String:
	var t: Dictionary = Time.get_datetime_dict_from_system()
	var stamp: String = "%04d%02d%02d_%02d%02d%02d" % [t["year"], t["month"], t["day"], t["hour"],
		t["minute"], t["second"]]
	var stem: String = REPORT_PREFIX + stamp
	# Continue after the highest suffix used in this second (rotation may have deleted the
	# lower ones; reusing them would sort the new report first and rotate it away).
	var highest: int = 0
	for f: String in DirAccess.get_files_at(dir):
		if f == stem + ".md":
			highest = maxi(highest, 1)
		elif f.begins_with(stem + "_") and f.ends_with(".md"):
			highest = maxi(highest, f.trim_prefix(stem + "_").get_basename().to_int())
	if highest == 0:
		return "%s/%s" % [dir, stem]
	return "%s/%s_%02d" % [dir, stem, highest + 1]


## Keeps the newest `REPORT_KEEP` reports (names sort chronologically); deletes older pairs.
func _rotate(dir: String) -> void:
	var reports: PackedStringArray = PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if f.begins_with(REPORT_PREFIX) and f.ends_with(".md"):
			reports.append(f)
	reports.sort()
	for i: int in maxi(reports.size() - REPORT_KEEP, 0):
		var stem: String = dir + "/" + reports[i].get_basename()
		DirAccess.remove_absolute(stem + ".md")
		if FileAccess.file_exists(stem + ".png"):
			DirAccess.remove_absolute(stem + ".png")


func _on_chip(on: bool, canonical: String) -> void:
	if on:
		category = canonical


func _refresh() -> void:
	if not visible:
		return
	var snap: Dictionary = _snapshot()
	_info.text = "FPS %s (%s ms) · %s / %s · %s · RTT %s\n%s\n%s" % [snap["fps"], snap["frame_ms"],
		snap["screen"], snap["arena"], snap["mode"], snap["rtt"], snap["render"],
		str(snap["input"]).replace("`", "")]
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in FlightLog.recorder.entries(EVENTS_SHOWN):
		lines.append(FlightLog.recorder.format_line(entry))
	_events.text = "\n".join(lines) if not lines.is_empty() else tr("DBG_NO_EVENTS")


## Renderer load for performance checks on phones (T-038): draw calls (+ shadow pass),
## primitives, objects in view, measured GPU / CPU render time, physics time and video memory.
func _render_line() -> String:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var vis: int = RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
	return "draw %d+%d sh · prims %dk · objs %d · gpu %.1f · rcpu %.1f · phys %.1f ms · vram %d MB" % [
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,
			RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.viewport_get_render_info(vp, vis, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		RenderingServer.viewport_get_measured_render_time_cpu(vp),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)]


func _apply_safe_area() -> void:
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.screen_get_size()
	var view: Vector2 = get_viewport().get_visible_rect().size
	if safe.size.x <= 0 or screen.x <= 0:
		return
	var k: Vector2 = view / Vector2(screen)
	_safe.add_theme_constant_override("margin_left", EDGE_PADDING + int(safe.position.x * k.x))
	_safe.add_theme_constant_override("margin_top", EDGE_PADDING + int(safe.position.y * k.y))
	_safe.add_theme_constant_override("margin_right", EDGE_PADDING + int((screen.x - safe.end.x) * k.x))
	_safe.add_theme_constant_override("margin_bottom", EDGE_PADDING + int((screen.y - safe.end.y) * k.y))
