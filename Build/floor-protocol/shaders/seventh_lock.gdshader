shader_type spatial;
render_mode unshaded, fog_disabled;

// The brass roundel in a door is a peephole facing the wrong way.
// Parallax is relative to the real landing camera, not a screen decal.
uniform sampler2D print_sheet : filter_linear_mipmap,repeat_disable;
uniform int night;
uniform float side;
uniform float awake;
uniform float seconds;
varying vec2 gaze;

void vertex() {
	vec3 viewer=(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
	gaze=clamp(viewer.xy/max(.33,viewer.z),vec2(-.68),vec2(.68));
}

void fragment() {
	vec2 p=UV-.5;
	float r=length(p);
	if (r>.491) { discard; }
	float a=atan(p.y,p.x);
	float cut=abs(r-.41);
	float turn=seconds*.149*side;
	float aa=clamp(fwidth(r),.001,.02);
	float chasing=cos(18.*(a+turn));
	float ridge=abs(r-.433-.015*chasing);
	float edge=min(min(abs(r-.481),abs(r-.463)),min(ridge,abs(r-.386)));
	float brass=1.-smoothstep(.003,.008+aa,edge);
	vec3 gold=night==3 ? vec3(.7,.803,.76) : vec3(1.,.667,.234);
	vec3 base=night==3 ? vec3(.058,.102,.112) : vec3(.163,.019,.013);
	vec3 lit=base*(.72+.26*cos(149.*r))+.61*gold*brass*(.71+.27*cos(3.*a+turn));
	if (r<.376) {
		vec2 passage=p*(.71-.44*awake)+vec2(.5,.398)+gaze*vec2(.09,-.07);
		if (night==2) { passage.y+=.085+.14*awake; }
		else if (night==3) { passage.x+=side*.103*awake; }
		else { passage+=vec2(-.13,.034); }
		vec4 face=texture(print_sheet,passage);
		float pupil=pow(max(0.,1.-r/.381),.39);
		vec3 shade=mix(base*.24,face.rgb,face.a)*pupil*(.94+awake*.33);
		if (night==3) {
			vec2 hole=passage-vec2(.5+.114*side,.38);
			shade+=vec3(1.,.76,.53)*(1.-smoothstep(.002,.006,length(hole)))*awake;
		} else {
			// Two fine doors slide behind a pierced brass grille.
			float gap=abs(p.x)-(.08+.211*awake)*(.95-.65*abs(p.y));
			shade=mix(shade,base*(.6+.13*chasing),smoothstep(.0,.007,gap));
			shade+=gold*.45*(1.-smoothstep(.0,.006+aa,abs(gap)));
		}
		lit=shade+.071*gold*pow(max(0.,1.-cut*9.),2.);
	}
	ALBEDO=OUTPUT_IS_SRGB ? lit : pow(max(lit,vec3(.0)),vec3(2.2));
}
