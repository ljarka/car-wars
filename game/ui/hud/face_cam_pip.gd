## Circular retro-styled Face-Cam PiP widget for the top-left HUD corner (ADR 0020).
## Tap the circle to flip `OPPONENT <-> SELF` (2P starts on the opponent); swipe left/right to
## cycle `SELF -> OPPONENT -> OFF` (Solo: `SELF <-> OFF`).
## Consumes touch only inside its own circle/tab; never blocks driving or firing outside.
## Public: `mode_state`, `bind_controller(controller)`, `set_opponent_available(avail)`,
## `push_opponent_frame(jpeg_bytes)`, `trigger_hit_flash()`.
class_name FaceCamPip
extends Control

const SHADER: Shader = preload("res://ui/hud/face_cam_pip.gdshader")
const SWIPE_MIN_PX: float = 64.0
const COLOR_P1: Color = Color(0.95, 0.45, 0.10, 1.0)
const COLOR_P2: Color = Color(0.10, 0.62, 0.78, 1.0)
const MAX_LEVEL_RAD: float = deg_to_rad(90.0)
const HIT_FLASH_DECAY: float = 3.2

var mode_state: FaceCamMode = FaceCamMode.new()
var _controller: PlayerInputController = null
var _circle: TextureRect = null
var _mat: ShaderMaterial = null
var _badge: PanelContainer = null
var _badge_label: Label = null
var _collapsed_btn: Button = null
var _self_tex: ImageTexture = null
var _opp_tex: ImageTexture = null
var _mock_tex: ImageTexture = null
var _has_self_frame: bool = false
var _has_opp_frame: bool = false
var _opp_roll_deg: float = 0.0
var _opp_last_rx_ms: int = 0
var _hit_flash: float = 0.0
var _time_s: float = 0.0
var _drag_active: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _drag_consumed: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_connect_signals()
	if Tuning != null and not bool(Tuning.get_value("facecam.enabled")):
		mode_state.mode = FaceCamMode.Mode.OFF
	_apply_mode()

func _exit_tree() -> void:
	if AndroidBridge != null:
		AndroidBridge.stop_face_cam()

func bind_controller(controller: PlayerInputController) -> void:
	_controller = controller

func set_opponent_available(available: bool) -> void:
	mode_state.set_opponent_available(available)
	_apply_mode()


func push_opponent_frame(jpeg_bytes: PackedByteArray, roll_deg: float = 0.0) -> void:
	if _decode_into_texture(jpeg_bytes, false):
		_has_opp_frame = true
		_opp_roll_deg = roll_deg
		_opp_last_rx_ms = RealClock.now_ms()
		if mode_state.mode == FaceCamMode.Mode.OPPONENT:
			_refresh_texture()

func trigger_hit_flash() -> void:
	_hit_flash = 1.0

func _process(delta: float) -> void:
	_time_s += delta
	if _mat == null:
		return
	_mat.set_shader_parameter("time_s", _time_s)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * HIT_FLASH_DECAY)
		_mat.set_shader_parameter("hit_flash", _hit_flash)
	if _has_opp_frame and mode_state.mode == FaceCamMode.Mode.OPPONENT \
			and RealClock.now_ms() - _opp_last_rx_ms > 3500:
		_has_opp_frame = false
		_refresh_texture()
	var level_on: bool = bool(Tuning.get_value("facecam.level_horizon")) if Tuning != null else true
	var roll: float = 0.0
	if level_on and mode_state.mode == FaceCamMode.Mode.SELF:
		roll = clampf(deg_to_rad(current_roll_deg()), -MAX_LEVEL_RAD, MAX_LEVEL_RAD)
	elif level_on and mode_state.mode == FaceCamMode.Mode.OPPONENT:
		roll = clampf(deg_to_rad(_opp_roll_deg), -MAX_LEVEL_RAD, MAX_LEVEL_RAD)
	_mat.set_shader_parameter("roll_rad", roll)

func current_roll_deg() -> float:
	if _controller != null and is_instance_valid(_controller) and _controller.gyro != null \
			and _controller.gyro.raw_gravity.length() > 0.1:
		return _controller.gyro.filtered_roll_deg
	var g: Vector3 = Input.get_gravity()
	return GyroProcessor.roll_deg(g) if g.length() > 0.1 else 0.0


