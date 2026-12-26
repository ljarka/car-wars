// Waterfall sheet (T-060): UV.x across, UV.y metres along the flow. Stretched foam lace falls
// faster than it spreads; soft ragged sides; clear at the spring, white at the foot. The sun
// stands behind the hill and shines through the sheet (`BACKLIGHT`, no shadows).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D waves : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec4 water_color : source_color = vec4(0.42, 0.72, 0.78, 1.0);
uniform float length_m = 10.0;        // set by `waterfall.gd`

void fragment() {
	float along = UV.y / length_m;
	float a = texture(waves, vec2(UV.x * 0.55, UV.y * 0.055 - TIME * 0.42)).a;
	float b = texture(waves, vec2(UV.x * 1.10 + 0.37, UV.y * 0.095 - TIME * 0.61)).a;
	float streak = a * 0.6 + b * 0.6;
	float falling = smoothstep(0.14, 0.36, along);
	float foot = smoothstep(0.72, 1.0, along);
	float white = smoothstep(0.34, 0.80, streak + falling * 0.26 + foot * 0.45);
	float side = smoothstep(0.0, 0.16, UV.x - 0.10 * b) * smoothstep(0.0, 0.16, 1.0 - UV.x - 0.10 * a);
	ALBEDO = mix(water_color.rgb, vec3(0.97, 0.99, 1.0), white);
	BACKLIGHT = vec3(0.55 + 0.25 * white);
	ROUGHNESS = mix(0.08, 0.7, white);
	SPECULAR = 0.4;
	ALPHA = side * smoothstep(0.0, 0.17, along) * mix(0.45 + 0.15 * falling, 0.96, white) * (1.0 - 0.8 * smoothstep(0.93, 1.0, along + 0.05 * a));
}
