## Local player controls -> `PlayerInput` (ADR 0011, specs/game-design.md §2): tilt (GyroProcessor,
## `controls.tilt_enabled`) or steer pads, left-zone throttle swipes (GestureRecognizer +
## ThrottleStateMachine), right-zone fire, Special button, keyboard (`steer_left/right`,
## `throttle_up/down`, `boost`, `fire`, `special`, `toggle_debug`, `toggle_tune`). Steering
## updates in `_process` on real time; the same `PlayerInput` struct feeds the car, bot and net.
## Public: `current_input() -> PlayerInput`, `forward_speed` (set by the car owner each tick),
## `calibrate()`, `throttle`, `gyro`, `zones`, `gestures`, signal `gesture_recognized(kind)`,
## signals `debug_toggled`, `tune_toggled`; test hooks `gravity_source`, `gyro_source`,
## `rotation_source` (Callables), `handle_event(event)`, `configure_zones(area, px_per_dp)`.
class_name PlayerInputController
extends Node

signal gesture_recognized(kind: StringName)
signal debug_toggled
signal tune_toggled

var forward_speed: float = 0.0
var throttle: ThrottleStateMachine
var gyro: GyroProcessor
var zones: TouchZones
var gestures: GestureRecognizer
var gravity_source: Callable = Input.get_gravity
var gyro_source: Callable = Input.get_gyroscope
var rotation_source: Callable = func() -> int: return AndroidBridge.display_rotation()

var _state: PlayerInput = PlayerInput.new()
var _fire_key: bool = false
var _zone_area_override: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg: TuningConfig = Tuning.config
	throttle = ThrottleStateMachine.new(cfg)
	gyro = GyroProcessor.new(cfg, true)  # pinned 4.6.3 rotates sensors to the screen (input/AGENTS.md)
	zones = TouchZones.new(cfg)
	gestures = GestureRecognizer.new(cfg)
	_configure_from_display()
	Tuning.tuning_changed.connect(_on_tuning_changed)


func current_input() -> PlayerInput:
	_state.throttle_state = throttle.state
	_state.fire_held = _fire_key or zones.active_in(TouchZones.Zone.RIGHT) > 0
	return _state.copy()


func calibrate() -> void:
	gyro.calibrate()


## Tests / custom layouts: zones inside `area` (viewport coordinates).
func configure_zones(area: Rect2, px_per_dp: float) -> void:
	_zone_area_override = true
	zones.configure(area, px_per_dp, Tuning.get_bool("controls.tilt_enabled"))
	gestures.px_per_dp = px_per_dp


func _process(delta: float) -> void:
	var real_dt: float = delta / maxf(Engine.time_scale, 0.0001)
	var steer: float = 0.0
	if Tuning.get_bool("controls.tilt_enabled"):
		steer = gyro.update(gravity_source.call(), gyro_source.call(), real_dt, rotation_source.call())
	else:
		steer = float(zones.active_in(TouchZones.Zone.PAD_RIGHT) > 0) \
				- float(zones.active_in(TouchZones.Zone.PAD_LEFT) > 0)
	var keys: float = Input.get_axis(&"steer_left", &"steer_right")
	_state.steer = keys if keys != 0.0 else steer


func _input(event: InputEvent) -> void:
	handle_event(event)


func handle_event(event: InputEvent) -> void:
	var now: float = RealClock.now_ms()
	var touch: InputEventScreenTouch = event as InputEventScreenTouch
	if touch != null:
		if touch.pressed:
			var zone: TouchZones.Zone = zones.begin(touch.index, touch.position)
			if zone == TouchZones.Zone.LEFT:
				gestures.touch_down(touch.index, touch.position, now)
			elif zone == TouchZones.Zone.SPECIAL:
				_state.special_counter += 1
				gesture_recognized.emit(&"special")
		else:
			if zones.end(touch.index) == TouchZones.Zone.LEFT:
				_apply(gestures.touch_up(touch.index, touch.position, now))
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		if zones.zone_of(drag.index) == TouchZones.Zone.LEFT:
			_apply(gestures.touch_move(drag.index, drag.position, now))
		return
	if event.is_echo():
		return
	if event.is_action_pressed(&"throttle_up"):
		_apply(GestureRecognizer.Gesture.SWIPE_UP)
	elif event.is_action_pressed(&"throttle_down"):
		_apply(GestureRecognizer.Gesture.SWIPE_DOWN)
	elif event.is_action_pressed(&"boost"):
		_apply(GestureRecognizer.Gesture.DOUBLE_SWIPE_UP)
	elif event.is_action_pressed(&"special"):
		_state.special_counter += 1
		gesture_recognized.emit(&"special")
	elif event.is_action(&"fire"):
		_fire_key = event.is_pressed()
	elif event.is_action_pressed(&"toggle_debug"):
		debug_toggled.emit()
	elif event.is_action_pressed(&"toggle_tune"):
		tune_toggled.emit()


func _apply(gesture: GestureRecognizer.Gesture) -> void:
	match gesture:
		GestureRecognizer.Gesture.SWIPE_UP:
			throttle.swipe_up()
			_feedback(&"swipe_up", &"gear_tick")
		GestureRecognizer.Gesture.DOUBLE_SWIPE_UP:
			throttle.double_swipe_up()
			_state.boost_counter += 1
			_feedback(&"double_swipe_up", &"gear_tick")
		GestureRecognizer.Gesture.SWIPE_DOWN:
			throttle.swipe_down(forward_speed)
			_feedback(&"swipe_down", &"gear_tick")


## Local gesture feedback (not gameplay): the boost kick itself comes from the sim (T-006a).
func _feedback(kind: StringName, effect: StringName) -> void:
	gesture_recognized.emit(kind)
	HapticsDirector.play(effect)


func _configure_from_display() -> void:
	if _zone_area_override:
		return
	var visible: Rect2 = get_viewport().get_visible_rect()
	var window: Vector2 = Vector2(DisplayServer.window_get_size())
	var scale: float = visible.size.x / maxf(window.x, 1.0)
	var area: Rect2 = visible
	if OS.has_feature("mobile"):
		var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
		area = Rect2(safe.position * scale, safe.size * scale).intersection(visible)
	var px_per_dp: float = maxf(DisplayServer.screen_get_dpi() / 160.0, 1.0) * scale
	zones.configure(area, px_per_dp, Tuning.get_bool("controls.tilt_enabled"))
	gestures.px_per_dp = px_per_dp


func _on_tuning_changed(key: String, _value: Variant) -> void:
	if key.begins_with("controls."):
		if _zone_area_override:
			zones.configure(zones.safe_area, gestures.px_per_dp, Tuning.get_bool("controls.tilt_enabled"))
		else:
			_configure_from_display()
