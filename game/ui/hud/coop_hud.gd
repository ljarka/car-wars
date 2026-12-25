## Co-op layer of the Battle HUD (T-059): the partner's HP bar under the own one, a tag with an HP bar
## over every other car (partner green, bots red like their bar on top), a second edge arrow to the partner, and the
## "partner down" / "watching" notes. Pure presentation from `CombatRig.hulls` (replicated HP), so
## it is identical on Host and Guest. Created by `BattleHud` only when the match has bots.
## Public: `setup(rig, camera, local_slot, foe_arrow)`, `partner`, `tag_visible(slot)`,
## `bots_hp() -> Vector2i`, `ko_key(slot)`.
class_name CoopHud
extends Control

const ALLY_COLOR: Color = Color(0.36, 0.86, 0.38, 0.95)
const FOE_COLOR: Color = Color(0.95, 0.3, 0.2, 0.95)
const BACK_COLOR: Color = Color(0.08, 0.05, 0.03, 0.8)
const TEXT_COLOR: Color = Color(0.99, 0.96, 0.88, 0.96)
const TAG_HEIGHT_M: float = 2.6
const TAG_SIZE: Vector2 = Vector2(84.0, 9.0)
## The partner's edge arrow runs inside the enemy's, so the two never cover each other.
const ALLY_ARROW_INSET: float = 90.0
const TAG_FONT_PX: int = 19
## Partner bar, right under the player's own bar of `hud_top_bar.tscn` (x from the screen centre).
const PARTNER_BAR: Rect2 = Rect2(-480.0, 104.0, 230.0, 14.0)

var partner: int = -1

var _rig: CombatRig = null
var _camera: Camera3D = null
var _local_slot: int = 0
var _foe_arrow: EdgeArrow = null
var _ally_arrow: EdgeArrow = null


func setup(rig: CombatRig, camera: Camera3D, local_slot: int, foe_arrow: EdgeArrow) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rig = rig
	_camera = camera
	_local_slot = local_slot
	partner = Teams.ally_slot(local_slot, rig.hulls.size())
	_foe_arrow = foe_arrow
	_foe_arrow.fill_color = FOE_COLOR
	_ally_arrow = EdgeArrow.new()
	_ally_arrow.name = "AllyArrow"
	_ally_arrow.fill_color = ALLY_COLOR
	add_child(_ally_arrow)
	_ally_arrow.set_targets(camera, rig.pool.car(local_slot), rig.pool.car(partner))


func bots_hp() -> Vector2i:
	return Teams.team_hp(1, _rig.hulls)


## Banner text key when the car in `slot` was wrecked.
func ko_key(slot: int) -> String:
	if slot == partner:
		return "HUD_PARTNER_KO"
	if slot == _local_slot and _rig.hulls[partner].is_alive():
		return "HUD_WATCHING_PARTNER"
	return "HUD_KO"


## On screen right now: a live car in front of the camera (never the car the camera follows).
func tag_visible(slot: int) -> bool:
	var car: ChassisPhysics = _rig.pool.car(slot)
	return slot != _local_slot and car != null and _rig.hulls[slot].is_alive() \
			and not _camera.is_position_behind(car.global_position)


func _process(_delta: float) -> void:
	if _rig == null or _rig.pool == null or not is_instance_valid(_camera):
		return
	var me: ChassisPhysics = _rig.pool.car(_local_slot)
	var foe: int = _rig.pool.nearest_enemy(_local_slot, -1)
	_foe_arrow.set_targets(_camera, me, _rig.pool.car(foe))
	_ally_arrow.safe_area = _foe_arrow.safe_area.grow(-ALLY_ARROW_INSET)
	_ally_arrow.visible = _rig.hulls[partner].is_alive() and _rig.hulls[_local_slot].is_alive()
	queue_redraw()


func _draw() -> void:
	if _rig == null or _rig.pool == null or not is_instance_valid(_camera):
		return
	var font: Font = get_theme_default_font()
	var bar := Rect2(PARTNER_BAR.position + Vector2(size.x * 0.5, 0.0), PARTNER_BAR.size)
	_draw_hp(bar, partner, ALLY_COLOR)
	_text(font, bar.position + Vector2(bar.size.x + 12.0, bar.size.y + 2.0), tr("HUD_PARTNER"))
	for slot: int in _rig.hulls.size():
		if not tag_visible(slot):
			continue
		var head: Vector3 = _rig.pool.car(slot).get_global_transform_interpolated().origin \
				+ Vector3.UP * TAG_HEIGHT_M
		var at: Vector2 = _camera.unproject_position(head)
		_draw_hp(Rect2(at - TAG_SIZE * 0.5, TAG_SIZE), slot, ALLY_COLOR if slot == partner else FOE_COLOR)
		var label: String = tr("HUD_PARTNER") if slot == partner \
				else "%s %d" % [tr("HUD_BOT"), slot - Teams.PLAYERS + 1]
		var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_PX).x
		_text(font, at + Vector2(-width * 0.5, -10.0), label)


func _draw_hp(rect: Rect2, slot: int, color: Color) -> void:
	var hull: DamageHull = _rig.hulls[slot]
	draw_rect(rect.grow(2.0), BACK_COLOR)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * float(hull.hp) / maxf(hull.max_hp, 1.0), rect.size.y)), color)


func _text(font: Font, at: Vector2, text: String) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_PX, 5, BACK_COLOR)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_PX, TEXT_COLOR)
