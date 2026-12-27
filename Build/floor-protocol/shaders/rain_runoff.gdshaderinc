// One waterline in metres for the entire figure, from paper tip to boot.
// Break the outline into vertical runs and leave a short, dark fringe.
// The long strands reach the ground; the head never floats on its own.
uniform vec4 runoff = vec4(0.);
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;
varying vec3 drip_position;

float drops(vec2 xz) {
	vec2 uv=fract(xz);
	uv=uv*uv*(3.-2.*uv);
	float start=dot(floor(xz),vec2(87.91,34.13));
	vec4 corners=fract(319.43*sin(start+vec4(0.,87.91,34.13,122.04)));
	vec2 row=mix(corners.xz,corners.yw,uv.x);
	return mix(row.x,row.y,uv.y);
}

float wash_edge(vec3 at) {
	vec3 p = at - runoff.xyz;
	float h = clamp(p.y*.43,0.,1.);
	vec2 strands = vec2(.88*p.x+.61*p.z,.031*p.y) + vec2(.107,.243);
	float mist = texture(fibre,strands*.226).r;
	float salt = texture(fibre,vec2(p.z-.71*p.x,.041*p.y)*.11).g;
	vec2 column = p.xz + .007*vec2(sin(p.y*5.+p.z*22.),p.y);
	float beads = drops(column*vec2(43.,34.)+.15*salt);
	float pools = drops(column*vec2(12.,15.)+vec2(19.2,17.8));
	float thread = clamp(.69*pools+.66*beads-.21+1.22*(mist-.23),0.,1.);
	return .038 + .494*(1.-h) + .419*thread - runoff.w;
}

void wash(inout vec3 albedo,inout vec3 light,bool white) {
	float edge = wash_edge(drip_position);
	if(edge<0.) { discard; }
	float dye = smoothstep(.0,.36,runoff.w);
	float wick = (1.-smoothstep(.0,.138,edge))*dye;
	albedo *= (1.-.48*dye)*(1.-.88*wick);
	light *= 1.-smoothstep(.0,.29,runoff.w);
	vec3 rim = white ? vec3(.105,.109,.109) : vec3(.091,.015,.008);
	light += (OUTPUT_IS_SRGB ? pow(rim,vec3(.455)) : rim)*wick*wick;
}
