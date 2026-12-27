shader_type spatial;
render_mode cull_disabled;
uniform float clock;
uniform float drift;
uniform float beam;

void vertex(){
	float pull=COLOR.b*COLOR.b;
	float phase=COLOR.g*31.+clock*2.1+pull*4.;
	VERTEX.x+=pull*(.011*sin(phase)-.298*drift);
	VERTEX.z+=pull*(.009*cos(phase*1.3)+.012*sin(clock*4.));
}

void fragment(){
	float strand=UV.x*66.+COLOR.g*17.+sin(UV.y*15.+COLOR.g*41.)*4.6;
	float lines=1.-smoothstep(.31,2.39,fwidth(strand));
	float groove=lines*(.26*sin(strand)+.31*cos(strand*1.71));
	float sheen=pow(1.-abs(dot(normalize(NORMAL),VIEW)),2.);
	vec3 dye=vec3(.012,.009,.008)*(.7+groove)*(.45+COLOR.r);
	float breakage=sin(UV.y*13.+COLOR.g*7.)+groove;
	vec3 damp=vec3(.009,.014,.018)*(.24+.42*sheen+.23*beam)*(.72+.21*breakage);
	ALBEDO=OUTPUT_IS_SRGB ? pow(dye,vec3(.455)) : dye;
	EMISSION=OUTPUT_IS_SRGB ? pow(damp,vec3(.455)) : damp;
	ROUGHNESS=.59-.12*groove;
	SPECULAR=.106+.036*breakage;
}