func _gui_input(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		accept_event()  # touch->mouse duplicate: would flip the view twice per tap
	elif event is InputEventScreenTouch:
		_handle_press((event as InputEventScreenTouch).pressed, (event as InputEventScreenTouch).position)
		accept_event()
	elif event is InputEventScreenDrag and _drag_active:
		_check_swipe((event as InputEventScreenDrag).position)
		accept_event()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_handle_press((event as InputEventMouseButton).pressed, (event as InputEventMouseButton).position)
		accept_event()
	elif event is InputEventMouseMotion and _drag_active:
		_check_swipe((event as InputEventMouseMotion).position)
		accept_event()

func _handle_press(pressed: bool, pos: Vector2) -> void:
	if pressed:
		_drag_active = true
		_drag_consumed = false
		_drag_start = pos
	else:
		if _drag_active and not _drag_consumed:
			_on_tap()
		_drag_active = false

func _check_swipe(pos: Vector2) -> void:
	if _drag_consumed or absf(pos.x - _drag_start.x) < SWIPE_MIN_PX:
		return
	_drag_consumed = true
	mode_state.cycle(1 if pos.x > _drag_start.x else -1)
	_apply_mode()

func _on_tap() -> void:
	mode_state.toggle_view()
	_apply_mode()
	if mode_state.mode == FaceCamMode.Mode.SELF and AndroidBridge != null \
			and AndroidBridge.is_available() and not AndroidBridge.has_camera_permission():
		AndroidBridge.request_camera_permission()

func _build_ui() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_circle = TextureRect.new()
	_circle.name = "Circle"
	_circle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_circle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_circle.material = _mat
	_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_circle)
	_badge = PanelContainer.new()
	_badge.name = "Badge"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.11, 0.07, 0.04, 0.85)
	pill.set_corner_radius_all(10)
	pill.content_margin_left = 8.0
	pill.content_margin_right = 8.0
	pill.content_margin_top = 2.0
	pill.content_margin_bottom = 2.0
	_badge.add_theme_stylebox_override("panel", pill)
	add_child(_badge)
	_badge_label = Label.new()
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge_label.add_theme_font_size_override("font_size", 18)
	_badge_label.add_theme_color_override("font_color", Color(0.99, 0.93, 0.82, 1.0))
	_badge.add_child(_badge_label)
	_collapsed_btn = Button.new()
	_collapsed_btn.name = "CollapsedCam"
	_collapsed_btn.text = tr("FACECAM_CAM_BUTTON")
	_collapsed_btn.focus_mode = Control.FOCUS_NONE
	_collapsed_btn.modulate = Color(1, 1, 1, 0.65)
	_collapsed_btn.pressed.connect(_on_tap)
	add_child(_collapsed_btn)
	_mock_tex = _build_mock_portrait()

func _connect_signals() -> void:
	if AndroidBridge != null:
		AndroidBridge.face_cam_frame.connect(_on_local_frame)
		AndroidBridge.camera_permission_result.connect(_on_camera_permission_result)
	if Tuning != null:
		Tuning.tuning_changed.connect(_on_tuning_changed)
	if Authority != null:
		Authority.sim_event.connect(_on_sim_event)


func _on_tuning_changed(key: String, value: Variant) -> void:
	if not key.begins_with("facecam."):
		return
	if key == "facecam.enabled":
		mode_state.mode = FaceCamMode.Mode.OFF
		if bool(value): mode_state.toggle_view()  # default view: opponent in 2P, self in Solo
	_apply_mode()

func _sync_from_tuning() -> void:
	var size_dp: float = float(Tuning.get_value("facecam.size_dp")) if Tuning != null else 118.0
	var px: float = clampf(size_dp * 2.1, 130.0, 340.0)
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	position = Vector2(maxf(28.0, float(safe.position.x) + 12.0), maxf(24.0, float(safe.position.y) + 8.0))
	var active: bool = mode_state.is_active()
	custom_minimum_size = Vector2(px, px + 18.0) if active else Vector2(96.0, 48.0)
	size = custom_minimum_size
	_circle.size = Vector2(px, px)
	_badge.position = Vector2(px * 0.14, px - 16.0)
	_badge.size = Vector2(px * 0.72, 30.0)
	_collapsed_btn.size = Vector2(96.0, 48.0)
	var retro: float = float(Tuning.get_value("facecam.retro_fx_strength")) if Tuning != null else 0.45
	_mat.set_shader_parameter("retro_strength", retro)
	if AndroidBridge != null and AndroidBridge.is_face_cam_running():
		AndroidBridge.update_face_cam_config(int(Tuning.get_value("facecam.target_fps")),
			int(Tuning.get_value("facecam.jpeg_quality")), float(Tuning.get_value("facecam.crop_smoothing")))

