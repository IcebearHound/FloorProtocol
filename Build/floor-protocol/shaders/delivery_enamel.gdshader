shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://shaders/ride_finish.gdshaderinc"

uniform vec4 finish : source_color;
uniform sampler2D dust : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 p;
void vertex() {
	p = VERTEX;
}
void fragment() {
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 base;
	vec3 light;
	float metal;
	float rough;
	float gloss;
	vec3 swatch = OUTPUT_IS_SRGB ? finish.rgb : pow(finish.rgb,vec3(1.0/2.2));
	lacquer(vec4(swatch,0.0),p,ray,edge,base,metal,rough,light,gloss);

	// Less clear finish than the family car. Road dust rises towards
	// the two returns, but stays off the bonnet, cowl and stamped roof.
	float grain = texture(dust,vec2(p.z+p.x,p.y)*1.37).g;
	if (OUTPUT_IS_SRGB) { grain *= grain; }
	float rim = length(vec2(min(abs(p.z-1.193),abs(p.z+1.246)),p.y-.264));
	float mud = 0.46*(1.0-smoothstep(.15,.48,p.y-.12*grain));
	mud += 0.46*(1.0-smoothstep(.27,.41,rim))*smoothstep(.58,.72,abs(p.x));
	base = mix(base,vec3(.065,.054,.038)*(.47+grain),mud);
	base *= .56+.44*smoothstep(.11,.39,p.y);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(base) : base;
	EMISSION = light * .54*(1.0-mud);
	METALLIC = mix(.73*metal,.02,mud);
	ROUGHNESS = rough+.103+.41*mud;
	CLEARCOAT = .38*gloss*(1.0-mud);
	CLEARCOAT_ROUGHNESS = .245;
}
