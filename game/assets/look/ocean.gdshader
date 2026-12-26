// Realistic sea for Paradise Island (T-060), made for the mobile renderer: no screen or depth
// texture. The island's height map gives the water depth at every pixel, so the lagoon goes from
// clear over white sand through turquoise to deep blue, and foam runs up the beach and breaks on
// the reef. `ocean_waves.png` is a tileable patch of a simulated wind sea (RG slope, B height,
// A foam lace); three scrolling taps of it make the ripples, a fourth, very wide one makes wind
// patches on the open sea, and a slow bend of the coordinates keeps the tiles from lining up.
// Sky reflection and sun glitter come from the engine's own lighting (low roughness, water F0).
// The surface takes no shadows: water scatters light, so a shadow is seen on the sea bed through
// it, soft and fading with depth, instead of twice.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D waves : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform float map_half_m = 96.0;
uniform float deep_m = 9.0;             // depth outside the height map
uniform float reef_radius_m = 87.0;
uniform float fall_z_m = 14.2;          // where the two waterfalls hit the pools
uniform vec4 lagoon_color : source_color = vec4(0.03, 0.60, 0.62, 1.0);
uniform vec4 sea_color : source_color = vec4(0.01, 0.30, 0.44, 1.0);
uniform vec4 deep_color : source_color = vec4(0.004, 0.105, 0.235, 1.0);
uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform float swell_m = 0.22;           // wave height outside the reef
uniform float tide_m = 0.05;            // slow run-up on the beach

varying vec3 world_pos;
varying vec2 swell_slope;

float ground_at(vec2 p) {
	vec2 uv = (p + map_half_m + 0.5) / (2.0 * map_half_m + 1.0);
	float edge = max(abs(p.x), abs(p.y));
	return edge > map_half_m ? -deep_m : textureLod(height_map, uv, 0.0).r;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world_pos.xz;
	float r = length(p);
	float open = smoothstep(78.0, 100.0, r) * smoothstep(420.0, 160.0, r);
	float amp = swell_m * open;
	// Three long swells rolling in from the open sea.
	vec2 d1 = vec2(0.80, 0.60);
	vec2 d2 = vec2(0.28, 0.96);
	vec2 d3 = vec2(0.99, -0.12);
	vec3 ph = vec3(dot(p, d1) * 0.31 - TIME * 1.55, dot(p, d2) * 0.23 - TIME * 1.30,
			dot(p, d3) * 0.47 - TIME * 1.95);
	vec3 s = sin(ph);
	vec3 c = cos(ph);
	float tide = tide_m * sin(TIME * 0.62) * smoothstep(38.0, 48.0, r);
	VERTEX.y += amp * dot(s, vec3(0.5, 0.35, 0.2)) + tide;
	swell_slope = amp * (d1 * c.x * 0.31 * 0.5 + d2 * c.y * 0.23 * 0.35 + d3 * c.z * 0.47 * 0.2);
	world_pos.y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	// The sea runs on to the horizon, far behind the camera's far plane: hold it just inside.
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	POSITION.z = max(POSITION.z, POSITION.w * 1e-6);
}

void fragment() {
	vec2 p = world_pos.xz;
	float r = length(p);
	float dist = length(VERTEX);
	float depth = max(world_pos.y - ground_at(p), 0.0);
	float open = smoothstep(80.0, 104.0, r);
	float beach = smoothstep(40.0, 50.0, r);                    // 0 in the inland pools

	// Bent coordinates; wind patches on the open sea only.
	vec2 q = p + (vec2(sin(p.y * 0.031 + 1.3), sin(p.x * 0.027)) * 5.0
			+ vec2(sin(p.x * 0.0083 + p.y * 0.0117), sin(p.y * 0.0071 - p.x * 0.0131 + 2.0)) * 20.0);
	float gust = mix(0.5, texture(waves, vec2(q.x * 0.39 - q.y * 0.92, q.y * 0.39 + q.x * 0.92) * 0.0019 + TIME * 0.0011).b, open);
	float wind = mix(1.0, smoothstep(0.22, 0.78, gust) * 1.1 + 0.35, open);

	vec4 w1 = texture(waves, q * 0.043 + TIME * vec2(-0.017, -0.012));
	vec4 w2 = texture(waves, vec2(q.x * 0.8 + q.y * 0.6, q.y * 0.8 - q.x * 0.6) * 0.117 + TIME * vec2(-0.031, 0.012));
	vec4 w3 = texture(waves, vec2(q.y + q.x * 0.31, q.y * 0.31 - q.x) * 0.0119 + TIME * vec2(0.004, -0.006));
	float near = 1.0 / (1.0 + dist * 0.012);
	vec2 slope = ((w1.rg - 0.5) * mix(0.32, 0.95, open) * near + (w2.rg - 0.5) * mix(0.30, 0.55, open) * near * near
			+ (w3.rg - 0.5) * mix(0.10, 0.55, open)) * wind + swell_slope;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)), 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - facing, 5.0);

	// Light absorbed on the way down and back: sand shows through, then turquoise, then blue.
	vec3 body = mix(lagoon_color.rgb, sea_color.rgb, smoothstep(0.7, 3.2, depth));
	body = mix(body, deep_color.rgb, smoothstep(2.8, 8.0, depth));
	body *= 0.86 + 0.42 * (w1.b * mix(0.6, 0.6 * near, open) + w3.b * 0.4 + (gust - 0.5) * 0.5);                 // light through the wave crests
	float clarity = exp(-depth * 1.9);

	// Foam: the thin line at the sand, breakers running to the shore, surf on the reef, waterfalls.
	float lace = w2.a * 0.65 + w1.a * 0.5;
	float edge = smoothstep(0.075, 0.0, depth - 0.05 * lace);
	float run = fract(TIME * 0.10 + depth * 1.75 + w3.b * 1.3);
	float crest = smoothstep(0.0, 0.10, run) * smoothstep(0.55, 0.10, run);
	float breaker = crest * smoothstep(0.80, 0.20, depth) * smoothstep(0.30, 0.70, lace + crest * 0.32);
	float roll = 0.55 + 0.45 * sin(TIME * 0.8 + w3.b * 14.0 + p.x * 0.05);
	float reef = exp(-pow((r - reef_radius_m) / (2.0 + 2.0 * roll), 2.0));
	float surf = reef * smoothstep(0.72 - 0.34 * roll, 1.05, lace + 0.25 * reef);
	float caps = open * smoothstep(0.80, 1.05, w1.a * 0.75 + w3.a * 0.45) * 0.55 * near;
	vec2 hit = vec2(p.x * 0.62, abs(p.y) - fall_z_m);
	float away = length(hit);
	float ring = 0.5 + 0.5 * sin(away * 3.4 - TIME * 4.2 + lace * 3.0);     // foam pushed outwards
	float fall = max(exp(-away * away * 0.17) * (0.62 + 0.9 * lace),
			exp(-away * 0.36) * smoothstep(0.35, 0.80, lace + ring * 0.30)) * (1.0 - beach);
	float foam = max(edge * mix(0.45, 0.9, lace), breaker * 0.85) * beach;
	foam = clamp(max(max(foam, surf), max(caps, fall)) + edge * 0.15, 0.0, 1.0);

	ALBEDO = mix(body, foam_color.rgb, foam);
	ROUGHNESS = mix(clamp(0.05 + dist * 0.0009, 0.05, 0.24), 0.85, foam);
	SPECULAR = 0.36;
	METALLIC = 0.0;
	ALPHA = max(max(1.0 - clarity * 0.94, fresnel), foam) * smoothstep(0.0, 0.02, depth);
}
