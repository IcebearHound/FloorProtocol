shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;
uniform vec3 left;
uniform vec3 right;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float spread;
uniform float clock;
uniform float beam;
varying vec2 along;

void vertex(){
	along=VERTEX.xy;
}

float sole(vec3 heel) {
	vec2 q=(along-heel.xy)*vec2(6.2,4.2);
	return exp(-dot(q,q))*(1.-smoothstep(.02,.22,heel.z));
}

void fragment(){
	float wet=texture(grain,along*.72).r;
	float r=length((along+vec2(.048,.114))*vec2(1.22,.75));
	float ripple=length((along+vec2(.17,.03))*vec2(.72,1.38));
	float rim=.57+.42*cos(73.*ripple-5.*clock+wet*21.);
	float dim=1.-smoothstep(.0,.73,r+.052*wet);
	float shoe=max(sole(left),sole(right));
	float glow=(.19+.45*beam)*rim*rim*wet*dim;
	vec3 ink=vec3(.002,.006,.007)+vec3(.044,.052,.056)*glow;
	ALBEDO=OUTPUT_IS_SRGB ? pow(ink,vec3(.455)) : ink;
	ALPHA=spread*clamp(.66*shoe+.37*dim+.12*glow,.0,.93);
}
