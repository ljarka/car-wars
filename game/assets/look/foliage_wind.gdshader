// Tropical plants of Paradise Island (T-060): vertex colours, two-sided leaves with sunlight
// shining through, and a trade wind. UV.x (from the Blender kit) says how far each point moves.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float wind_m = 0.34;
uniform float brightness = 1.0;

varying vec3 tint;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = origin.x * 0.13 + origin.z * 0.17;
	float gust = 0.6 + 0.4 * sin(TIME * 0.45 + phase * 0.7);
	float sway = sin(TIME * 1.25 + phase) * 0.6 + sin(TIME * 2.9 + wp.x * 0.9 + wp.z * 0.7) * 0.4;
	float flutter = sin(TIME * 6.3 + wp.x * 2.3 + wp.y * 1.9 + wp.z * 2.7) * 0.10;
	vec3 push = vec3(0.80, 0.0, 0.60) * (sway * gust + 0.35) + vec3(0.0, flutter - 0.12 * gust, 0.0);
	// World-space push brought back to the model's frame (kits are only turned and scaled).
	VERTEX += (transpose(mat3(MODEL_MATRIX)) * push) * wind_m * UV.x * UV.x;
	tint = COLOR.rgb;
}

void fragment() {
	ALBEDO = tint * brightness;
	ROUGHNESS = 0.62;
	SPECULAR = 0.28;
	BACKLIGHT = tint * vec3(0.85, 1.0, 0.35) * smoothstep(0.10, 0.45, UV.x) * 0.9;
}
