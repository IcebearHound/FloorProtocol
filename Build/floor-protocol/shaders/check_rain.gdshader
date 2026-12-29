shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;

// The capsule at each plumbing coordinate has an individual lift-off
// phase but its own local clock never advances while the shift is paused.
uniform float clock = 0.;
uniform float bleed = 0.;
uniform float flow = 0.;
varying float alpha;
varying float seed;

void vertex() {
	float k=INSTANCE_CUSTOM.x;
	float pace=INSTANCE_CUSTOM.y;
	seed=INSTANCE_CUSTOM.z;
	float fall=fract(clock*pace+k);
	float flight=mix(fall*fall,fall,.18);
	float w=clamp(flow*1.76-seed*.76,0.,1.);
	float radius=(.0049+.012*seed)*min(1.,w*2.6);
	VERTEX.xz*=radius;
	VERTEX.y*=radius*(1.+fall*2.17+bleed*1.78);
	VERTEX.y+=.048+3.598*flight;
	VERTEX.x+=.043*sin(6.283*(flight+seed));
	VERTEX.z+=.057*cos(6.283*(.5*flight+k));
	alpha=w*(1.-smoothstep(.945,.999,fall))*smoothstep(0.,.081,fall);
}

void fragment(){
	float d=max(dot(VIEW,NORMAL),0.);
	float rim=pow(1.-d,2.);
	float bead=pow(max(dot(NORMAL,normalize(vec3(-.41,.54,.52))),0.),21.);
	ALBEDO=vec3(.086,.176,.301);
	ROUGHNESS=.112;
	METALLIC=.369;
	SPECULAR=.89;
	EMISSION=vec3(.64,.811,1.)*(.054+rim*1.29+bead*2.81+seed*.079+bleed*.295);
	ALPHA=alpha*(.297+.495*rim+.18*seed);
}
