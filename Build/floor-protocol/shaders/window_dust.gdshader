shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 light_tint : source_color;
uniform float strength;
varying float glint;

void vertex() {
	float seed = float(INSTANCE_ID);
	float t = seed * 37.52 + TIME * (0.35 + fract(seed * 0.39) * 0.42);
	vec3 drift = vec3(0.084 * sin(t), 0.11 * cos(t * 0.69), 0.063 * sin(t * 1.18));
	vec3 pos = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + drift, 1.0)).xyz;
	float d = length(pos);
	float size = 0.005 + 0.007 * fract(seed * 0.73);
	glint = smoothstep(0.5, 1.0, d) * (1.0 - smoothstep(3.0, 7.5, d));
	glint *= 0.28 * smoothstep(-0.54, 1.0, sin(t * 1.45));
	POSITION = PROJECTION_MATRIX * vec4(pos + VERTEX * size, 1.0);
}

void fragment() {
	ALBEDO = light_tint.rgb;
	ALPHA = strength * glint * (1.0 - smoothstep(0.0, 0.5, length(UV - 0.5)));
}