func _apply_mode() -> void:
	var active: bool = mode_state.is_active()
	_circle.visible = active
	_badge.visible = active
	_collapsed_btn.visible = not active
	_sync_from_tuning()
	_mat.set_shader_parameter("ring_color",
		COLOR_P2 if mode_state.mode == FaceCamMode.Mode.OPPONENT else COLOR_P1)
	var sharing_2p: bool = mode_state.opponent_available \
		and (bool(Tuning.get_value("facecam.share_in_2p")) if Tuning != null else true)
	if mode_state.mode == FaceCamMode.Mode.SELF or sharing_2p:
		_ensure_local_camera_started()
	elif AndroidBridge != null and AndroidBridge.is_face_cam_running():
		AndroidBridge.stop_face_cam()
	_refresh_texture()

func _ensure_local_camera_started() -> void:
	if AndroidBridge == null or not AndroidBridge.is_available() \
			or not AndroidBridge.has_camera_permission() or AndroidBridge.is_face_cam_running():
		return
	var fps: int = int(Tuning.get_value("facecam.target_fps")) if Tuning != null else 15
	var q: int = int(Tuning.get_value("facecam.jpeg_quality")) if Tuning != null else 60
	var sm: float = float(Tuning.get_value("facecam.crop_smoothing")) if Tuning != null else 0.25
	AndroidBridge.start_face_cam(fps, q, sm)

func _refresh_texture() -> void:
	if mode_state.mode == FaceCamMode.Mode.SELF:
		var on_android: bool = AndroidBridge != null and AndroidBridge.is_available()
		if _has_self_frame and _self_tex != null:
			_set_feed(_self_tex, 1.0, "FACECAM_YOU")
		elif not on_android:
			_set_feed(_mock_tex, 1.0, "FACECAM_YOU")
		else:
			_set_feed(_mock_tex, 0.0,
				"FACECAM_YOU" if AndroidBridge.has_camera_permission() else "FACECAM_PERM_NEEDED")
	elif mode_state.mode == FaceCamMode.Mode.OPPONENT:
		if _has_opp_frame and _opp_tex != null:
			_set_feed(_opp_tex, 1.0, "FACECAM_OPPONENT")
		else:
			_set_feed(_mock_tex, 0.0, "FACECAM_NO_SIGNAL")


func _set_feed(tex: Texture2D, feed_flag: float, key: String) -> void:
	_circle.texture = tex
	_mat.set_shader_parameter("has_feed", feed_flag)
	_badge_label.text = tr(key)

func _on_local_frame(jpeg_bytes: PackedByteArray) -> void:
	if _decode_into_texture(jpeg_bytes, true):
		_has_self_frame = true
		if mode_state.mode == FaceCamMode.Mode.SELF:
			_refresh_texture()

func _on_camera_permission_result(granted: bool) -> void:
	if granted and mode_state.mode == FaceCamMode.Mode.SELF:
		_ensure_local_camera_started()
	_refresh_texture()

func _on_sim_event(kind: StringName, data: Dictionary) -> void:
	if kind == &"hit_confirmed" and int(data.get("target", -1)) == mode_state.player_slot():
		trigger_hit_flash()

func _decode_into_texture(jpeg_bytes: PackedByteArray, is_self: bool) -> bool:
	if jpeg_bytes.is_empty():
		return false
	var img := Image.new()
	if img.load_jpg_from_buffer(jpeg_bytes) != OK:
		return false
	var cur: ImageTexture = _self_tex if is_self else _opp_tex
	if cur == null or cur.get_size() != Vector2(img.get_size()):
		cur = ImageTexture.create_from_image(img)
	else:
		cur.update(img)
	if is_self: _self_tex = cur
	else: _opp_tex = cur
	return true

func _build_mock_portrait() -> ImageTexture:
	var n: int = 64
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in range(n):
		var v: float = (float(y) + 0.5) / float(n) - 0.5
		for x in range(n):
			var u: float = (float(x) + 0.5) / float(n) - 0.5
			var col: Color = Color(0.28, 0.17, 0.11).lerp(Color(0.55, 0.34, 0.18), clampf(0.5 - v, 0.0, 1.0))
			if Vector2(u * 0.72, (v - 0.42) * 1.1).length() < 0.28:
				col = Color(0.18, 0.11, 0.08)
			if Vector2(u, (v + 0.08) * 0.92).length() < 0.18:
				col = Color(0.12, 0.08, 0.06) if (absf(v + 0.11) < 0.032 and absf(u) < 0.125) else Color(0.84, 0.64, 0.48)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
