// Shared terrain / prop surface (ADR 0016 item 1): triplanar CC0-style detail noise, per-slot
// palette colour from global uniforms (set by ArenaLook from the arena palette), large-scale
// variation and a height gradient so primitive and generated shapes read as rock / concrete /
// metal instead of boxes. Mobile-renderer friendly: 2 texture taps per axis, no screen effects.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform vec4 look_surface_0 : source_color;
global uniform vec4 look_surface_1 : source_color;
global uniform vec4 look_surface_2 : source_color;
global uniform vec4 look_surface_3 : source_color;
global uniform vec4 look_accent : source_color;

// 0..3 = palette surface, 4 = accent.
uniform int surface_slot : hint_range(0, 4) = 0;
uniform sampler2D detail : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float detail_scale = 0.18;
uniform float detail_strength = 0.75;
uniform float variation_scale = 0.021;
uniform float variation_strength = 0.35;
uniform float gradient_height = 3.0;
uniform float gradient_dark = 0.32;
uniform float roughness = 0.88;
uniform float stripe_every_m = 0.0;  // > 0: accent stripes along world X+Z (ramps, pads)

varying vec3 world_pos;
varying vec3 world_normal;

vec4 slot_color() {
	if (surface_slot == 1) return look_surface_1;
	if (surface_slot == 2) return look_surface_2;
	if (surface_slot == 3) return look_surface_3;
	if (surface_slot == 4) return look_accent;
	return look_surface_0;
}

float triplanar(vec3 p, vec3 n, float scale) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(detail, p.yz * scale).r * w.x
		+ texture(detail, p.xz * scale).r * w.y
		+ texture(detail, p.xy * scale).r * w.z;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = slot_color().rgb;
	float d = triplanar(world_pos, world_normal, detail_scale);
	float big = texture(detail, world_pos.xz * variation_scale).r;
	vec3 col = base * mix(1.0, d * 1.45, detail_strength);
	col *= mix(1.0 - variation_strength * 0.5, 1.0 + variation_strength * 0.5, big);
	float h = clamp(world_pos.y / gradient_height, 0.0, 1.0);
	col *= mix(1.0 - gradient_dark, 1.0, h * (1.0 - abs(world_normal.y) * 0.6) + abs(world_normal.y) * 0.6);
	if (stripe_every_m > 0.0) {
		float s = step(0.5, fract((world_pos.x + world_pos.z) / stripe_every_m));
		col = mix(col, look_accent.rgb * d * 1.3, s * 0.85);
	}
	// Slight top-face lift so plateaus and ramps read against walls under a low sun.
	col *= 1.0 + max(world_normal.y, 0.0) * 0.08;
	ALBEDO = col;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
}
