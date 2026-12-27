shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D print_run : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D damp : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tooth : filter_linear_mipmap, repeat_enable;
uniform bool peering;
varying vec3 observer;

void vertex(){
	observer=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}

void fragment(){
	vec3 ink=texture(print_run,UV).rgb;
	if(OUTPUT_IS_SRGB) ink*=ink;
	vec3 humidity=texture(damp,UV*.521).rgb;
	vec3 edges=texture(damp,UV*vec2(1.62,1.95)).rgb;
	vec3 relief=texture(tooth,UV*vec2(.95,1.42)).rgb;
	vec2 cell=abs(UV-.5);
	float edge=smoothstep(.436,.516,max(cell.x,cell.y)+.083*(humidity.r-.5));
	float paper=clamp(.74+.17*edges.r+.38*(edges.g-.5)+.47*(humidity.r-.5)-.41*edge,.25,1.);
	float transfer=smoothstep(.675,.816,(1.-humidity.r)*.55+edges.g*.45+.382*edge);
	float steam=humidity.b*smoothstep(.45,.91,.88-humidity.r+.18*edges.g+.38*edge);
	if (peering) {
		// One print has two depths. The red portrait watches the observer,
		// but does not report their position or respond to hidden threats.
		vec2 at=UV*vec2(1024.,1440.)-vec2(658.,690.);
		float aperture=abs(at.y+at.x*.05556)+.0066*at.x*at.x;
		float envelope=1.-smoothstep(17.5,19.25,aperture);
		vec2 focus=vec2(observer.x,-observer.y-.061)/max(.74,observer.z);
		vec2 shift=vec2(14.,4.)*clamp(focus,vec2(-1.),vec2(1.));
		float softness=clamp(length(fwidth(at))*.4,.46,13.);
		float eye=1.-smoothstep(16.2-softness,16.2+softness,length(at-shift));
		float reflection=1.-smoothstep(3.7-softness,3.7+softness,length(at-shift-vec2(4.,-5.)));
		vec3 bone=vec3(.886,.761,.521);
		ink=mix(ink,mix(bone,vec3(.007,.033,.032),eye*(1.-reflection)),envelope);
	}
	ink=mix(ink,vec3(.782,.666,.427),.46*transfer);
	ink*=paper*mix(vec3(1.),vec3(.73,.535,.399),clamp(.16*steam+.677*edge,.0,1.));
	float crease=1.-smoothstep(.0,.008,abs(UV.y-.50+.0032*(edges.g-.52)));
	vec2 slope=(relief.rg*2.-1.)*.143;
	NORMAL=normalize(NORMAL+TANGENT*slope.x+BINORMAL*(slope.y+.148*crease));
	ROUGHNESS=.694+.116*humidity.g;
	SPECULAR=.22;
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(max(ink,vec3(0.))) : ink;
	EMISSION=ink*(.049-.043*edge);
}
