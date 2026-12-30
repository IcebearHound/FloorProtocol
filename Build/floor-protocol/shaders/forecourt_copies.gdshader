shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;

// R: mouth cue, G: range, B: individual gait, A: side of the waterline.
// One vertex clock keeps thousands of actual car bodies in time with the
// eight directional stems. Geometry, not alpha, reveals each silhouette.
uniform sampler2D car_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool factory=false;
uniform mat4 fit;
varying flat float channel;
uniform float elapsed;
uniform float presence;
varying vec3 paint;
varying vec3 normal_local;
varying vec3 sheet;
varying vec3 flicker;
varying float window;
varying float patina;

void vertex() {
	float age=elapsed-INSTANCE_CUSTOM.r*10.;
	float km=INSTANCE_CUSTOM.g;
	float phase=INSTANCE_CUSTOM.b;
	channel=UV2.x;
	if (factory) {
		VERTEX=(fit*vec4(VERTEX,1.)).xyz;
		NORMAL=normalize(mat3(fit)*NORMAL);
	}
	float height=VERTEX.y;
	float bulb=1.-step(.4,COLOR.a);
	window=step(.4,COLOR.a)*(1.-step(.7,COLOR.a));
	patina=phase;
	if (factory) {
		bulb=(channel==2. || channel==3.)?1.:0.;
		window=channel==4.?1.:0.;
	}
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
	float flare=factory?0.:bulb*step(1.9,abs(VERTEX.z));
	VERTEX.xy+=(VERTEX.xy-pivot.xy)*flare*(km*1.42+focus*.44);
	VERTEX.xz*=show;
	VERTEX.y=VERTEX.y*show+(1.-show)*(-1.13-.23*phase)+.045*wave+.34*surge;
}

void fragment() {
	vec3 pigment=paint;
	if (factory) {
		vec3 raw=texture(car_atlas,UV).rgb;
		pigment=OUTPUT_IS_SRGB?raw:sqrt(max(raw,vec3(.0)));
		if (channel==1.) { pigment=vec3(.95,.647,.166)*paint.b; }
		if (channel==2.) { pigment=vec3(1.,.11,.033); }
		if (channel==3.) { pigment=vec3(1.,.891,.64); }
	}
	float facing=abs(dot(NORMAL,VIEW));
	float bevel=pow(1.-clamp(facing,0.,1.),2.);
	float spec=pow(max(0.,dot(normalize(vec3(.41,-.61,.6)),NORMAL)),9.);
	vec3 cold=vec3(.041,.105,.146);
	// Keep the city sodium in the paint, not the sky-blue rim.
	vec3 body=pigment*(.51+.19*normal_local.y+.12*patina+.21*flicker.y)+cold*(.13+bevel*.56);
	vec3 ray=reflect(-VIEW,NORMAL);
	float gleam=1./(1.+pow(abs(12.*(abs(ray.y)-.37-.1*patina)),2.));
	body+=vec3(.53,.36,.16)*gleam*(.19+.34*flicker.y);
	body+=vec3(.52,.69,.79)*(spec*.39+bevel*.13);
	vec3 pane=vec3(.031,.063,.082)+vec3(.34,.46,.49)*(.32*gleam+.55*bevel+.17*abs(ray.x));
	body=mix(body,pane,window);
	body=mix(body,cold,clamp(sheet.x*.85,0.,.74));
	vec3 filament=pigment*(.64+.21*flicker.z+1.46*flicker.y+.19*sheet.x);
	// First knock: the lamps die backwards, from the horizon to the ear.
	float dark=smoothstep(8.98,9.22,elapsed+.456*sheet.x);
	filament=mix(filament,body*.17,dark);
	body*=1.-.5*dark;
	vec3 ink=mix(body,filament,flicker.x)*sheet.y;
	ink*=mix(vec3(.57,.68,.79),vec3(1.),sheet.z);
	ALBEDO=OUTPUT_IS_SRGB?ink:ink*ink;
}
