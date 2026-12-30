shader_type spatial;
render_mode unshaded, cull_disabled;

// This monitor has a dedicated glass insert on an ImageGen 3 × 3 sheet.
// Stay within the two amber phosphor cells, including their 4 px safety margins.
uniform sampler2D phosphor : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float clock = 0.;
uniform float contact = 1.;
uniform float dimmer = 1.;

void fragment() {
	vec2 tube = (UV*1254. - vec2(422.)) / 410.;
	float sweep = fract(clock * (76./120.) - tube.x);
	float hot = exp(-6.*sweep);
	float scan = 1. - .123 * cos(tube.y * 540.) * (1. - smoothstep(.001,.009,fwidth(tube.y)));
	vec3 living = texture(phosphor, UV).rgb;
	vec3 held = texture(phosphor, UV+vec2(1./3.,0.)).rgb;
	vec3 ink = mix(held,living,smoothstep(.07,.89,contact));
	float beam = 1. + hot * .742 * smoothstep(.295,.43,tube.y) * (1. - smoothstep(.59,.773,tube.y));
	ALBEDO = ink * (dimmer * 1.467 * scan * beam) + vec3(.008,.005,.004);
}
