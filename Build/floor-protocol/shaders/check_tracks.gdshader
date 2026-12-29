shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_never, specular_schlick_ggx;

// A thin broken film of water. UV origin is at the outside top corner.
// The medial arch and five toe pads alternate rather than a shoe decal.
uniform sampler2D beads : filter_linear_mipmap, repeat_enable;
uniform float side = 1.;
uniform float wet = 0.;
uniform float pane = 0.;

float pad(vec2 p, vec2 centre, vec2 radius) {
	return 1.0 - length((p-centre) / radius);
}

void fragment() {
	vec2 p=UV-vec2(.5);
	p.x*=side;
	float grain=texture(beads,UV*vec2(.68,1.18)+side*.181).r;
	p+=(grain-.44)*.033;
	float d=pad(p, vec2(.026,.288),vec2(.192,.139));
	d=max(d,pad(p,vec2(.157,.072),vec2(.094,.244)));
	d=max(d,pad(p,vec2(.124,-.104),vec2(.169,.13)));
	d=max(d,pad(p,vec2(-.068,-.167),vec2(.214,.116)));
	d=max(d,pad(p,vec2(-.223,-.356),vec2(.098,.065)));
	d=max(d,pad(p,vec2(-.036,-.375),vec2(.063,.051)));
	d=max(d,pad(p,vec2(.103,-.345),vec2(.057,.047)));
	d=max(d,pad(p,vec2(.212,-.299),vec2(.049,.042)));
	d=max(d,pad(p,vec2(.299,-.244),vec2(.046,.035)));
	// Two stray beads and a thin crescent of light on the meniscus.
	d=max(d,pad(p,vec2(.351,.012),vec2(.021,.013)));
	d=max(d,pad(p,vec2(.254,.285),vec2(.038,.019)));
	float edge=1.-smoothstep(.02,.19,abs(d));
	float coat=smoothstep(-.074,.10,d+.22*(grain-.49));
	ALBEDO=mix(vec3(.016,.021,.037),vec3(.07,.111,.165),pane);
	SPECULAR=.94;
	ROUGHNESS=.056+.11*grain;
	METALLIC=.06;
	EMISSION=(.035+.21*pane)*vec3(.55,.74,1.)*edge;
	ALPHA=wet*(.55+.42*smoothstep(.17,.64,grain))*coat;
}
