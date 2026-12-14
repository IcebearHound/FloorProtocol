shader_type spatial;
// Local metres: the grain stays the same size on the narrow landing
// casement and the wide living-room glass. Each slat has its own cut.
uniform float cut=0.;
uniform vec2 half_board;
varying vec2 face;
void vertex() {
	face=VERTEX.xy+vec2(0.,VERTEX.z*.41);
}
float fleck(vec2 at) {
	vec3 p=fract(at.xyx*.1031);
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float grain(vec2 at) {
	vec2 n=floor(at);
	vec2 k=fract(at);
	k=k*k*(3.-2.*k);
	return mix(mix(fleck(n),fleck(n+vec2(1.,0.)),k.x),
		mix(fleck(n+vec2(0.,1.)),fleck(n+1.),k.x),k.y);
}
void fragment() {
	vec2 p=face+vec2(cut*2.271,cut);
	float wide=grain(p*vec2(2.,15.));
	vec2 knot=vec2(fract(p.x*.71+.5)-.5,face.y-.04*sin(cut*34.));
	float whorl=length(knot*vec2(1.,1.7));
	float y=p.y+wide*.018+exp(-whorl*18.)*.018;
	float fibres=grain(vec2(p.x*8.,y*260.));
	float line=sin(y*594.+wide*19.+sin(p.x*14.)*1.3+fibres*2.);
	float val=.38+.30*wide+.18*fibres+.1*line+.13*sin(cut*7.);
	val-=.27*(1.-smoothstep(.0,.033,whorl));
	float rim=min(half_board.x-abs(face.x),half_board.y-abs(face.y-.015));
	vec3 stain=mix(vec3(.061,.026,.014),vec3(.386,.187,.074),clamp(val,0.,1.));
	vec3 wood=mix(stain,vec3(.50,.31,.16),smoothstep(.66,.94,fibres)*(1.-smoothstep(.0,.028,rim)));
	// Compatibility's output is sRGB. Preserve the low diffuse bounce
	// inside the unpowered rooms without turning daylight timber orange.
	ALBEDO=OUTPUT_IS_SRGB ? pow(wood,vec3(.4545)) : wood;
	ROUGHNESS=.76+.16*fibres;
	EMISSION=OUTPUT_IS_SRGB ? pow(wood*.088,vec3(.4545)) : wood*.088;
}
