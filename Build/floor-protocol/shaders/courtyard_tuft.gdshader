shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
varying vec3 tone;
void vertex() {
	vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float drift=dot(pos.xz,vec2(.62,-.34));
	float gust=sin(drift+TIME*1.3)*.68+sin(2.9*drift+TIME*3.31)*.32;
	float tuft=.5+.5*sin(dot(pos.xz,vec2(.8,1.4))+sin(pos.z*2.1));
	float detail=1.-smoothstep(16.,31.,distance(pos,CAMERA_POSITION_WORLD));
	VERTEX.y*=detail;
	VERTEX.x+=UV.y*.13*gust*detail;
	vec3 root=mix(vec3(.038,.066,.023),vec3(.063,.087,.034),tuft);
	vec3 tip=mix(vec3(.131,.19,.07),vec3(.255,.261,.106),.6*UV.x+.4*tuft);
	tip+=smoothstep(.79,1.,UV.x)*vec3(.095,.047,.021);
	tone=mix(root,tip,UV.y);
}
void fragment() {
	ALBEDO=OUTPUT_IS_SRGB ? .82*sqrt(tone) : tone;
	// A blade is thin enough to be sunlit on both sides.
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(0.,1.,0.)+NORMAL*.14);
	ROUGHNESS=.88; SPECULAR=.13;
}
