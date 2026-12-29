// Contact shadow quad under a car (T-069, `contact_shadow.gd`): black, one texture read, no light.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;

uniform sampler2D blob : hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform float darkness = 0.8;
instance uniform float strength = 1.0;

// Moved this far towards the camera (m), so that roads and small bumps do not cut the flat quad.
const float LIFT_M = 0.12;

void vertex() {
	vec3 at_view = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = at_view * (1.0 - LIFT_M / max(length(at_view), 1.0));
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = texture(blob, UV).a * darkness * strength;
}
