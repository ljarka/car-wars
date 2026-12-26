// Ground of Paradise Island (T-060): a flat grid lifted by the island's height map
// (`HeightmapGround`). Sand, wet sand at the waterline, grass where the mask says so, rock on the
// steep sides of the hill, and moving caustic light on the sea bed. Sand and rock colours come
// from the arena palette (`look_surface_0`, `look_surface_2`).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform vec4 look_surface_0 : source_color;
global uniform vec4 look_surface_2 : source_color;

uniform sampler2D height_map : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D mask : filter_linear_mipmap, repeat_disable;     // R grass, G trail, B occlusion
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;    // R sand, G grass, B rock
uniform sampler2D waves : filter_linear_mipmap, repeat_enable;
uniform float map_half_m = 96.0;
uniform float sea_level_m = -0.55;
uniform vec4 grass_color : source_color = vec4(0.20, 0.40, 0.09, 1.0);
uniform vec4 grass_dry_color : source_color = vec4(0.44, 0.52, 0.17, 1.0);

varying vec3 world_pos;
varying vec3 world_normal;
varying float sun_leak;     // light that waves scatter into shadows on the sea bed

float height_at(vec2 p) {
	return textureLod(height_map, (p + map_half_m + 0.5) / (2.0 * map_half_m + 1.0), 0.0).r;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world_pos.xz;
	world_pos.y = height_at(p);
	VERTEX.y = world_pos.y;
	vec2 e = vec2(1.0, 0.0);
	NORMAL = normalize(vec3(height_at(p - e.xy) - height_at(p + e.xy), 2.0, height_at(p - e.yx) - height_at(p + e.yx)));
	world_normal = NORMAL;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 m = texture(mask, (p + map_half_m + 0.5) / (2.0 * map_half_m + 1.0)).rgb;
	vec4 fine = texture(detail, p * 0.21);
	vec4 wide = texture(detail, vec2(p.y, -p.x) * 0.031);
	float big = wide.r * 0.6 + wide.b * 0.4;

	vec3 sand = look_surface_0.rgb * mix(0.62, 1.38, fine.r) * mix(0.80, 1.22, big);
	float blades = texture(detail, p * 0.47).g;
	vec3 grass = mix(grass_color.rgb, grass_dry_color.rgb, smoothstep(0.38, 0.62, wide.g * 0.5 + wide.r * 0.5));
	grass *= mix(0.45, 1.50, blades) * mix(0.75, 1.2, big);
	float cover = clamp(m.r - m.g * 0.85, 0.0, 1.0);
	float g = smoothstep(0.30, 0.55, cover + (blades - 0.45) * 0.7);
	vec3 col = mix(sand, grass, g);

	// Rock faces: triplanar on the two vertical planes.
	float steep = 1.0 - world_normal.y;
	float rocky = smoothstep(0.16, 0.34, steep + (fine.b - 0.5) * 0.12);
	if (rocky > 0.0) {
		vec2 w = abs(world_normal.xz) + 0.001;
		w /= w.x + w.y;
		float rk = texture(detail, world_pos.zy * vec2(0.16, 0.24)).b * w.x + texture(detail, world_pos.xy * vec2(0.16, 0.24)).b * w.y;
		// Beds of stone: bent layers with dark joints, big light and dark blocks, damp streaks.
		float bend = wide.b * 1.1 + 0.35 * sin(p.x * 0.23 + p.y * 0.19);
		float bed = fract(world_pos.y * 0.95 + bend);
		float joint = smoothstep(0.0, 0.10, bed) * smoothstep(1.0, 0.80, bed);
		float block = texture(detail, vec2(p.x + p.y, world_pos.y * 1.7) * 0.055).b;
		float streak = texture(detail, vec2(p.x - p.y, world_pos.y * 0.06) * 0.11).b;
		vec3 rock = look_surface_2.rgb * vec3(2.75, 2.25, 1.65) * mix(0.40, 1.70, rk) * mix(0.55, 1.0, joint)
				* mix(0.65, 1.40, block) * mix(0.75, 1.25, streak);
		rock = mix(rock, grass_color.rgb * 0.75 * mix(0.6, 1.3, blades), 0.55 * smoothstep(0.42, 0.60, wide.g + 0.25 * world_normal.y));
		col = mix(col, rock, rocky);
	}

	// Wet band where the waves run up, darker and glossier.
	float above = world_pos.y - sea_level_m;
	float wet = smoothstep(0.20, 0.05, above + (wide.r - 0.5) * 0.10);
	col *= mix(vec3(1.0), vec3(0.62, 0.58, 0.54), wet * (1.0 - smoothstep(-0.1, -0.7, above) * 0.55));

	sun_leak = smoothstep(0.0, -0.30, above) * 0.36;
	if (above < 0.0) {
		float a = texture(waves, p * 0.23 + TIME * vec2(0.021, 0.013)).b;
		float b = texture(waves, vec2(p.y, -p.x) * 0.27 + TIME * vec2(-0.017, 0.019)).b;
		float web = pow(clamp(1.0 - abs(a - b) * 4.2, 0.0, 1.0), 2.5);
		col *= 1.0 + web * 0.36 * smoothstep(0.0, -0.35, above) * smoothstep(-5.0, -1.0, above);
	}
	float shade = mix(m.b, 1.0, rocky * 0.7);      // the cliff is in the shade already
	ALBEDO = col * mix(1.0, shade, 0.95);
	ROUGHNESS = mix(mix(0.95, 0.88, g), 0.32, wet * step(0.0, above) * (1.0 - rocky * 0.5));
	SPECULAR = 0.3;
	AO = shade;
}

// Lambert and a cheap highlight; a shadow under water is filled with scattered sunlight.
void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0) * mix(ATTENUATION, 1.0, sun_leak);
	DIFFUSE_LIGHT += LIGHT_COLOR * lit / PI;
	float gloss = exp2(9.0 * (1.0 - ROUGHNESS) + 1.0);
	float glint = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), gloss) * (gloss + 8.0) / (8.0 * PI);
	SPECULAR_LIGHT += LIGHT_COLOR * lit * glint * SPECULAR_AMOUNT * 0.03;
}
