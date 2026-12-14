shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

// A partial grease transfer. Finger ridges break up in the direction of travel.
float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(.1031, .0973, .1099));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float patch(vec2 d, vec2 scale) {
	vec2 q = d / scale;
	float r = length(q);
	return 1.0-smoothstep(.31,1.,r);
}
void fragment() {
	vec2 p = UV - vec2(.52, .67);
	p = mat2(vec2(.98,-.20), vec2(.20,.98))*p;
	p.y+=.014*sin(26.*p.x)+.009*sin(62.*p.x+p.y*17.);
	float trace = .69*patch(p-vec2(-.092,.021),vec2(.128,.145))
		+ .79*patch(p-vec2(.106,-.045),vec2(.089,.175))
		+ .44*patch(p-vec2(-.036,-.107),vec2(.208,.094))
		+ .21*patch(p,vec2(.205,.158));
	trace*=.40+.60*smoothstep(.0,.018,abs(p.y+abs(p.x)*.58-.05));
	trace*=.35+.65*smoothstep(.0,.017,abs(p.y-.55*p.x+.083));
	trace+=patch(p-vec2(-.256,-.12),vec2(.058,.064))+.48*patch(p-vec2(-.183,-.068),vec2(.062,.057));
	for (int i=0;i<4;i++) {
		float x=float(i)-1.34;
		vec2 d=p-vec2(.111*x,-.475+.054*x*x+.03*step(1.0,x));
		float ridge=cos(730.*length(d*vec2(1.2,.9))+2.*sin(65.*d.x));
		trace+=(.85+.15*ridge)*patch(d, vec2(.048,.063)) + .58*patch(d-vec2(-.007,.099),vec2(.038,.046));
		trace+=.41*patch(d-vec2(-.015,.191),vec2(.041,.06));
		d.x+=d.y*.088;
		trace+=.28*patch(d-vec2(0.,.141),vec2(.037,.191));
	}
	float grit=grain(floor(UV*vec2(377.,450.)));
	ALBEDO=vec3(.68,.77,.73);
	ROUGHNESS=.36;
	float streak=grain(floor(vec2(p.x*185.,p.y*7.)));
	ALPHA=clamp(trace*(.15+.61*grit+.33*streak),0.,.65);
}
