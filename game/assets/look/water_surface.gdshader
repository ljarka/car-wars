// Shallow water (ADR 0017, look round 2): murky, sun-glinting pond surface for the farm arena.
// Two scrolling taps of the shared detail noise perturb the normal (ripples); fresnel brightens
// grazing angles toward the sky colour; UV.x = normalised distance from the pond centre (set by
// `tools/assets/farm_kit`) fades the edge into the mud bank. Mobile-renderer friendly: no screen
// or depth textures, alpha blend only.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D detail : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 shallow_color : source_color = vec4(0.16, 0.3, 0.3, 1.0);
uniform vec4 deep_color : source_color = vec4(0.04, 0.15, 0.19, 1.0);
uniform vec4 sky_tint : source_color = vec4(0.72, 0.84, 0.94, 1.0);
uniform float ripple_scale = 0.35;
uniform float ripple_speed = 0.05;
uniform float ripple_strength = 0.35;
uniform float edge_alpha = 0.78;
uniform float centre_alpha = 0.96;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * ripple_speed;
	vec2 p = world_pos.xz * ripple_scale;
	float a = texture(detail, p + vec2(t, t * 0.6)).r;
	float b = texture(detail, p * 1.7 - vec2(t * 0.8, -t * 0.4)).r;
	vec2 n = (vec2(a, b) - 0.5) * 2.0 * ripple_strength;
	NORMAL = normalize(NORMAL + VIEW_MATRIX[0].xyz * n.x + VIEW_MATRIX[2].xyz * n.y);
	float depth = smoothstep(1.0, 0.25, UV.x);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, depth);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(col, sky_tint.rgb, clamp(fres * 0.9 + 0.12, 0.0, 1.0));
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ALPHA = mix(edge_alpha, centre_alpha, depth) * smoothstep(1.0, 0.9, UV.x) + fres * 0.1;
}
