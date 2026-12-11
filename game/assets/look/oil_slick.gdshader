// Oil slick puddle (T-049, `OilSlick`): glossy black, thin rainbow sheen ring near the edge;
// UV.x = radial distance 0 (centre) .. 1 (edge) for the sheen and the soft edge fade.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
void fragment() {
	float r = UV.x;
	// Thin rainbow sheen ring near the edge, glossy black body.
	vec3 sheen = 0.5 + 0.5 * cos(6.2831 * (vec3(0.0, 0.33, 0.67) + r * 2.4));
	float ring = smoothstep(0.55, 0.8, r) * (1.0 - smoothstep(0.85, 1.0, r));
	ALBEDO = mix(vec3(0.012, 0.012, 0.014), sheen * 0.22, ring * 0.6);
	METALLIC = 0.0;
	ROUGHNESS = 0.14;
	SPECULAR = 0.3;   // glossy but dark: brighter read as water
	ALPHA = 0.94 * (1.0 - smoothstep(0.88, 1.0, r));
}
