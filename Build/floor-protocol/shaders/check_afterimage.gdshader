shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform sampler2D contact : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D beads : filter_linear_mipmap, repeat_enable;
uniform bool palm = false;
uniform float weight = 0.;
uniform float slide = 0.;

void fragment() {
	// Inside the existing gasket. The two ports pick up different parts
	// of the SAME contact print that stopped the window in the lower file.
	vec2 d=abs((UV-.5)*vec2(.443,.770))-vec2(.078,.242);
	float rim=length(max(d,vec2(0.)))-.142;
	float mist=texture(beads,UV*vec2(.64,1.19)).r;
	vec2 centre=palm ? vec2(.775,.494) : vec2(.49,.5);
	vec2 point=centre+(UV-.5)*(palm ? vec2(.296,.79) : vec2(.358,.94));
	point.y-=slide;
	point.x+=(mist-.5)*(.009+.027*slide);
	vec3 dye=texture(contact,point).rgb;
	float reach=1.-smoothstep(-.046,-.003,rim+.015*(mist-.5));
	float fall=1.-smoothstep(.76,1.,slide+.74*(1.-UV.y));
	ALBEDO=dye*(.51+.38*mist)+vec3(.014,.019,.028);
	ALPHA=weight*reach*fall;
}
