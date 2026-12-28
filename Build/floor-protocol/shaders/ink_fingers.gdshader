shader_type spatial;
render_mode cull_disabled;
uniform float printing;
uniform float hand;
varying vec3 local;

void vertex() {
	local=VERTEX;
	// The creases keep folding down the length of the arm.
	float fold=sin(166.*local.y+16.*local.z+printing*5.);
	VERTEX.xz*=1.+.037*fold*(1.-hand*.68);
}

void fragment() {
	vec2 p=vec2(local.x-.24*local.z,-local.y);
	float fold=.5+.5*sin(184.*p.y+4.1*sin(51.*p.x));
	float stroke=sin(112.*p.x+4.7*sin(p.y*21.+.47*sin(p.x*69.))+printing);
	float decay=step(.5,hand)*smoothstep(.054,.177,p.y+.017*stroke);
	float ink=1.-smoothstep(.74,.914,abs(stroke));
	float code=step(.27,fract(sin(42.73*floor((p.y+.006*floor(p.x*17.))*182.))*87.75));
	float stamp=smoothstep(.72,.98,abs(cos(82.*p.y+p.x*11.)));
	float seam=smoothstep(.86,.98,abs(sin(83.*p.x+3.*p.y+fold)));
	vec3 fibre=mix(vec3(.169,.123,.067),vec3(.617,.532,.361),fold*.64+.23);
	vec3 skin=mix(fibre,vec3(.026,.008,.004),code*.67*ink);
	skin=mix(skin,vec3(.41,.019,.008),stamp*.72);
	skin=mix(skin,vec3(.17,.006,.002),seam*hand);
	skin=mix(skin,vec3(.007,.002,.001),decay*.94);
	ALBEDO=skin;
	ROUGHNESS=.68-.441*decay;
	SPECULAR=.42+.31*decay;
	EMISSION=(1.-decay)*skin*.18+vec3(.18,.002,.001)*decay*stamp*seam;
}
