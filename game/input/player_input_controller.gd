## Local player controls -> `PlayerInput` (ADR 0011, specs/game-design.md §2): tilt (GyroProcessor,
## `controls.tilt_enabled`) + bottom-right throttle slider (ThrottleSlider), or with tilt OFF a
## bottom-right stick (VirtualStick: x steers, y throttles); left-half fire, Special button
## bottom-left, keyboard
## (`steer_left/right`, `throttle_up/down` = lever steps, `boost`, `fire`, `special`,
## `toggle_debug`, `toggle_tune`). Steering updates in `_process` on real time; the same
## `PlayerInput` struct feeds the car, bot and net. Local feedback (not gameplay): `knob_grab`,
## `detent_tick` (slider bottom / centre / top), `hard_launch` / `hard_brake` from the car's real
## acceleration (`AccelFeel`); the boost kick itself comes from the sim.
## Public: `current_input() -> PlayerInput`, `observe_motion(forward_speed, sim_delta)` (car owner,
## every physics tick), `forward_speed`, `accel_feel`,
## `calibrate()`, `slider`, `stick`, `gyro`, `zones`, `tilt_active()`, signal
## `gesture_recognized(kind)` (`knob_grab`, `boost_tap`, `hard_launch`, `hard_brake`, `special`;
## `detent_tick` only plays haptics),
## signals `debug_toggled`, `tune_toggled`, `look_dragged(relative)`; test hooks `gravity_source`, `gyro_source`,
## `rotation_source` (Callables), `handle_event(event)`, `configure_zones(area, px_per_dp,
## drive_right)`. Driving controls sit opposite the front camera (`TouchZones.drive_side_for`,
## re-checked every `ROTATION_POLL_MS`). `look_dragged` fires for a drag started in the drive/fire
## area (or a right-mouse drag); while the car is stopped a drag on the camera side is a look-around
## gesture (the camera decides whether that is allowed), a tap still fires.
class_name PlayerInputController
extends Node

signal gesture_recognized(kind: StringName)
## A drag that started outside the controls (drive / fire area) or a right-mouse drag, in viewport
## px: the owner may orbit the camera with it (the camera decides when that is allowed).
signal look_dragged(relative: Vector2)
signal debug_toggled
signal tune_toggled

var forward_speed: float = 0.0
var slider: ThrottleSlider
var stick: VirtualStick
var accel_feel: AccelFeel
var gyro: GyroProcessor
var zones: TouchZones
var gravity_source: Callable = Input.get_gravity
var gyro_source: Callable = Input.get_gyroscope
var rotation_source: Callable = func() -> int: return AndroidBridge.display_rotation()

var _state: PlayerInput = PlayerInput.new()
var _fire_key: bool = false
var _throttle_up_key: bool = false
var _throttle_down_key: bool = false
var _zone_area_override: bool = false
var _px_per_dp: float = 1.0
var _layout_tilt: bool = true
var _drive_right: bool = true
var _last_rotation: int = -2
var _next_rotation_poll_ms: float = 0.0
## Camera-side (FIRE zone) touches that turned into an orbit drag (index -> true): a tap on the
## camera side still fires, a drag is a look-around gesture and does not fire.
var _orbit_touches: Dictionary = {}
## How often the display rotation is re-read (phone flipped 180°: camera side and safe area move).
const ROTATION_POLL_MS: float = 500.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg: TuningConfig = Tuning.config
	slider = ThrottleSlider.new(cfg)
	stick = VirtualStick.new(cfg)
	accel_feel = AccelFeel.new(cfg)
	# Android rotates sensors to the screen, iOS does not (input/AGENTS.md)
	gyro = GyroProcessor.new(cfg, not OS.has_feature("ios"))
	zones = TouchZones.new(cfg)
	_configure_from_display()
	Tuning.tuning_changed.connect(_on_tuning_changed)


func current_input() -> PlayerInput:
	var key_t: float = (1.0 if _throttle_up_key else 0.0) - (1.0 if _throttle_down_key else 0.0)
	_state.throttle = key_t if (_throttle_up_key or _throttle_down_key) \
		else clampf(slider.value + stick.throttle(), -1.0, 1.0)
	_state.fire_held = _fire_key or _camera_side_fire()
	return _state.copy()


