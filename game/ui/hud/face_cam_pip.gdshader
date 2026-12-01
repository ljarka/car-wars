shader_type canvas_item;

// Circular retro-styled Face-Cam PiP shader (ADR 0020, ADR 0016).
uniform vec4 ring_color : source_color = vec4(0.95, 0.45, 0.10, 1.0);
uniform float ring_width : hint_range(0.02, 0.15) = 0.068;
uniform float retro_strength : hint_range(0.0, 1.0) = 0.45;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float roll_rad = 0.0;
uniform float has_feed = 1.0;
uniform float time_s = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered);
	float outer_r = 0.485;
	float inner_r = outer_r - ring_width;
	float aa = 0.014;

	float circle_alpha = 1.0 - smoothstep(outer_r - aa, outer_r, dist);
	if (circle_alpha <= 0.001) {
		discard;
	}

	// Keep face upright regardless of phone tilt (a rotated inscribed circle stays inside [0, 1]).
	float c = cos(roll_rad);
	float s = sin(roll_rad);
	vec2 rot_uv = mat2(vec2(c, -s), vec2(s, c)) * centered + vec2(0.5);
	vec3 cam = texture(TEXTURE, clamp(rot_uv, vec2(0.0), vec2(1.0))).rgb;

	// Subtle 1970s warm desert grade + CRT scanlines + radial vignette.
	float luma = dot(cam, vec3(0.299, 0.587, 0.114));
	vec3 warm = mix(cam, vec3(luma * 1.12, luma * 0.96, luma * 0.78), 0.35 * retro_strength);
	float scan = 1.0 - (0.12 * retro_strength) * (0.5 + 0.5 * sin(UV.y * 110.0));
	float vig = 1.0 - smoothstep(inner_r * 0.55, inner_r, dist) * (0.42 * retro_strength);
	vec3 feed_col = warm * scan * vig;

	// Static fallback when no live camera frame is present.
	float grain = hash21(floor(UV * 48.0) + floor(time_s * 12.0));
	vec3 static_col = mix(vec3(0.14, 0.09, 0.06), vec3(0.32, 0.22, 0.15), grain * 0.65);
	vec3 content = mix(static_col, feed_col, clamp(has_feed, 0.0, 1.0));

	// Brief red/static impact flash on hit_confirmed.
	if (hit_flash > 0.001) {
		float hit_noise = hash21(floor(UV * 64.0) + time_s * 30.0);
		vec3 flash_col = mix(vec3(1.0, 0.22, 0.08), vec3(1.0, 0.85, 0.6), hit_noise * 0.35);
		content = mix(content, flash_col, hit_flash * 0.65);
	}

	// Crisp colored ring + thin dark inner bezel.
	float bezel_mask = smoothstep(inner_r - 0.018, inner_r - 0.004, dist)
		* (1.0 - smoothstep(inner_r - 0.002, inner_r + 0.006, dist));
	float ring_mask = smoothstep(inner_r - 0.004, inner_r + 0.008, dist);
	vec3 final_rgb = mix(content, vec3(0.08, 0.04, 0.02), bezel_mask * 0.85);
	vec3 ring_lit = ring_color.rgb * (0.88 + 0.16 * (1.0 - UV.y));
	final_rgb = mix(final_rgb, ring_lit, ring_mask);

	COLOR = vec4(final_rgb, circle_alpha);
}
