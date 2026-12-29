// Drivable ground: soil, grass, concrete (T-064). Like `world_surface.gdshader`, but each pixel reads
// the detail along its main axis only: on flat ground the other two triplanar reads had no weight.
// The saved reads pay for real close-up detail (`ground_detail.png`: R pebbles, G grass, B concrete),
// so ground costs 5 texture reads instead of 7 and concrete 3 instead of 4.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform vec4 look_surface_0 : source_color;
global uniform vec4 look_surface_1 : source_color;
global uniform vec3 look_ground_detail;  // LookPalette.ground_detail: which channels the arena uses

// 0 = palette ground, 1 = palette concrete.
uniform int surface_slot : hint_range(0, 1) = 0;
uniform sampler2D noise : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 detail_mix = vec3(0.0);  // fixed channel weights; zero = the arena's
uniform float detail_scale = 0.2;
uniform float detail_strength = 0.9;
uniform float far_strength = 0.7;     // the same picture, turned and enlarged: hides the repeat
uniform float variation_strength = 0.35;
uniform float gradient_height = 3.0;
uniform float gradient_dark = 0.32;
uniform float roughness = 0.88;
// > 0: darker hardpan and pale wind-blown sand at two scales.
uniform float patch_strength = 0.0;
// Colour multiplier, weighted by vertex COLOR.a (the grass hill fades it out at its foot).
uniform vec3 tint = vec3(1.0);

const float BASE_LIGHT = 0.54;    // brightness the older noise gave the palette colours
const float SHARPEN_BIAS = -0.5;  // the 3D view is drawn below screen resolution on phones

varying vec3 world_pos;
varying vec3 world_normal;
varying float tint_w;
varying vec3 baked_ao;

void vertex() {
	baked_ao = COLOR.rgb;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint_w = COLOR.a;
}

void fragment() {
	vec3 side = abs(world_normal);
	vec2 uv = side.y > 0.6 ? world_pos.xz : (side.x > side.z ? world_pos.zy : world_pos.xy);
	vec3 weights = dot(detail_mix, vec3(1.0)) > 0.0 ? detail_mix : look_ground_detail;
	float near = dot(texture(detail, uv * detail_scale, SHARPEN_BIAS).rgb, weights);
	float wide = dot(texture(detail, vec2(uv.x * 0.8 + uv.y * 0.6, uv.y * 0.8 - uv.x * 0.6) * detail_scale * 0.23).rgb, weights);
	float big = texture(noise, world_pos.xz * 0.021).r;

	vec3 col = (surface_slot == 1 ? look_surface_1.rgb : look_surface_0.rgb) * mix(vec3(1.0), tint, tint_w);
	col *= BASE_LIGHT * mix(1.0, near * 2.0, detail_strength) * mix(1.0, wide * 2.0, far_strength);
	col *= mix(1.0 - variation_strength * 0.5, 1.0 + variation_strength * 0.5, big);
	float h = clamp(world_pos.y / gradient_height, 0.0, 1.0);
	col *= mix(1.0 - gradient_dark, 1.0, h * (1.0 - side.y * 0.6) + side.y * 0.6);
	if (patch_strength > 0.0) {
		// The noise is sRGB-encoded: ~0.18..0.44 after decoding; remap to 0..1.
		float macro = clamp((texture(noise, world_pos.xz * 0.013).r - 0.18) / 0.26, 0.0, 1.0);
		float meso = clamp((texture(noise, world_pos.xz * 0.052 + vec2(0.37, 0.11)).r - 0.18) / 0.26, 0.0, 1.0);
		float hard = smoothstep(0.52, 0.66, macro * 0.6 + meso * 0.4);
		float drift = smoothstep(0.62, 0.78, meso) * (1.0 - hard);
		col = mix(col, col * vec3(0.8, 0.66, 0.56), hard * patch_strength);
		col = mix(col, col * vec3(1.16, 1.12, 1.05), drift * patch_strength * 0.8);
	}
	col *= 1.0 + max(world_normal.y, 0.0) * 0.08;
	ALBEDO = col * baked_ao;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
}
