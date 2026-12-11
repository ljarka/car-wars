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
// > 0: sedimentary strata bands every N metres of world height (sandstone mesas, canyon walls).
uniform float strata_every_m = 0.0;
uniform float strata_strength = 0.0;
// > 0: desert floor patches — darker cracked hardpan and pale wind-blown sand at two scales.
uniform float patch_strength = 0.0;
// T-045: per-material colour multiplier on the palette slot (grass hill: lusher than the ground),
// weighted by vertex COLOR.a (1 on meshes without colours; the hill fades it out at its foot).
uniform vec3 tint = vec3(1.0);

varying vec3 world_pos;
varying vec3 world_normal;
varying float tint_w;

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

// Baked AO from the Blender generators (T-038); meshes without vertex colours read white.
varying vec3 baked_ao;

void vertex() {
	baked_ao = COLOR.rgb;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint_w = COLOR.a;
}

void fragment() {
	vec3 base = slot_color().rgb * mix(vec3(1.0), tint, tint_w);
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
	if (strata_every_m > 0.0) {
		float wobble = (texture(detail, world_pos.xz * 0.013).r - 0.5) * strata_every_m * 1.6;
		float y = (world_pos.y + wobble) / strata_every_m;
		float band = fract(y);
		float layer = floor(y);
		float tone = fract(sin(layer * 12.9898) * 43758.5453);  // per-layer hue / value
		vec3 pale = mix(col, vec3(dot(col, vec3(0.33))) * vec3(1.18, 1.08, 0.95), 0.55);
		vec3 deep = col * vec3(0.78, 0.6, 0.52);
		vec3 strata = mix(deep, pale, smoothstep(0.25, 0.75, tone));
		strata *= mix(0.82, 1.06, smoothstep(0.0, 0.18, band) * smoothstep(1.0, 0.82, band));
		col = mix(col, strata, strata_strength * (1.0 - abs(world_normal.y) * 0.75));
	}
	if (patch_strength > 0.0) {
		// The detail texture is sRGB-encoded noise: ~0.18..0.44 after decoding; remap to 0..1.
		float macro = clamp((texture(detail, world_pos.xz * 0.013).r - 0.18) / 0.26, 0.0, 1.0);
		float meso = clamp((texture(detail, world_pos.xz * 0.052 + vec2(0.37, 0.11)).r - 0.18) / 0.26, 0.0, 1.0);
		float fine = clamp((texture(detail, world_pos.xz * 0.9 + vec2(0.71, 0.29)).r - 0.18) / 0.26, 0.0, 1.0);
		float hard = smoothstep(0.52, 0.66, macro * 0.6 + meso * 0.4);
		float drift = smoothstep(0.62, 0.78, meso) * (1.0 - hard);
		float pebbles = smoothstep(0.12, 0.03, fine);
		col = mix(col, col * vec3(0.8, 0.66, 0.56), hard * patch_strength);
		col = mix(col, col * vec3(1.16, 1.12, 1.05), drift * patch_strength * 0.8);
		col = mix(col, col * vec3(0.55, 0.45, 0.4), pebbles * patch_strength * 0.6);
	}
	// Slight top-face lift so plateaus and ramps read against walls under a low sun.
	col *= 1.0 + max(world_normal.y, 0.0) * 0.08;
	ALBEDO = col * baked_ao;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
}
