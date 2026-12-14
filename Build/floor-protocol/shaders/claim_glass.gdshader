shader_type spatial;
render_mode unshaded, fog_disabled;
uniform sampler2D camera_feed : source_color, filter_linear;
uniform float signal_level;
uniform float fault;
uniform float tick;
float noise(vec2 p) {
	return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);
}
void fragment() {
	vec2 q=UV-.5;
	vec2 glass=q*(1.+.071*dot(q,q))+.5;
	float row=floor(glass.y*220.);
	float hiss=noise(vec2(row,tick));
	glass.x+=fault*(hiss-.5)*.099;
	vec3 tap=texture(camera_feed,glass).rgb;
	// Simulate the phosphor and grain in display space. A constant noise
	// floor added to linear shadows used to wash out the entire corridor.
	if (!OUTPUT_IS_SRGB) tap=pow(max(tap,vec3(0.)),vec3(1./2.2));
	float grey=dot(tap,vec3(.27,.63,.10));
	float scan=.81+.19*sin(glass.y*980.);
	float edge=1.-smoothstep(.12,.52,dot(q,q));
	float grain=noise(floor(glass*vec2(440.,300.))+tick);
	vec3 phosphor=(.033+grey*1.7)*vec3(.62,1.,.89)+tap*.17;
	vec3 out_c=phosphor*scan*edge+(grain-.45)*.034+fault*pow(hiss,5.)*.36;
	if (any(lessThan(glass,vec2(0.)))||any(greaterThan(glass,vec2(1.)))) out_c=vec3(.012);
	vec3 lens=vec3(.009,.016,.015)+vec3(.031,.035,.034)*(1.-smoothstep(.07,.16,abs(q.y+.32*q.x+.44)));
	vec3 display=mix(lens,out_c,signal_level);
	ALBEDO=OUTPUT_IS_SRGB ? display : pow(max(display,vec3(0.)),vec3(2.2));
}
