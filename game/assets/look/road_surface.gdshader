shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec3 base_color : source_color = vec3(0.42, 0.32, 0.21);
uniform vec3 worn_color : source_color = vec3(0.56, 0.45, 0.31);
uniform vec3 crack_color : source_color = vec3(0.14, 0.11, 0.08);
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail_tex : repeat_enable, filter_linear_mipmap_anisotropic;  // ground_detail.png (T-064)
uniform vec3 detail_mix = vec3(1.0, 0.0, 0.0);
uniform float wear_amount : hint_range(0.0, 1.0) = 0.65;
uniform float crack_strength : hint_range(0.0, 1.0) = 0.45;
uniform float roughness_val : hint_range(0.4, 1.0) = 0.95;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n1 = texture(noise_tex, world_pos.xz * 0.048).r;
	float n2 = texture(noise_tex, world_pos.xz * 0.21 + vec2(0.37, 0.19)).r;
	float n3 = dot(texture(detail_tex, world_pos.xz * 0.2, -0.5).rgb, detail_mix);

	// Ragged feathered edges: noise eats into the strip borders so roads never look like rectangles.
	float ex = min(UV.x, 1.0 - UV.x);
	float ey = min(UV.y, 1.0 - UV.y);
	float border = min(ex, ey);
	float grit = (n1 * 0.55 + n2 * 0.45 - 0.48) * 0.28 * wear_amount;
	float edge_mask = smoothstep(0.02, 0.19, border + grit);

	// Worn-through patches where sand/grass/concrete pokes back through damaged road surface.
	float hole_noise = n1 * 0.65 + n2 * 0.35;
	float patch_mask = smoothstep(0.18 * wear_amount, 0.18 * wear_amount + 0.22, hole_noise);

	// Branching cracks / eroded ruts.
	float crack_line = 1.0 - smoothstep(0.0, 0.055, abs(n2 - 0.5) + abs(n1 - 0.48) * 0.3);
	float cracks = clamp(crack_line * 0.8, 0.0, 1.0);

	// Subtle worn tire ruts along the strip.
	float rut = exp(-pow((abs(UV.x - 0.5) - 0.22) * 8.5, 2.0)) * 0.18;

	vec3 col = mix(base_color, worn_color, clamp(n1 * 0.6 + n3 * 0.4, 0.0, 1.0));
	col *= mix(1.0, n3 * 2.0, 0.7);
	col = mix(col, crack_color, rut + cracks * crack_strength);

	ALBEDO = col;
	ROUGHNESS = clamp(roughness_val - cracks * 0.08 + n3 * 0.05, 0.45, 1.0);
	SPECULAR = 0.12;
	ALPHA = clamp(edge_mask * patch_mask * 0.90, 0.0, 0.90);
}
