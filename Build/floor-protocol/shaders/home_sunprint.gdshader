shader_type spatial;
render_mode blend_add, unshaded, shadows_disabled, depth_draw_never, fog_disabled;
uniform vec4 light_tint : source_color;
uniform float strength = 0.;
uniform float hour = 0.;
uniform float slope = .45;
uniform vec4 dining_floor = vec4(0.);

float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.11369,.13787));
	q += dot(q, q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float soft(vec2 p){
	vec2 i=floor(p), u=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),u.x),u.y);
}
float shade_box(vec2 p, vec2 half_size, float softness) {
	vec2 d = abs(p) - half_size;
	return 1. - smoothstep(-softness, softness, max(d.x, d.y));
}
void fragment() {
	float v = UV.y-(UV.x-.5)*slope*(1.-hour*.69)+hour*.085;
	float u = UV.x+(.17-hour*.23)*(UV.y-.5);
	float a = 1.-smoothstep(.226,.255,abs(v-.5));
	a *= 1.-smoothstep(.34,.39,abs(u-.50));
	a *= smoothstep(.004,.025,abs(v-.345));
	a *= smoothstep(.006,.021,abs(u-.524));
	if (dining_floor.z > 0.) {
		// A short, soft contact shadow and the longer image of the table
		// and near chair. They mask only the beam, not the switched lights.
		vec2 p = (UV - .5) * dining_floor.zw + dining_floor.xy;
		vec2 drift = vec2(-1.04 + .69 * hour, .28 - .36 * hour);
		float table = shade_box(p - drift, vec2(1.035, .605), .1);
		float chair = shade_box(p - vec2(.02, .59) - drift * .53, vec2(.29, .30), .065);
		float contact = shade_box(p, vec2(1.20, .70), .35);
		a *= (1. - .84 * max(table, chair)) * (1. - .58 * contact);
	}
	vec2 leaves = UV*vec2(12.,10.) + vec2(.25*sin(TIME*.93),.08*sin(TIME*1.2));
	float shade = soft(leaves)*.72+soft(leaves*3.25)*.28;
	float dapple = mix(.17,1.,smoothstep(.32,.64,shade+UV.y*.31-.12));
	ALBEDO = light_tint.rgb;
	ALPHA = a*strength*dapple*(1.-.52*UV.x);
}
