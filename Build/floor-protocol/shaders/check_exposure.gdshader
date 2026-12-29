shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D film : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lamp = 0.0;
uniform float lateral = 0.0;
uniform float eye = 0.0;
uniform float residual = 0.0;
uniform float phase = 0.0;

vec3 expose(vec2 uv, float center, float sx, float baseline) {
	// All of the figures come from the same negative. Fall off into
	// clear emulsion rather than stretch a sleeve onto the next pane.
	vec2 p = vec2(0.5 + (uv.x - center) * sx, uv.y * 1.088 + baseline);
	float edge = smoothstep(0.416, 0.5, abs(p.x - 0.5));
	vec3 grain = texture(film, vec2(0.043 + 0.038 * uv.x, uv.y)).rgb;
	return mix(texture(film, p).rgb, grain, edge);
}

void fragment() {
	// The near print answers a sideways movement; the second one does not.
	// It is at the standing datum even when the visitor kneels.
	vec3 contact_a = expose(UV, 0.391 + lateral, 2.07, 0.046 - eye);
	vec3 witness = expose(UV, 0.644 + 0.004 * sin(phase), -2.153, -0.052 + 0.009 * sin(1.814 * phase));
	vec3 face = mix(contact_a, min(contact_a, witness), residual);
	float mask = 1.0 - 0.57 * pow(2.0 * abs(UV.x - 0.5), 3.0);
	mask *= 0.83 + 0.17 * sin(UV.y * 3.141593);
	ALBEDO = face * mask * vec3(1.0, 0.886, 0.751) * lamp;
}
