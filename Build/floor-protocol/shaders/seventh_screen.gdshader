shader_type spatial;
render_mode unshaded, fog_disabled;

uniform sampler2D puppet : filter_linear_mipmap,repeat_disable;
uniform float shadow_x = 0.;
uniform float mark = 1.;
uniform float bow = 0.;
uniform float seconds = 0.;
uniform float match_light = 0.;
uniform bool locked = false;
uniform float freed = 0.;
uniform bool preview = false;

float ink(vec2 p) {
	return texture(puppet,p).a;
}
float hash(vec2 p) {
	return fract(52.982 * fract(dot(p,vec2(.0671,.00584))));
}
vec3 paper(vec2 uv) {
	vec2 at=uv-.5;
	float glow=1.-.84*dot(at,at*vec2(2.45,1.11));
	float fibre=hash(floor(uv*vec2(1933.,1204.)))*.083;
	float light=.025*sin(seconds*3.26)+.013*sin(seconds*9.3);
	vec3 wash=mix(vec3(.562,.149,.063),vec3(1.08,.883,.513),glow+light-fibre);
	// Distant ridges recede behind the screen, under a full paper moon.
	float moon=length((uv-vec2(.71,.31))*vec2(1.96,1.));
	wash+=vec3(.18,.144,.12)*(1.-smoothstep(.142,.146,moon));
	float bank=.642+.083*sin(uv.x*8.+.72)+.048*sin(uv.x*25.)+.012*sin(uv.x*97.)+.005*sin(uv.x*218.);
	wash*=1.-.12*smoothstep(bank,bank+.011,uv.y);
	wash*=1.-.19*smoothstep(.84+.083*sin(uv.x*13.)+.024*cos(uv.x*36.)+.015*sin(uv.x*136.),.895+.083*sin(uv.x*13.)+.024*cos(uv.x*36.)+.015*sin(uv.x*136.),uv.y);
	wash*=.98+.012*sin(uv.x*2240.)+.008*sin(uv.y*2048.);
	return wash;
}
void fragment(){
	vec3 lit=paper(UV);
	vec2 pos=vec2((UV.x-.5)*5.04,UV.y);
	// Gold stencil stays put while the resident walks sideways.
	vec2 gold=vec2((pos.x-mark)/1.67+.5,(pos.y-.016)*1.033);
	if (!preview && !locked) {
		vec2 d=vec2(.019,.0125);
		float mask=ink(gold);
		float edge=max(max(ink(gold+vec2(d.x,0.)),ink(gold-vec2(d.x,0.))),max(ink(gold+vec2(0.,d.y)),ink(gold-vec2(0.,d.y))));
		lit=mix(lit,vec3(.732,.322,.029),mask*.37);
		lit=mix(lit,vec3(.87,.403,.014),edge*(1.-mask));
		float bevel=max(ink(gold+vec2(d.x*.53,0.)),ink(gold-vec2(d.x*.53,0.)));
		lit+=vec3(.61,.52,.094)*(bevel-mask)*(.8+.4*match_light);
	}
	vec2 body=vec2((pos.x-shadow_x)/1.67+.5,(pos.y-.016)*1.033);
	if (preview) { body=vec2((UV.x-.5)*1.06+.5,UV.y); }
	// Hinge the upper body about the waist; the feet never leave the rail.
	float angle=-bow*.68*(1.-smoothstep(.44,.59,body.y));
	vec2 arm=(body-vec2(.51,.51))*vec2(.667,1.);
	arm=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*arm;
	body=arm/vec2(.667,1.)+vec2(.51,.51);
	vec4 cut=texture(puppet,body);
	vec3 leather=mix(vec3(.064,.027,.035),cut.rgb,vec3(.69,.57,.43));
	if (!preview) {
		lit*=1.-.28*ink(body-vec2(.016,.004))*(1.-freed);
	}
	lit=mix(lit,leather,.97*cut.a*(1.-freed));
	lit*=mix(vec3(1.),vec3(.28,.24,.32),freed);
	ALBEDO=OUTPUT_IS_SRGB ? lit : pow(max(lit,vec3(0.)),vec3(2.2));
}
