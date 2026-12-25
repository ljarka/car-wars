// Rocks of Paradise Island (T-060): boulders, arch, sea stacks. Triplanar rock detail in the
// palette's rock colour, vertical weather streaks, moss on top faces, a dark wet band at the sea.
// Meshes with vertex colours (tree crowns on the stacks) use `foliage_wind` instead.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform vec4 look_surface_2 : source_color;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;    // B rock, G grass
uniform float detail_scale = 0.17;
uniform float sea_level_m = -0.55;
uniform vec4 moss_color : source_color = vec4(0.26, 0.38, 0.11, 1.0);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = pow(abs(world_normal), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 q = world_pos * detail_scale;
	vec3 t = texture(detail, q.zy).rgb * w.x + texture(detail, q.xz).rgb * w.y + texture(detail, q.xy).rgb * w.z;
	float streak = texture(detail, vec2(world_pos.x + world_pos.z, world_pos.y * 0.07) * 0.09).b;
	vec3 col = look_surface_2.rgb * mix(0.42, 1.65, t.b) * mix(0.72, 1.22, streak);
	float above = world_pos.y - sea_level_m;
	float moss = smoothstep(0.35, 0.75, world_normal.y + (t.g - 0.45) * 1.1 + (streak - 0.5) * 0.6) * smoothstep(0.7, 1.8, above);
	col = mix(col, moss_color.rgb * mix(0.55, 1.35, t.g), moss * 0.85);
	float wet = smoothstep(0.75, 0.15, above + (t.b - 0.5) * 0.7);
	ALBEDO = col * mix(1.0, 0.42, wet);
	ROUGHNESS = mix(0.92, 0.38, wet);
	SPECULAR = 0.35;
}
