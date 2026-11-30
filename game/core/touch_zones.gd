## Multi-touch zone ownership (ADR 0011/0018, specs/game-design.md §2.0): a touch belongs to the
## zone where it started until released. Zones live inside the display safe area: top strip (buttons
## only), left half = `FIRE` (Standard weapon) with the golden Special button bottom-left, right half
## = `DRIVE` (throttle slider bottom-right with tilt ON, stick with tilt OFF; the rest is inert).
## Sizes from `controls.*` (fractions of the safe area / dp).
## Public: `Zone`, `configure(safe_area, px_per_dp, tilt_enabled)`, `classify(pos) -> Zone`,
## `begin(index, pos) -> Zone`, `zone_of(index) -> Zone`, `end(index) -> Zone`,
## `active_in(zone) -> int`, `special_rect`, `slider_rect` (hit + drawn track), `slider_knob_radius`,
## `stick_center`, `stick_radius`, `stick_knob_radius`, `split_x`, `px_per_dp`.
class_name TouchZones
extends RefCounted

enum Zone { NONE, TOP, DRIVE, FIRE, SPECIAL, SLIDER, STICK }

var safe_area: Rect2 = Rect2()
var px_per_dp: float = 1.0
var split_x: float = 0.0
var top_y: float = 0.0
var special_rect: Rect2 = Rect2()
var slider_rect: Rect2 = Rect2()
var slider_knob_radius: float = 0.0
var stick_center: Vector2 = Vector2.ZERO
var stick_radius: float = 0.0
var stick_knob_radius: float = 0.0
var tilt_enabled: bool = true
var _config: TuningConfig
var _owners: Dictionary = {}


func _init(config: TuningConfig) -> void:
	_config = config


func configure(area: Rect2, dp_scale: float, tilt_on: bool) -> void:
	safe_area = area
	px_per_dp = dp_scale
	tilt_enabled = tilt_on
	split_x = area.position.x + area.size.x * _config.get_float("controls.touch_split_x")
	top_y = area.position.y + area.size.y * _config.get_float("controls.top_strip_frac")
	var margin: float = _config.get_float("controls.special_margin_dp") * px_per_dp
	var special: float = _config.get_float("controls.special_button_dp") * px_per_dp
	special_rect = Rect2(Vector2(area.position.x + margin, area.end.y - margin - special), Vector2(special, special))
	var usable_h: float = maxf(area.end.y - top_y - 2.0 * margin, 1.0)
	var slider_w: float = _config.get_float("controls.throttle_slider_width_dp") * px_per_dp
	var slider_h: float = minf(_config.get_float("controls.throttle_slider_height_dp") * px_per_dp, usable_h)
	slider_rect = Rect2(Vector2(area.end.x - margin - slider_w, area.end.y - margin - slider_h),
			Vector2(slider_w, slider_h))
	slider_knob_radius = minf(_config.get_float("controls.throttle_knob_dp") * px_per_dp, slider_w) * 0.5
	stick_radius = minf(_config.get_float("controls.stick_dp") * px_per_dp, usable_h) * 0.5
	stick_center = Vector2(area.end.x - margin - stick_radius, area.end.y - margin - stick_radius)
	stick_knob_radius = stick_radius * _config.get_float("controls.stick_knob_frac")


func classify(pos: Vector2) -> Zone:
	if not safe_area.has_point(pos):
		return Zone.NONE
	if pos.y < top_y:
		return Zone.TOP
	if special_rect.has_point(pos):
		return Zone.SPECIAL
	if pos.x < split_x:
		return Zone.FIRE
	if tilt_enabled and slider_rect.has_point(pos):
		return Zone.SLIDER
	if not tilt_enabled and pos.distance_to(stick_center) <= stick_radius:
		return Zone.STICK
	return Zone.DRIVE


func begin(index: int, pos: Vector2) -> Zone:
	var zone: Zone = classify(pos)
	_owners[index] = zone
	return zone


func zone_of(index: int) -> Zone:
	return _owners.get(index, Zone.NONE)


func end(index: int) -> Zone:
	var zone: Zone = zone_of(index)
	_owners.erase(index)
	return zone


## Number of live touches owned by `zone`.
func active_in(zone: Zone) -> int:
	var count: int = 0
	for owner: Variant in _owners.values():
		if owner == zone:
			count += 1
	return count
