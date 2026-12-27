shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Positions are garment millimetres, fixed in the bind pose. A single
// palette surface carries all the fabric, polymer, enamel and brightwork.
float freckles(vec2 xy) {
	vec3 p=fract(xy.xyx*vec3(.1031,.1030,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z)-.5;
}
void fragment() {
	vec3 dye=pow(COLOR.rgb,vec3(2.18));
	float weave=1.-step(.23,COLOR.a);
	float metal=step(.53,COLOR.a)*(1.-step(.79,COLOR.a));
	float lacquer=step(.79,COLOR.a);
	float width=length(fwidth(UV));
	float thread=(1.-smoothstep(.47,2.25,width))*(cos(3.47*UV.x+1.31*UV.y)+.53*sin(3.82*UV.y-1.06*UV.x));
	float grain=freckles(floor(UV*2.))*(1.-smoothstep(.63,2.18,width));
	float patina=.06*freckles(floor(UV*.48))*(1.-smoothstep(1.,4.,width));
	float worn=.96+.044*sin(UV.y*.183+sin(UV.x*.091))+.18*grain+patina;
	float brass=1.+.27*grain+.085*thread;
	ALBEDO=dye*mix(worn+.092*weave*thread,brass,metal);
	ROUGHNESS=clamp(.57+.26*weave-.24*metal-.32*lacquer+.1*grain,.18,.94);
	METALLIC=metal*.78;
	SPECULAR=.37+.14*lacquer;
	RIM=.1*weave;
	RIM_TINT=.72;
}
