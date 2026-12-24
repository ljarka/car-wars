// Frozen lake (T-057, `IceZone`): blue ice with wind-blown snow patches, pale crack lines and a
// sky-tinted grazing sheen; UV.x = 0 centre .. 1 shore, where it melts into the snow. No depth or
// screen textures (mobile renderer).
shader_type spatial;
render_mode blend_mix, depth_draw_never;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.20, 0.42, 0.56);
uniform vec3 pale_color : source_color = vec3(0.50, 0.70, 0.80);
uniform vec3 snow_color : source_color = vec3(0.86, 0.91, 0.97);
uniform vec3 sheen_color : source_color = vec3(0.72, 0.85, 0.97);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Thin lines where a smooth noise crosses its mean.
float crack(vec2 p, float width) {
	float n = texture(noise_tex, p).r - 0.5;
	return 1.0 - smoothstep(0.0, width, abs(n));
}

void fragment() {
	vec2 p = world_pos.xz;
	float big = texture(noise_tex, p * 0.017).r;
	float mid = texture(noise_tex, p * 0.06 + 0.37).r;
	vec3 col = mix(deep_color, pale_color, smoothstep(0.3, 0.7, big * 0.6 + mid * 0.4));
	float lines = max(crack(p * 0.011 + 0.13, 0.012), crack(p * 0.019 + 0.61, 0.010) * 0.7);
	col = mix(col, snow_color, lines * 0.65);
	float drift = smoothstep(0.54, 0.68, texture(noise_tex, p * vec2(0.012, 0.028) + 0.8).r);
	col = mix(col, snow_color, drift * 0.55);
	float graze = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	col = mix(col, sheen_color, graze * 0.45);
	ALBEDO = col;
	ROUGHNESS = mix(0.16, 0.7, drift);
	SPECULAR = 0.5;
	ALPHA = 1.0 - smoothstep(0.90, 1.0, UV.x + (mid - 0.5) * 0.08);
}
