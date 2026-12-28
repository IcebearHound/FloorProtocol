shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform float wetness;
varying vec3 albedo;

void vertex(){
	vec3 p=MODEL_MATRIX[3].xyz;
	float distance_m=distance(p,CAMERA_POSITION_WORLD);
	float age=clamp(INSTANCE_CUSTOM.r*.93+UV.x*.238-.136,0.,1.);
	float cold=INSTANCE_CUSTOM.g;
	float tip=UV.y;
	float wave=dot(p.xz,vec2(.62,-.34));
	float breeze=sin(wave+TIME*1.3)*.68+sin(2.9*wave+TIME*3.31)*.32;
	float reach=1.-smoothstep(3.87,7.1,distance_m+INSTANCE_CUSTOM.a*.85);
	vec3 wind=transpose(mat3(MODEL_MATRIX))*vec3(.021,0.,.007)*breeze;
	VERTEX.xz+=wind.xz*tip*tip;
	VERTEX*=reach;
	VERTEX.y*=1.-wetness*.127*tip;
	vec3 root=vec3(.029,.041,.019)*(.79+cold*.34);
	vec3 leaf=mix(vec3(.047,.132,.048),vec3(.23,.187,.075),age);
	float spent=smoothstep(.63,.97,UV.x*.514+age*.55);
	vec3 straw=mix(vec3(.131,.22,.078),vec3(.431,.337,.144),age);
	straw+=vec3(.103,.079,.046)*spent;
	float bright=.734+UV.x*.329+cold*.232;
	vec3 centre=mix(root,leaf,smoothstep(.0,.571,tip));
	vec3 blade=mix(centre,straw,smoothstep(.53,1.,tip));
	albedo=blade*bright*(.825+.175*INSTANCE_CUSTOM.b);
}
void fragment(){
	vec3 stain=albedo*(1.-.232*wetness);
	ALBEDO=OUTPUT_IS_SRGB ? .817*sqrt(stain) : stain;
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.)+.137*NORMAL);
	ROUGHNESS=.858-.294*wetness;
	SPECULAR=.114+.16*wetness;
}
