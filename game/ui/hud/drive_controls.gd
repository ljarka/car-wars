## `hud:drive_controls` (specs/game-design.md §2.1/§2.2): draws the local driving controls at the
## exact viewport rects of the bound `PlayerInputController`'s touch zones. Tilt ON: the vertical
## throttle slider (track, centre notch, gold boost cap, drive/brake fill, knob that grows while held
## and turns gold at the top) + the tilt indicator, a thin non-interactive gauge line above the bottom
## edge with a needle at the current steer. Tilt OFF: the stick (ring + knob). Look: UI theme
## palette (ADR 0016). Drawing only: input is handled by the controller.
## Public: `REF_ID`, `bind(controller)`.
class_name DriveControls
extends Control

const REF_ID: String = "hud:drive_controls"
const CREAM: Color = Color(0.98, 0.88, 0.7, 1)
const ORANGE: Color = Color(1, 0.55, 0.12, 1)
const GOLD: Color = Color(1, 0.8, 0.22, 1)
const BRAKE: Color = Color(0.9, 0.22, 0.12, 1)
const SHADOW: Color = Color(0.11, 0.07, 0.05, 0.55)
const GAUGE: Color = Color(0.98, 0.88, 0.7, 0.45)
## Visual-only animation rate of the knob grow / shrink (1/s).
const KNOB_ANIM_RATE: float = 14.0
const LINE_PX: float = 3.0
const OUTLINE_PX: float = 4.0
## Slider lane width as a share of the touch track width (visual only).
const LANE_FRAC: float = 0.12
## Tilt gauge: height above the bottom of the safe area (viewport px), just above the Boost bar.
const GAUGE_BOTTOM_PX: float = 112.0

var _controller: PlayerInputController = null
var _knob_scale: float = 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(controller: PlayerInputController) -> void:
	_controller = controller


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


## Subtle track (owner: the knob is the control, the bar only hints the range): thin translucent
## lane, faint gold boost cap, soft drive/brake fill, faint notches at bottom / centre / top.
func _draw_slider(s: ThrottleSlider) -> void:
	var track: Rect2 = s.track
	var mid: Vector2 = track.get_center()
	var w: float = maxf(track.size.x * LANE_FRAC, LINE_PX * 2.0)
	var lane: Rect2 = Rect2(mid.x - w * 0.5, track.position.y + s.knob_radius * 0.5, w,
			track.size.y - s.knob_radius)
	draw_rect(lane, Color(CREAM, 0.16))
	var cap: float = (1.0 - Tuning.get_float("controls.throttle_boost_min")) * s.travel() + s.knob_radius * 0.5
	draw_rect(Rect2(lane.position, Vector2(lane.size.x, cap)), Color(GOLD, 0.35))
	var knob: Vector2 = s.knob_center()
	if s.value != 0.0:
		var top: float = minf(knob.y, mid.y)
		draw_rect(Rect2(lane.position.x, top, lane.size.x, absf(knob.y - mid.y)),
				Color(ORANGE if s.value > 0.0 else BRAKE, 0.45))
	var notch: float = w * 1.6
	for k: int in [-1, 0, 1]:
		var y: float = mid.y - k * s.travel()
		draw_line(Vector2(mid.x - notch, y), Vector2(mid.x + notch, y), Color(CREAM, 0.35), LINE_PX * 0.67)
	var fill: Color = GOLD if s.at_top() else (BRAKE if s.value < 0.0 else ORANGE)
	if s.value == 0.0:
		fill = CREAM
	_draw_knob(knob, s.knob_radius * _knob_scale, fill)


func _draw_stick(st: VirtualStick) -> void:
	draw_circle(st.center, st.radius + OUTLINE_PX, SHADOW)
	draw_circle(st.center, st.radius, Color(CREAM, 0.12))
	draw_arc(st.center, st.radius, 0.0, TAU, 64, Color(CREAM, 0.7), LINE_PX, true)
	draw_line(st.center - Vector2(st.radius * 0.8, 0), st.center + Vector2(st.radius * 0.8, 0), GAUGE, LINE_PX * 0.5)
	draw_line(st.center - Vector2(0, st.radius * 0.8), st.center + Vector2(0, st.radius * 0.8), GAUGE, LINE_PX * 0.5)
	var t: float = st.throttle()
	var fill: Color = CREAM if t == 0.0 else (ORANGE if t > 0.0 else BRAKE)
	_draw_knob(st.knob_center(), st.knob_radius * _knob_scale, fill)


func _draw_knob(center: Vector2, radius: float, fill: Color) -> void:
	draw_circle(center + Vector2(0, OUTLINE_PX), radius + OUTLINE_PX, SHADOW)
	draw_circle(center, radius + OUTLINE_PX * 0.5, Color(0.2, 0.1, 0.05, 1))
	draw_circle(center, radius, fill)
	draw_circle(center - Vector2(0, radius * 0.25), radius * 0.55, Color(1, 1, 1, 0.18))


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
