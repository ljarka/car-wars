## Multi-touch zone ownership (ADR 0011, specs/game-design.md §2.0): a touch belongs to the zone
## where it started until released. Zones live inside the display safe area: top strip (buttons
## only), left half (throttle gestures + steer pads when tilt is off), right half (fire), golden
## Special button bottom-right. Sizes from `controls.*` (fractions of the safe area / dp).
## Public: `Zone`, `configure(safe_area, px_per_dp, tilt_enabled)`, `classify(pos) -> Zone`,
## `begin(index, pos) -> Zone`, `zone_of(index) -> Zone`, `end(index) -> Zone`,
## `active_in(zone) -> int`, `special_rect`, `pad_left_rect`, `pad_right_rect`, `split_x`.
class_name TouchZones
extends RefCounted

enum Zone { NONE, TOP, LEFT, RIGHT, SPECIAL, PAD_LEFT, PAD_RIGHT }

var safe_area: Rect2 = Rect2()
var split_x: float = 0.0
var top_y: float = 0.0
var special_rect: Rect2 = Rect2()
var pad_left_rect: Rect2 = Rect2()
var pad_right_rect: Rect2 = Rect2()
var tilt_enabled: bool = true
var _config: TuningConfig
var _owners: Dictionary = {}


func _init(config: TuningConfig) -> void:
	_config = config


func configure(area: Rect2, px_per_dp: float, tilt_on: bool) -> void:
	safe_area = area
	tilt_enabled = tilt_on
	split_x = area.position.x + area.size.x * _config.get_float("controls.touch_split_x")
	top_y = area.position.y + area.size.y * _config.get_float("controls.top_strip_frac")
	var margin: float = _config.get_float("controls.special_margin_dp") * px_per_dp
	var special: float = _config.get_float("controls.special_button_dp") * px_per_dp
	special_rect = Rect2(area.end - Vector2(special + margin, special + margin), Vector2(special, special))
	var pad: float = _config.get_float("controls.steer_pad_dp") * px_per_dp
	var pad_y: float = area.end.y - pad - margin
	pad_left_rect = Rect2(Vector2(area.position.x + margin, pad_y), Vector2(pad, pad))
	pad_right_rect = Rect2(Vector2(area.position.x + 2.0 * margin + pad, pad_y), Vector2(pad, pad))


func classify(pos: Vector2) -> Zone:
	if not safe_area.has_point(pos):
		return Zone.NONE
	if pos.y < top_y:
		return Zone.TOP
	if special_rect.has_point(pos):
		return Zone.SPECIAL
	if pos.x >= split_x:
		return Zone.RIGHT
	if not tilt_enabled:
		if pad_left_rect.has_point(pos):
			return Zone.PAD_LEFT
		if pad_right_rect.has_point(pos):
			return Zone.PAD_RIGHT
	return Zone.LEFT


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
