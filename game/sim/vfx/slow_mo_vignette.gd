## Slow-mo screen vignette (T-012): a full-screen dark warm edge that fades in, holds and fades out
## over a slow-mo window on **real time** (`set_ignore_time_scale`). Owned by `SlowMoDirector`;
## never takes input. Public: `pulse(strength 0..1, duration_ms)`, `clear()`, `strength()`,
## `SHADER` (pre-warmed by `VfxPrewarm`).
class_name SlowMoVignette
extends CanvasLayer

const LAYER: int = 40
const FADE_IN_S: float = 0.08
const FADE_OUT_S: float = 0.3
const SHADER_CODE: String = """
shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.12, 0.04, 0.0, 1.0);
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d * vec2(1.25, 1.0));
	float edge = smoothstep(0.32, 0.78, r);
	COLOR = vec4(tint.rgb, edge * strength);
}
"""

static var SHADER: Shader = null

var _rect: ColorRect = null
var _mat: ShaderMaterial = null
var _tween: Tween = null


static func shader() -> Shader:
	if SHADER == null:
		SHADER = Shader.new()
		SHADER.code = SHADER_CODE
	return SHADER


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_mat = ShaderMaterial.new()
	_mat.shader = shader()
	_mat.set_shader_parameter("strength", 0.0)
	_rect = ColorRect.new()
	_rect.name = "Rect"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)


func _exit_tree() -> void:
	_kill()
	SHADER = null


func pulse(p_strength: float, duration_ms: int) -> void:
	if _rect == null:
		return
	_kill()
	_rect.visible = true
	var hold_s: float = maxf(0.0, float(duration_ms) / 1000.0 - FADE_IN_S - FADE_OUT_S)
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_method(_set_strength, strength(), clampf(p_strength, 0.0, 1.0), FADE_IN_S)
	_tween.tween_interval(hold_s)
	_tween.tween_method(_set_strength, clampf(p_strength, 0.0, 1.0), 0.0, FADE_OUT_S)
	_tween.tween_callback(func() -> void: _rect.visible = false)


## Fades out what is showing (slow-mo cancelled early).
func clear() -> void:
	if _rect == null or not _rect.visible:
		return
	_kill()
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_method(_set_strength, strength(), 0.0, FADE_OUT_S)
	_tween.tween_callback(func() -> void: _rect.visible = false)


func strength() -> float:
	return float(_mat.get_shader_parameter("strength")) if _mat != null else 0.0


func _set_strength(v: float) -> void:
	_mat.set_shader_parameter("strength", v)


func _kill() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
