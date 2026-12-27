shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

// An extra reflection of the light below the door, on the room side
// of this one fitting. Leave the original brass and china underneath.
uniform vec3 source;
uniform vec4 tint : source_color;
uniform float energy;
varying vec3 incident;
varying float inside;

void vertex() {
	incident = mat3(MODELVIEW_MATRIX) * (source - VERTEX);
	inside = 1.0 - step(0.0, VERTEX.z);
}

void fragment() {
	vec3 l = normalize(incident);
	float facing = max(dot(NORMAL, l), 0.0);
	float glint = pow(max(dot(NORMAL, normalize(l + VIEW)), 0.0), 26.0);
	ALBEDO = tint.rgb;
	ALPHA = inside * energy * (0.18 * facing + 0.9 * glint * smoothstep(0.0, 0.26, facing));
}
