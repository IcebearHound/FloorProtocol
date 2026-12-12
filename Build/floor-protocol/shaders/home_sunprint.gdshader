shader_type spatial;
render_mode blend_add, unshaded, shadows_disabled, depth_draw_never, fog_disabled;
uniform bool night = false;
uniform float strength = 0.;
uniform float hour = 0.;
uniform float slope = .45;

float hash(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.11369,.13787));
	q += dot(q, q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}
float soft(vec2 p){
	vec2 i=floor(p), u=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),u.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),u.x),u.y);
}
void fragment() {
	float v = UV.y-(UV.x-.5)*slope+hour*.09;
	float u = UV.x+.17*(UV.y-.5);
	float a = 1.-smoothstep(.226,.255,abs(v-.5));
	a *= 1.-smoothstep(.34,.39,abs(u-.50));
	a *= smoothstep(.004,.025,abs(v-.345));
	a *= smoothstep(.006,.021,abs(u-.524));
	vec2 leaves = UV*vec2(12.,10.) + vec2(.25*sin(TIME*.93),.08*sin(TIME*1.2));
	float shade = soft(leaves)*.72+soft(leaves*3.25)*.28;
	float dapple = mix(.17,1.,smoothstep(.32,.64,shade+UV.y*.31-.12));
	ALBEDO = night ? vec3(.21,.51,1.) : vec3(1.,.70,.405);
	ALPHA = a*strength*dapple*(1.-.52*UV.x);
}
