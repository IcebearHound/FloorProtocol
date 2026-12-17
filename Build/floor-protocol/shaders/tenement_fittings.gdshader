shader_type spatial;
render_mode specular_disabled;
uniform sampler2D zinc : source_color, repeat_enable, filter_linear_mipmap;
varying float part;
varying vec2 surface;
varying vec2 panel;
varying float casing;
void vertex() {
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 side=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	surface=abs(side.y)>.6 ? p.xz : (abs(side.x)>.6 ? p.zy : p.xy);
	// BoxMesh packs six different tiles. Work on the long face in local
	// coordinates so the condenser never winds up on the side or the lid.
	bool along=length(MODEL_MATRIX[0].xyz)>length(MODEL_MATRIX[2].xyz);
	casing=abs(along ? NORMAL.z : NORMAL.x)-abs(NORMAL.y);
	panel=along ? VERTEX.xy : VERTEX.zy;
	part=INSTANCE_CUSTOM.r;
}
void fragment() {
	vec3 tooth=texture(zinc,surface*.58).rgb;
	vec3 enamel=COLOR.rgb;
	if(!OUTPUT_IS_SRGB) enamel=pow(enamel,vec3(2.2));
	ALBEDO=enamel*(.56+.93*tooth);
	vec2 px=fwidth(panel);
	if(part>.5 && casing>.5) {
		vec2 point=(panel+vec2(.095,0.))*vec2(1.66,1.);
		float r=length(point);
		float rim=1.-smoothstep(.36,.397,r);
		float slots=sin(panel.y*121.)*(1.-smoothstep(.012,.052,px.y));
		float grille=.79-.36*smoothstep(.28,.358,r)-.32*(1.-smoothstep(.036,.089,r));
		ALBEDO*=1.-rim*(grille+.15*slots);
		float seam=1.-smoothstep(.005,.013+px.x*.23,abs(panel.x-.22));
		ALBEDO*=1.-seam*.62;
	}
	if(part>.2 && part<.48 && casing>.5) {
		float hem=1.-smoothstep(.026,.046,abs(panel.y+.405));
		float cloth=.83+.14*sin(panel.x*28.+panel.y*1.6)+.08*cos(panel.x*48.);
		ALBEDO*=mix(cloth,.45,hem);
	}
	ROUGHNESS=.74;
}
