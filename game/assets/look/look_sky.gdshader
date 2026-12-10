// Arena sky (T-038): the same gradient + sun glow as Godot's ProceduralSkyMaterial (colours from
// the arena LookPalette), plus an optional painted horizon panorama sampled by view direction.
// The sky is drawn behind everything anyway, so the panorama costs one texture fetch: no extra
// geometry, no overdraw. Left out of the radiance cubemap so ambient light stays unchanged.
shader_type sky;

uniform vec4 sky_top_color : source_color = vec4(0.25, 0.45, 0.78, 1.0);
uniform vec4 sky_horizon_color : source_color = vec4(0.85, 0.78, 0.68, 1.0);
uniform float sky_curve = 0.12;
uniform vec4 ground_bottom_color : source_color = vec4(0.25, 0.2, 0.16, 1.0);
uniform vec4 ground_horizon_color : source_color = vec4(0.62, 0.5, 0.4, 1.0);
uniform float ground_curve = 0.02;
uniform float sun_angle_max = 0.349; // 20 degrees
uniform float sun_curve = 0.08;

uniform bool skyline_enabled = false;
uniform sampler2D skyline : source_color, filter_linear_mipmap, repeat_enable;
uniform float skyline_base = -0.0175;  // radians: elevation of the texture's bottom row
uniform float skyline_span = 0.70;     // radians covered by the texture's height
uniform float skyline_turn = 0.0;      // 0..1 rotation around the arena
uniform vec4 skyline_haze_color : source_color = vec4(0.82, 0.86, 0.9, 1.0);
uniform float skyline_haze = 0.15;

void sky() {
	float v_angle = acos(clamp(EYEDIR.y, -1.0, 1.0));
	float c = 1.0 - v_angle / (PI * 0.5);
	vec3 sky = mix(sky_horizon_color.rgb, sky_top_color.rgb,
			clamp(1.0 - pow(1.0 - c, 1.0 / sky_curve), 0.0, 1.0));
	if (LIGHT0_ENABLED) {
		float sun_angle = acos(clamp(dot(LIGHT0_DIRECTION, EYEDIR), -1.0, 1.0));
		if (sun_angle < LIGHT0_SIZE) {
			sky = LIGHT0_COLOR * LIGHT0_ENERGY;
		} else if (sun_angle < sun_angle_max) {
			float c2 = (sun_angle - LIGHT0_SIZE) / (sun_angle_max - LIGHT0_SIZE);
			sky = mix(LIGHT0_COLOR * LIGHT0_ENERGY, sky,
					clamp(1.0 - pow(1.0 - c2, 1.0 / sun_curve), 0.0, 1.0));
		}
	}
	float g = (v_angle - PI * 0.5) / (PI * 0.5);
	vec3 ground = mix(ground_horizon_color.rgb, ground_bottom_color.rgb,
			clamp(1.0 - pow(1.0 - g, 1.0 / ground_curve), 0.0, 1.0));
	vec3 col = mix(ground, sky, step(0.0, EYEDIR.y));
	if (skyline_enabled && !AT_CUBEMAP_PASS) {
		float elev = asin(clamp(EYEDIR.y, -1.0, 1.0));
		float v = 1.0 - (elev - skyline_base) / skyline_span;
		if (v >= 0.0 && v <= 1.0) {
			float u = fract(atan(EYEDIR.x, EYEDIR.z) / TAU + 0.5 + skyline_turn);
			vec4 s = texture(skyline, vec2(u, v));
			col = mix(col, mix(s.rgb, skyline_haze_color.rgb, skyline_haze), s.a);
		}
	}
	COLOR = col;
}
