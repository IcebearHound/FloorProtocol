shader_type spatial;
render_mode cull_back,diffuse_burley,specular_schlick_ggx;
// In millimetres, on the moving skin. Alpha selects the horn, thread or skin
// finish; do not turn the whole hand into a transparent pass.
varying vec3 mm;
varying float shell;
varying vec3 dye;

float chip(vec3 at) {
	at=fract(at*vec3(.1031,.11369,.13787));
	at+=dot(at,at.yzx+19.19);
	return fract((at.x+at.y)*at.z);
}

float chalk(vec3 p) {
	vec3 f=fract(p);
	f=f*f*(3.-2.*f);
	vec3 b=floor(p);
	vec2 a=vec2(0.,1.);
	vec4 v=vec4(chip(b),chip(b+a.yxx),chip(b+a.xyx),chip(b+a.yyx));
	vec4 z=vec4(chip(b+a.xxy),chip(b+a.yxy),chip(b+a.xyy),chip(b+a.yyy));
	v=mix(v,z,f.z);
	return mix(mix(v.x,v.y,f.x),mix(v.z,v.w,f.x),f.y);
}

void vertex(){
	mm=VERTEX*1000.;
	dye=COLOR.rgb;
	shell=COLOR.a;
}

void fragment(){
	float blotch=chalk(mm*.068);
	float web=chalk(mm*vec3(.115,.237,.285)+1.8*blotch);
	float fleck=chip(floor(mm*1.18));
	float gap=length(fwidth(mm));
	float grain=(fleck-.5)*(.23-.215*smoothstep(1.2,5.,gap));
	float finger=step(.35,shell);
	float horn=1.-step(.78,shell);
	float cusp=(1.-smoothstep(.008,.105,abs(web-.52)))*(.48+blotch);
	vec3 skin=dye*(1.+grain+finger*(.47*(blotch-.5)+.26*(web-.5)));
	skin*=1.-vec3(.28,.20,.16)*cusp*finger*(1.-horn);
	skin*=1.-.42*(1.-smoothstep(3.,38.,mm.y));
	ALBEDO=OUTPUT_IS_SRGB ? skin : skin*skin;
	ROUGHNESS=.81-finger*(.17+.11*blotch+horn*.21);
	SPECULAR=finger*(.30+horn*.21)+.15;
}