## Camera-side fire: a touch in the FIRE zone fires — unless the car is stopped and the touch
## turned into an orbit drag (the drag orbits the camera, it does not fire).
func _camera_side_fire() -> bool:
	if absf(forward_speed) > Tuning.get_float("camera.orbit_max_speed_mps"):
		return zones.active_in(TouchZones.Zone.FIRE) > 0
	for idx: Variant in _orbit_touches:
		if not _orbit_touches[idx]:
			return true
	return false


## Car owner, every physics tick: real acceleration -> hard launch / hard brake rumble.
func observe_motion(speed: float, sim_delta: float) -> void:
	forward_speed = speed
	match accel_feel.update(speed, current_input().throttle, sim_delta):
		AccelFeel.Kind.HARD_LAUNCH:
			_feedback(&"hard_launch", &"hard_launch")
		AccelFeel.Kind.HARD_BRAKE:
			_feedback(&"hard_brake", &"hard_brake")


func calibrate() -> void:
	gyro.calibrate()


func tilt_active() -> bool:
	return Tuning.get_bool("controls.tilt_enabled")


## Tests / custom layouts: zones inside `area` (viewport coordinates); `drive_right` = driving
## controls on the right (camera on the left).
func configure_zones(area: Rect2, px_per_dp: float, drive_right: bool = true) -> void:
	_zone_area_override = true
	_drive_right = drive_right
	_apply_layout(area, px_per_dp)


func _process(delta: float) -> void:
	var real_dt: float = delta / maxf(Engine.time_scale, 0.0001)
	var steer: float = 0.0
	if tilt_active():
		steer = gyro.update(gravity_source.call(), gyro_source.call(), real_dt, rotation_source.call())
		gyro.try_auto_center(RealClock.now_ms())
	else:
		steer = stick.steer()
	var keys: float = Input.get_axis(&"steer_left", &"steer_right")
	_state.steer = keys if keys != 0.0 else steer
	var now: float = RealClock.now_ms()
	if not _zone_area_override and now >= _next_rotation_poll_ms:
		_next_rotation_poll_ms = now + ROTATION_POLL_MS
		if int(rotation_source.call()) != _last_rotation:
			gyro.reset()
			_configure_from_display()


## Keys and mouse arrive here; touches only via `_unhandled_input`, so a touch the GUI took (a
## visible `Button`, the TUNE / DBG / Pause panels, Face-Cam — any non-`IGNORE` Control) never
## fires, steers or counts as a gesture.
func _input(event: InputEvent) -> void:
	if not _is_touch(event):
		handle_event(event)
	elif _is_long_press_repeat(event as InputEventScreenTouch):
		get_viewport().set_input_as_handled()  # a button under the thumb must not take the touch


func _unhandled_input(event: InputEvent) -> void:
	if _is_touch(event):
		handle_event(event)


## iOS sends `pressed` again (`long_press`) for a touch held 0.5 s: not a new touch.
func _is_long_press_repeat(touch: InputEventScreenTouch) -> bool:
	return touch != null and touch.pressed and touch.long_press \
			and zones.zone_of(touch.index) != TouchZones.Zone.NONE


## Leaving the app can swallow releases: let go of everything held.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and zones != null:
		for index: int in zones.touches():
			_touch_up(index, RealClock.now_ms())


static func _is_touch(event: InputEvent) -> bool:
	return event is InputEventScreenTouch or event is InputEventScreenDrag


func handle_event(event: InputEvent) -> void:
	var now: float = RealClock.now_ms()
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if not touch.pressed:
			_touch_up(touch.index, now)
		elif not _is_long_press_repeat(touch):
			_touch_up(touch.index, now)  # index reused after a lost release
			_touch_down(touch.index, touch.position, now)
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		var zone: TouchZones.Zone = zones.zone_of(drag.index)
		match zone:
			TouchZones.Zone.SLIDER:
				_slider_events(slider.drag(drag.index, drag.position))
			TouchZones.Zone.STICK:
				stick.drag(drag.index, drag.position)
			TouchZones.Zone.DRIVE, TouchZones.Zone.FIRE:
				if zone == TouchZones.Zone.FIRE:
					_orbit_touches[drag.index] = true
				look_dragged.emit(drag.relative)
		return
	var mouse: InputEventMouseMotion = event as InputEventMouseMotion
	if mouse != null:
		if mouse.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			look_dragged.emit(mouse.relative)
		return
	if event.is_echo():
		return
	if event.is_action(&"throttle_up"):
		_throttle_up_key = event.is_pressed()
	elif event.is_action(&"throttle_down"):
		_throttle_down_key = event.is_pressed()
	elif event.is_action_pressed(&"boost"):
		_request_boost()
	elif event.is_action_pressed(&"special"):
		_state.special_counter += 1
		gesture_recognized.emit(&"special")
	elif event.is_action_pressed(&"cycle_weapon"):
		trigger_weapon_cycle()
	elif event.is_action(&"fire"):
		_fire_key = event.is_pressed()
	elif event.is_action_pressed(&"toggle_debug"):
		debug_toggled.emit()
	elif event.is_action_pressed(&"toggle_tune"):
		tune_toggled.emit()


