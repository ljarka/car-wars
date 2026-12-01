## `hud:drive_controls` (specs/game-design.md §2.1/§2.2): draws the local driving controls at the
## exact viewport rects of the bound `PlayerInputController`'s touch zones. Tilt ON: the vertical
## throttle slider + tilt gauge; Tilt OFF: the virtual stick. Both modes share the circular **Boost
## button** above Special (`zones.boost_rect`): fills with gold from the bottom up to
## `driving.boost_cost` and pulses when ready; a boost drains it. Drawing only.
## Public: `REF_ID`, `bind(controller, boost_meter: Callable -> BoostMeter)`, `is_boost_pulsing()`.
class_name DriveControls
extends Control

const REF_ID: String = "hud:drive_controls"
const CREAM: Color = Color(0.98, 0.88, 0.7, 1)
const ORANGE: Color = Color(1, 0.55, 0.12, 1)
const GOLD: Color = Color(1, 0.8, 0.22, 1)
const BRAKE: Color = Color(0.9, 0.22, 0.12, 1)
const GAUGE: Color = Color(0.98, 0.88, 0.7, 0.45)
## Visual-only animation rate of the knob grow / shrink (1/s).
const KNOB_ANIM_RATE: float = 14.0
const LINE_PX: float = 3.0
## Slider lane width as a share of the touch track width (visual only).
const LANE_FRAC: float = 0.12
## Tilt gauge: height above the bottom of the safe area (viewport px).
const GAUGE_BOTTOM_PX: float = 64.0
## Boost-ready pulse of the knob ring (visual only).
const PULSE_HZ: float = 1.6
const ARC_POINTS: int = 32

var _controller: PlayerInputController = null
var _boost_meter: Callable = Callable()
var _knob_scale: float = 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(controller: PlayerInputController, boost_meter: Callable = Callable()) -> void:
	_controller = controller
	_boost_meter = boost_meter


func _process(delta: float) -> void:
	if _controller == null or not is_instance_valid(_controller) or _controller.slider == null:
		return
	var real_dt: float = delta / maxf(Engine.time_scale, 0.0001)
	var held: bool = _controller.slider.grabbed or _controller.stick.grabbed
	var target: float = Tuning.get_float("controls.throttle_knob_grab_scale") if held else 1.0
	_knob_scale = lerpf(_knob_scale, target, 1.0 - exp(-KNOB_ANIM_RATE * real_dt))
	queue_redraw()


func _draw() -> void:
	if _controller == null or not is_instance_valid(_controller) or _controller.slider == null:
		return
	if _controller.tilt_active():
		_draw_slider(_controller.slider)
		_draw_tilt_gauge(_controller.gyro.steer)
	else:
		_draw_stick(_controller.stick)
	_draw_boost_button(_controller.zones.boost_rect)


## Subtle track (owner: the knob is the control, the bar only hints the range): thin translucent
## lane, soft drive/brake fill, faint notches at bottom / centre / top.
func _draw_slider(s: ThrottleSlider) -> void:
	var track: Rect2 = s.track
	var mid: Vector2 = track.get_center()
	var w: float = maxf(track.size.x * LANE_FRAC, LINE_PX * 2.0)
	var lane: Rect2 = Rect2(mid.x - w * 0.5, track.position.y + s.knob_radius * 0.5, w,
			track.size.y - s.knob_radius)
	draw_rect(lane, Color(CREAM, 0.16))
	var knob: Vector2 = s.knob_center()
	if s.value != 0.0:
		var top: float = minf(knob.y, mid.y)
		draw_rect(Rect2(lane.position.x, top, lane.size.x, absf(knob.y - mid.y)),
				Color(ORANGE if s.value > 0.0 else BRAKE, 0.45))
	var notch: float = w * 1.6
	for k: int in [-1, 0, 1]:
		var y: float = mid.y - k * s.travel()
		draw_line(Vector2(mid.x - notch, y), Vector2(mid.x + notch, y), Color(CREAM, 0.35), LINE_PX * 0.67)
	var visual: float = Tuning.get_float("controls.throttle_knob_visual_dp") * _controller.zones.px_per_dp * 0.5
	_draw_knob(knob, minf(visual, s.knob_radius) * _knob_scale)


func _draw_stick(st: VirtualStick) -> void:
	draw_circle(st.center, st.radius, Color(CREAM, 0.12))
	draw_arc(st.center, st.radius, 0.0, TAU, 64, Color(CREAM, 0.7), LINE_PX, true)
	draw_line(st.center - Vector2(st.radius * 0.8, 0), st.center + Vector2(st.radius * 0.8, 0), GAUGE, LINE_PX * 0.5)
	draw_line(st.center - Vector2(0, st.radius * 0.8), st.center + Vector2(0, st.radius * 0.8), GAUGE, LINE_PX * 0.5)
	_draw_knob(st.knob_center(), st.knob_radius * _knob_scale)


