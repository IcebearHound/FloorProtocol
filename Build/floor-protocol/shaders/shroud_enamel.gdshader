shader_type spatial;
varying vec3 local;
void vertex() {
	local = VERTEX;
}
float fleck(vec2 xy) {
	vec3 p = fract(xy.xyx*.1031);
	p += dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float mottled(vec2 p) {
	vec2 n=floor(p);
	vec2 k=fract(p);
	k=k*k*(3.-2.*k);
	return mix(mix(fleck(n),fleck(n+vec2(1.,0.)),k.x),
		mix(fleck(n+vec2(0.,1.)),fleck(n+vec2(1.)),k.x),k.y);
}
void fragment() {
	vec2 p=(local.xy+local.z*.38)*100.;
	float d=min(.08-abs(local.x), .05-abs(local.y));
	float noise=mottled(p)*.39+mottled(p*3.4)*.31+mottled(p*12.)*.3;
	float wear=noise+.32*(1.-smoothstep(.0,.013,d))+.17*smoothstep(.015,.045,-local.y);
	float oxide=smoothstep(.61,.72,wear);
	vec3 finish=mix(vec3(.11,.16,.16),vec3(.42,.49,.42),noise);
	vec3 rust=mix(vec3(.061,.012,.006),vec3(.51,.152,.039),mottled(p*7.));
	ALBEDO=mix(finish,rust,oxide);
	ROUGHNESS=mix(.31,.86,oxide);
	METALLIC=.61*(1.-oxide);
}