func _touch_up(index: int, now: float) -> void:
	var zone: TouchZones.Zone = zones.end(index)
	if zone == TouchZones.Zone.SLIDER:
		slider.release(index)
	elif zone == TouchZones.Zone.STICK:
		stick.release(index, now)
	_orbit_touches.erase(index)


func _touch_down(index: int, pos: Vector2, now: float) -> void:
	var zone: TouchZones.Zone = zones.begin(index, pos)
	if zone == TouchZones.Zone.FIRE:
		_orbit_touches[index] = false  # a fresh camera-side touch: fires until it drags
	match zone:
		TouchZones.Zone.SLIDER:
			_slider_events(slider.grab(index, pos, now))
		TouchZones.Zone.STICK:
			stick.grab(index, pos, now)
			_feedback(&"knob_grab", &"knob_grab")
		TouchZones.Zone.BOOST:
			_request_boost()
		TouchZones.Zone.SPECIAL:
			_state.special_counter += 1
			gesture_recognized.emit(&"special")


func _slider_events(events: int) -> void:
	if events & ThrottleSlider.Event.GRAB:
		_feedback(&"knob_grab", &"knob_grab")
	if (events & ThrottleSlider.Event.DETENT) != 0 and (events & ThrottleSlider.Event.GRAB) == 0:
		HapticsDirector.play(&"detent_tick")


## The BoostMeter owner decides (counter, ADR 0012); `boost_kick` / `denied_blip` come from the sim.
func _request_boost() -> void:
	_state.boost_counter += 1
	gesture_recognized.emit(&"boost_tap")


## Increments the wrapping weapon-cycle counter (keyboard `Q`/`Tab` or HUD weapon card tap).
func trigger_weapon_cycle() -> void:
	_state.weapon_cycle_counter = (_state.weapon_cycle_counter + 1) & 0xFF
	_feedback(&"weapon_cycle", &"detent_tick")


func _feedback(kind: StringName, effect: StringName) -> void:
	gesture_recognized.emit(kind)
	HapticsDirector.play(effect)


func _apply_layout(area: Rect2, px_per_dp: float) -> void:
	_px_per_dp = px_per_dp
	zones.configure(area, px_per_dp, tilt_active(), _drive_right)
	slider.configure(zones.slider_rect, zones.slider_knob_radius)
	stick.configure(zones.stick_center, zones.stick_radius, zones.stick_knob_radius)
	if tilt_active() != _layout_tilt:  # switching tilt on/off drops the hidden control's state
		_layout_tilt = tilt_active()
		slider.reset()
		stick.reset()
		gyro.reset()


func _configure_from_display() -> void:
	if _zone_area_override:
		return
	var visible: Rect2 = get_viewport().get_visible_rect()
	var window: Vector2 = Vector2(DisplayServer.window_get_size())
	var scale: float = visible.size.x / maxf(window.x, 1.0)
	var area: Rect2 = visible
	_last_rotation = int(rotation_source.call())
	var cutouts: Array[Rect2] = []
	if OS.has_feature("mobile"):
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		area = Rect2(safe.position * scale, safe.size * scale).intersection(visible)
		cutouts = DisplayServer.get_display_cutouts()
	_drive_right = TouchZones.drive_side_for(cutouts, window.x, _last_rotation)
	_apply_layout(area, maxf(DisplayServer.screen_get_dpi() / 160.0, 1.0) * scale)


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key.begins_with("controls."):
		if _zone_area_override:
			_apply_layout(zones.safe_area, _px_per_dp)
		else:
			_configure_from_display()
