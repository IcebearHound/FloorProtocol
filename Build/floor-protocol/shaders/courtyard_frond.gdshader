shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform bool shrub;
uniform sampler2D pores : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 blade_color;
varying vec3 crown;
void vertex() {
	vec3 base=shrub ? vec3(2.,0.,7.) : vec3(2.,-.131707,1.);
	vec3 center=(MODEL_MATRIX*vec4(base,1.)).xyz;
	vec3 local=VERTEX-base;
	float lit=clamp(local.y*(shrub ? 1.1 : 1.54),0.,1.);
	float drift=dot(center.xz,vec2(.62,-.34));
	float gust=sin(drift+TIME*1.3)*.68+sin(2.9*drift+TIME*3.31)*.32;
	float hue=.5+.5*sin(dot(center.xz,vec2(1.9,4.8)));
	VERTEX.x+=lit*(shrub ? .05 : .12)*gust;
	vec3 inner=shrub ? vec3(.012,.025,.016) : vec3(.016,.042,.018);
	vec3 outer=shrub ? vec3(.15,.22,.096) : vec3(.185,.34,.068);
	outer=mix(outer,outer*vec3(1.21,.76,.64),hue*.75);
	outer+=smoothstep(.74,.97,UV.x)*vec3(.19,.09,.024);
	blade_color=mix(inner,outer,lit*(.30+.44*UV.y+.26*UV.x));
	crown=MODEL_NORMAL_MATRIX*(NORMAL+vec3(0.,.28,0.));
}
void fragment() {
	// A secondary UV runs down each leaflet, so the veins stay in place
	// as the stem moves. Quiet subpixel detail in distant beds.
	float here=1.-smoothstep(.035,.23,fwidth(UV2.x));
	float midrib=(1.-smoothstep(.0,.074,abs(UV2.x)))*step(0.,UV2.y);
	float veins=sin(37.*UV2.y-abs(UV2.x)*6.21);
	float pores_r=texture(pores,UV2.yx*.35+UV.xx).r;
	float grain=(OUTPUT_IS_SRGB ? pores_r*pores_r : pores_r);
	float pattern=1.+(.4*midrib+.09*veins+2.3*(grain-.125))*here;
	vec3 leaf=blade_color*max(.35,pattern);
	ALBEDO=OUTPUT_IS_SRGB ? .85*sqrt(leaf) : leaf;
	NORMAL=normalize(mat3(VIEW_MATRIX)*crown);
	ROUGHNESS=.56; SPECULAR=.31;
}
