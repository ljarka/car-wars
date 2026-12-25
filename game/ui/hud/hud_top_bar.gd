## Battle HUD top bar sub-scene (T-017b): mirrored HP bars with delayed drain + damage flash,
## round timer, Best-of-3 score pips, flashing `INCOMING!` warning and center countdown/KO banner.
## All animations run on real time (`ignore_time_scale` / `RealClock`).
## Public: `set_names(p1, p2)`, `set_foe_color(color)`, `show_hp(idx, hp, max_hp)`, `set_score(my_w, foe_w, needed)`,
## `set_timer(secs, sudden_death)`, `set_incoming(on)`, `show_banner(text, dur_s)`, `step_real(dt, now_ms)`.
class_name HudTopBar
extends Control

const DRAIN_SPEED: float = 55.0

var _drain_vals: PackedFloat32Array = PackedFloat32Array([100.0, 100.0])
var _hp_vals: PackedFloat32Array = PackedFloat32Array([100.0, 100.0])
var _banner_left_s: float = 0.0


func _ready() -> void:
	($P1/Name as Label).text = tr("HUD_P1")
	($P2/Name as Label).text = tr("HUD_P2")
	($Incoming/Label as Label).text = tr("HUD_INCOMING")


func set_names(p1: String, p2: String) -> void:
	($P1/Name as Label).text = p1
	($P2/Name as Label).text = p2


## Recolours the right-hand bar (co-op: the bots' red instead of the second player's blue).
func set_foe_color(color: Color) -> void:
	var bar: ProgressBar = $P2/BarWrap/Hp as ProgressBar
	var fill: StyleBoxFlat = bar.get_theme_stylebox(&"fill").duplicate() as StyleBoxFlat
	fill.bg_color = color
	bar.add_theme_stylebox_override(&"fill", fill)


func show_hp(idx: int, hp: int, max_hp: int) -> void:
	var bar: ProgressBar = ($P1/BarWrap/Hp if idx == 0 else $P2/BarWrap/Hp) as ProgressBar
	var drain: ProgressBar = ($P1/BarWrap/Drain if idx == 0 else $P2/BarWrap/Drain) as ProgressBar
	var prev: float = _hp_vals[idx]
	bar.max_value = maxf(1.0, float(max_hp))
	drain.max_value = bar.max_value
	bar.value = float(hp)
	_hp_vals[idx] = float(hp)
	if float(hp) > _drain_vals[idx]:
		_drain_vals[idx] = float(hp)
		drain.value = float(hp)
	elif float(hp) < prev:
		bar.modulate = Color(1.6, 1.3, 1.1, 1.0)
		create_tween().set_ignore_time_scale(true).tween_property(bar, "modulate", Color.WHITE, 0.14)


func set_score(my_wins: int, foe_wins: int, wins_needed: int) -> void:
	($Pips as Label).text = "%s  ·  %s" % [_pips(my_wins, wins_needed), _pips(foe_wins, wins_needed)]


func set_timer(secs_left: float, sudden_death: bool) -> void:
	var s: int = maxi(0, ceili(secs_left))
	var lbl: Label = $Timer as Label
	lbl.text = "%d:%02d" % [s / 60, s % 60]
	lbl.modulate = Color(1.0, 0.35, 0.25, 1.0) if sudden_death else Color.WHITE


func set_incoming(on: bool) -> void:
	($Incoming as Control).visible = on


func show_banner(text: String, dur_s: float = 1.4) -> void:
	var b: Control = $Banner as Control
	($Banner/Label as Label).text = text
	b.visible = true
	b.pivot_offset = b.size * 0.5
	b.scale = Vector2(1.35, 1.35)
	_banner_left_s = dur_s
	create_tween().set_ignore_time_scale(true).tween_property(b, "scale", Vector2.ONE, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func step_real(dt: float, now_ms: float) -> void:
	for idx: int in 2:
		if _drain_vals[idx] > _hp_vals[idx]:
			_drain_vals[idx] = maxf(_hp_vals[idx], _drain_vals[idx] - DRAIN_SPEED * dt)
			var d: ProgressBar = ($P1/BarWrap/Drain if idx == 0 else $P2/BarWrap/Drain) as ProgressBar
			d.value = _drain_vals[idx]
	var inc: Control = $Incoming as Control
	if inc.visible:
		inc.modulate.a = 0.6 + 0.4 * sin(now_ms * 0.018)
	if _banner_left_s > 0.0:
		_banner_left_s = maxf(0.0, _banner_left_s - dt)
		if _banner_left_s <= 0.0:
			($Banner as Control).visible = false


func _pips(wins: int, needed: int) -> String:
	var out: String = ""
	for i: int in maxi(needed, 1):
		out += ("●" if i < wins else "○") + (" " if i + 1 < maxi(needed, 1) else "")
	return out
