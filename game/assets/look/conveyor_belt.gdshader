// Conveyor belt surface (T-035): dark rubber slats with yellow chevrons that point and scroll the
// way the belt moves (local -Z). Visual only (TIME): the sim pushes cars from `ConveyorBelt`.
// `speed` is set from `driving.conveyor_speed_mps`; `half_width` from the prefab size.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform float speed = 8.0;
uniform float half_width = 1.8;
uniform float chevron_pitch = 2.4;
uniform float slat_pitch = 0.45;
uniform vec4 rubber : source_color = vec4(0.07, 0.07, 0.08, 1.0);
uniform vec4 chevron : source_color = vec4(0.98, 0.72, 0.08, 1.0);

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float z = local_pos.z + TIME * speed;
	float across = abs(local_pos.x) / half_width;
	// Tip at the centre line, furthest toward -Z: constant phase along z - k * |x|.
	float phase = fract((z - across * 1.1) / chevron_pitch);
	float chev = step(phase, 0.22) * step(across, 0.78);
	float slat = smoothstep(0.0, 0.06, fract(z / slat_pitch)) * 0.35 + 0.65;
	ALBEDO = mix(rubber.rgb * slat, chevron.rgb, chev);
	ROUGHNESS = mix(0.85, 0.55, chev);
	EMISSION = chevron.rgb * chev * 0.15;
}
