shader_type spatial;
render_mode cull_disabled;

// A heavy, wet mass under fine individual locks. Filter the thin highlights
// down to a dark silhouette instead of sparkling at the end of the street.
uniform vec3 drift;
varying vec3 local;
void vertex() {
	local=VERTEX;
	float fall=1.-smoothstep(-.348,.067,VERTEX.y);
	fall*=mix(1.,.37,smoothstep(-.095,.112,VERTEX.z));
	VERTEX+=drift*fall;
}

void fragment() {
	float a=atan(local.x,local.z+.035);
	float f=a*177.+sin(a*6.+local.y*19.)*3.5+local.y*11.;
	float fine=1.-smoothstep(.4,3.1,fwidth(f));
	float strand=sin(f)+.63*sin(f*2.356);
	vec3 dye=vec3(.0095,.0075,.008)*(.78+.27*fine*strand+.17*sin(a*39.));
	if(OUTPUT_IS_SRGB){ dye=pow(dye,vec3(.455)); }
	ALBEDO=dye;
	ROUGHNESS=.604+.074*fine*strand;
	SPECULAR=.065+fine*.021*strand;
}
