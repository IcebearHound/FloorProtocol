shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;

// R: mouth cue, G: range, B: individual gait, A: side of the waterline.
// One vertex clock keeps thousands of actual car bodies in time with the
// eight directional stems. Geometry, not alpha, reveals each silhouette.
uniform float elapsed;
uniform float presence;
varying vec3 paint;
varying vec3 normal_local;
varying vec3 sheet;
varying vec3 flicker;

void vertex() {
	float age=elapsed-INSTANCE_CUSTOM.r*10.;
	float km=INSTANCE_CUSTOM.g;
	float phase=INSTANCE_CUSTOM.b;
	float height=VERTEX.y;
	float bulb=1.-step(.6,COLOR.a);
	float show=smoothstep(-.115,.21,age+.035*height)*presence;
	float wave=sin(max(age,0.)*4.37+phase*6.28);
	float surge=smoothstep(-.06,.088,age)*(1.-smoothstep(.15,.52,age));
	float repeat_call=smoothstep(.39,.49,age)*(1.-smoothstep(.57,.78,age));
	float breath=.5+.5*sin(phase*5.+elapsed*3.2);
	float focus=surge+.44*repeat_call;
	paint=COLOR.rgb;
	normal_local=NORMAL;
	sheet=vec3(km,show,INSTANCE_CUSTOM.a);
	flicker=vec3(bulb,focus,breath);
	// Stretch each lamp just enough to keep its two filaments visible at
	// the horizon. The wheelbase never grows with the viewer's distance.
	vec3 pivot=vec3(sign(VERTEX.x)*.508,.538,sign(VERTEX.z)*2.12);
	float flare=bulb*step(1.9,abs(VERTEX.z));
	VERTEX.xy+=(VERTEX.xy-pivot.xy)*flare*(km*1.42+focus*.44);
	VERTEX.xz*=show;
	VERTEX.y=VERTEX.y*show+(1.-show)*(-1.13-.23*phase)+.045*wave+.34*surge;
}

void fragment() {
	float facing=abs(dot(NORMAL,VIEW));
	float bevel=pow(1.-facing,2.);
	float spec=pow(max(0.,dot(normalize(vec3(.41,-.61,.6)),NORMAL)),9.);
	vec3 cold=vec3(.041,.105,.146);
	vec3 body=paint*(.31+.39*max(0.,normal_local.y)+.19*flicker.y)+cold*(.32+bevel);
	body+=vec3(.52,.69,.79)*(spec*.51+bevel*.22);
	body=mix(body,cold,clamp(sheet.x*.85,0.,.74));
	vec3 filament=paint*(.75+.27*flicker.z+1.83*flicker.y+.27*sheet.x);
	// First knock: the lamps die backwards, from the horizon to the ear.
	float dark=smoothstep(8.98,9.22,elapsed+.456*sheet.x);
	filament=mix(filament,body*.17,dark);
	body*=1.-.5*dark;
	vec3 ink=mix(body,filament,flicker.x)*sheet.y;
	ink*=mix(vec3(.57,.68,.79),vec3(1.),sheet.z);
	ALBEDO=OUTPUT_IS_SRGB?ink:ink*ink;
}
