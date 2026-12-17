shader_type spatial;
render_mode specular_schlick_ggx;

uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wash : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 pos;
varying vec3 facing;
varying float shift;

void vertex() {
	pos=VERTEX;
	facing=abs(NORMAL);
	shift=sin(dot(MODEL_MATRIX[3].xz,vec2(.53,.194)));
}

void fragment() {
	vec3 w=pow(facing,vec3(4.));
	w/=max(dot(w,vec3(1.)),.001);
	// Sideways ash fibres open up the cracks between strips of bark.
	vec3 p=pos*vec3(1.44,.67,1.44)+shift;
	vec3 wood=texture(bark,p.zy).rgb*w.x+texture(bark,p.xz).rgb*w.y+texture(bark,p.xy).rgb*w.z;
	vec2 seam=vec2(p.y,p.x+p.z);
	vec3 dust=texture(grain,seam*vec2(.68,1.14)).rgb;
	vec3 lime=texture(wash,seam.yx*.72).rgb;
	if (OUTPUT_IS_SRGB) { wood*=wood; dust*=dust; lime*=lime; }
	float raw=wood.g+dust.g*.63;
	float crack=smoothstep(.031,.146,raw);
	float foot=1.-smoothstep(.02,.25+dust.r*.36,pos.y);
	float collar=pos.y-.98-.091*shift-.022*sin(p.z*3.+p.x*4.)-.058*(crack-.5);
	float edge=max(.011,fwidth(collar));
	float brushed=(1.-smoothstep(-edge,edge,collar))*(.34+.65*crack);
	vec3 shell=wood*vec3(.60,.695,.81)*(.57+3.31*dust.r);
	shell=mix(shell,vec3(.054,.078,.03),foot*crack*.87);
	vec3 paint=lime*(.43+raw*.85)*vec3(1.11,1.01,.89);
	vec3 surface=mix(shell,paint,brushed*(1.-foot*.86));
	surface*=mix(.47,1.,smoothstep(0.,.32,pos.y));
	ALBEDO=OUTPUT_IS_SRGB ? .91*sqrt(surface) : surface;
	ROUGHNESS=.74+.12*brushed;
	SPECULAR=.25;
}
