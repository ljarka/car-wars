// Seagull (T-060): white bird with dark wing tips; flaps in bursts, glides in between.
// UV.x = distance from the body along the wing.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

void vertex() {
	float phase = float(INSTANCE_ID) * 2.4;
	float burst = smoothstep(-0.2, 0.5, sin(TIME * 0.55 + phase));
	float beat = sin(TIME * 11.0 + phase) * burst * 0.34 + 0.10;
	VERTEX.y += UV.x * UV.x * beat;
}

void fragment() {
	ALBEDO = mix(vec3(0.90, 0.91, 0.93), vec3(0.10, 0.10, 0.12), smoothstep(0.78, 0.92, UV.x));
	ROUGHNESS = 0.9;
}
