shader_type spatial;
render_mode specular_schlick_ggx;

// Silk-screen the exact door order, arrows and room names over a run of
// photographed blanks. Two transfers on one physical surface: the insert
// and its symbol. The historic letterpress is only a coverage mask.
uniform sampler2D rail : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D stencil : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 crop;
uniform vec2 trim;
uniform float unit;
uniform bool positive;
uniform bool pale_leaf;
uniform float backlight;

void fragment() {
	vec2 face_uv = vec2(UV.x, trim.x + UV.y * trim.y);
	vec3 enamel = texture(rail, face_uv).rgb;
	bool seal = UV.x < .197;
	vec2 from = vec2(.028, .146);
	vec2 span = vec2(.126, .708);
	if (!seal) {
		from.x = .245;
		span.x = .715;
	}
	vec2 uv = (UV - from) / span;
	// Keep the margins and never sample the rule separating the original
	// icon from its title (1.12 cell heights from the left).
	float left = seal ? .053*unit : 1.23*unit;
	float right = seal ? (positive ? 1.044 : 1.052)*unit : .997;
	vec2 key = vec2(mix(left, right, clamp(uv.x, 0., 1.)), clamp(uv.y, .002, .998));
	float ink = texture(stencil, crop.xy + key*crop.zw).g;
	float a = smoothstep(.37, .742, ink);
	if (seal && !positive) a = 1. - a;
	if (any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) a = 0.;
	bool light_ink = seal == pale_leaf;
	vec3 pigment = light_ink ? vec3(.997,.938,.802) : vec3(.009,.015,.039);
	if (OUTPUT_IS_SRGB) pigment = sqrt(pigment);
	// The lettering is printed UNDER the scratched acrylic.
	vec3 glaze = mix(enamel, pigment, a * .983);
	ALBEDO = glaze;
	EMISSION = glaze*backlight;
	ROUGHNESS = .396 + .11*a;
	METALLIC = .098;
}
