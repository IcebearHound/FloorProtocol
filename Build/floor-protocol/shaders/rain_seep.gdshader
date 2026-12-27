shader_type spatial;
render_mode cull_disabled, diffuse_burley;

#include "res://shaders/rain_runoff.gdshaderinc"

// Retain the original printed face, coat, braid and bronze under the wash.
// The smaller vertex-painted fittings use the same shader with a white map.
uniform sampler2D atlas : source_color, hint_default_white, repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool pale;
uniform bool locks;
uniform vec3 drift;
void vertex() {
	if (locks) {
		float tail = (1.-smoothstep(-.348,.067,VERTEX.y))*mix(1.,.37,smoothstep(-.095,.112,VERTEX.z));
		VERTEX += drift*tail;
	}
	drip_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 tone = locks ? vec3(.118,.092,.093) : COLOR.rgb;
	if(!OUTPUT_IS_SRGB) { tone=pow(tone,vec3(2.2)); }
	ALBEDO = tone*texture(atlas,UV).rgb;
	EMISSION = vec3(0.);
	ROUGHNESS = .72;
	SPECULAR = .19;
	wash(ALBEDO,EMISSION,pale);
}