func is_boost_pulsing() -> bool:
	return _boost_charge() >= 1.0


## Plain driving knob (slider or stick): translucent cream disc + crisp ring.
func _draw_knob(center: Vector2, radius: float) -> void:
	draw_circle(center, radius, Color(CREAM, 0.62))
	draw_arc(center, radius, 0.0, TAU, ARC_POINTS * 2, Color(CREAM, 0.92), LINE_PX * 0.67, true)


## Dedicated circular Boost button above Special: fills with gold from the bottom, pulses when ready.
func _draw_boost_button(rect: Rect2) -> void:
	if rect.size.x <= 1.0:
		return
	var center: Vector2 = rect.get_center()
	var radius: float = rect.size.x * 0.5
	var charge: float = _boost_charge()
	if charge >= 1.0:
		var pulse: float = 0.5 + 0.5 * sin(RealClock.now_ms() / 1000.0 * TAU * PULSE_HZ)
		draw_circle(center, radius * (1.18 + 0.16 * pulse), Color(GOLD, 0.16 + 0.24 * pulse))
	draw_circle(center, radius, Color(0.13, 0.08, 0.05, 0.82))
	if charge >= 1.0:
		draw_circle(center, radius, Color(GOLD, 0.92))
	elif charge > 0.0:
		draw_colored_polygon(_bottom_segment(center, radius, charge), Color(GOLD, 0.88))
	draw_arc(center, radius, 0.0, TAU, ARC_POINTS * 2,
			Color(CREAM, 0.95) if charge >= 1.0 else Color(CREAM, 0.55), LINE_PX * 1.4, true)
	var font: Font = get_theme_default_font()
	if font != null:
		var fsize: int = clampi(int(roundf(radius * 0.34)), 16, 40)
		var label: String = tr("HUD_GEAR_BOOST")
		var tsize: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var pos := Vector2(center.x - tsize.x * 0.5, center.y + tsize.y * 0.32)
		draw_string(font, pos + Vector2(1.5, 1.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.1, 0.05, 0.02, 0.85))
		draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize,
				Color(0.12, 0.06, 0.02, 1.0) if charge >= 1.0 else Color(CREAM, 0.85))


## 0..1: boost meter over the cost of one boost (1 = a boost is available).
func _boost_charge() -> float:
	if not _boost_meter.is_valid():
		return 0.0
	var meter: BoostMeter = _boost_meter.call()
	if meter == null:
		return 0.0
	return clampf(meter.value / maxf(Tuning.get_float("driving.boost_cost"), 0.001), 0.0, 1.0)


## Part of the circle below the liquid level (`frac` of the height, from the bottom).
func _bottom_segment(center: Vector2, radius: float, frac: float) -> PackedVector2Array:
	var d: float = clampf(1.0 - 2.0 * frac, -1.0, 1.0)  # level, in radii below the centre (y down)
	var from: float = asin(d)
	var to: float = PI - from
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in ARC_POINTS + 1:
		var a: float = lerpf(from, to, float(i) / ARC_POINTS)
		points.append(center + Vector2(cos(a), sin(a)) * radius)
	return points


## Thin gauge line, not a control: dim deadzone band, centre notch and a needle at `steer`.
func _draw_tilt_gauge(steer: float) -> void:
	var area: Rect2 = _controller.zones.safe_area
	var dp: float = Tuning.get_float("controls.tilt_indicator_dp") * _controller.zones.px_per_dp
	var half: float = minf(dp, area.size.x * 0.3) * 0.5
	var c: Vector2 = Vector2(area.get_center().x, area.end.y - GAUGE_BOTTOM_PX)
	draw_line(c - Vector2(half, 0), c + Vector2(half, 0), GAUGE, LINE_PX * 0.5, true)
	var notch: float = LINE_PX * 3.0
	draw_line(c - Vector2(0, notch), c + Vector2(0, notch), GAUGE, LINE_PX * 0.5, true)
	for k: int in [-1, 1]:
		var end: Vector2 = c + Vector2(k * half, 0)
		draw_line(end - Vector2(0, notch * 0.6), end + Vector2(0, notch * 0.6), GAUGE, LINE_PX * 0.5, true)
	var x: Vector2 = c + Vector2(clampf(steer, -1.0, 1.0) * half, 0)
	var color: Color = Color(CREAM, 0.6) if steer == 0.0 else ORANGE
	draw_line(x - Vector2(0, notch * 1.6), x + Vector2(0, notch * 1.6), color, LINE_PX * 1.4, true)
	if steer != 0.0:
		draw_line(c, x, Color(ORANGE, 0.7), LINE_PX, true)
