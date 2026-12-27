shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D swatches : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec2 sight;

void vertex() {
	// The opposite end of the viewer is set a little behind the glass.
	// Camera-relative parallax also works in CCTV and split viewports.
	vec3 to_camera = transpose(mat3(MODELVIEW_MATRIX)) * -MODELVIEW_MATRIX[3].xyz;
	sight = normalize(to_camera).xy;
}

void fragment() {
	vec2 p = UV * 2. - 1.;
	vec3 patina = texture(swatches, .51 + .48 * UV).rgb;
	if (COLOR.r > .95) {
		float edge = length(p);
		vec2 dart = vec2(.047,.023) * tanh(12. * vec2(sin(3.1 * TIME),cos(1.5 * TIME)));
		vec2 uv = p + (sight * .19 - dart) * (1. - .45 * edge);
		uv *= .925 + .033 * sin(1.81 * TIME);
		vec3 iris = texture(swatches, vec2(.248,.244) + .232 * clamp(uv,vec2(-1.),vec2(1.))).rgb;
		float eclipse = smoothstep(.74,1.,edge);
		float gleam = pow(max(0.,dot(NORMAL,normalize(VIEW + vec3(-.29,.42,.0)))),163.);
		vec3 reflected = mix(iris * vec3(1.11,1.,.97),vec3(.009,.005,.004),eclipse);
		ALBEDO = reflected;
		ROUGHNESS = .16;
		SPECULAR = .54;
		EMISSION = reflected * .36 + vec3(.25,.31,.30) * gleam;
	} else {
		float polish = COLOR.g;
		vec3 metal = mix(vec3(.018,.012,.009),patina * vec3(1.42,1.21,.97),COLOR.b);
		if (COLOR.r > .16 && COLOR.r < .32) {
			vec2 burlap = vec2(.75,.25) + .24 * p;
			metal = texture(swatches,clamp(burlap,vec2(.51,.01),vec2(.99,.49))).rgb * .37;
		}
		if (COLOR.r > .45) metal *= mix(.18,1.,smoothstep(.055,.12,abs(p.x)));
		ALBEDO = metal;
		SPECULAR = .52;
		METALLIC = COLOR.r > .16 && COLOR.r < .32 ? .0 : .54 + .25 * polish;
		ROUGHNESS = mix(.66,.26,polish);
	}
}
