shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;

// The mist and rivulets live on a small piece of the actual pane.
// The breath has a fixed origin even after the mouth pulls away.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D palm : repeat_disable, filter_linear_mipmap;
uniform vec3 breath;
uniform vec3 left_hand;
uniform vec3 right_hand;
uniform float clock;
uniform float damp;
uniform float beam;
varying vec2 pane;

void vertex(){
	pane=VERTEX.xy;
}

float touch(vec2 at, vec3 hand, float side) {
	vec2 p=(at-hand.xy)*vec2(side,-1.);
	p=mat2(vec2(.995,.104),vec2(-.104,.995))*p/vec2(.184,.316)+.5;
	float contact=texture(palm,p).r;
	vec2 slide=p-vec2(.0,.14*smoothstep(.5,2.,clock));
	float blur=texture(palm,slide).r;
	return hand.z*clamp(.93*smoothstep(.045,.48,contact)+.26*smoothstep(.07,.42,blur),0.,1.);
}

void fragment(){
	vec2 p=pane;
	vec2 uv=p*.72+vec2(.285,.383);
	float frost=texture(grain,uv).r;
	float trail=texture(grain,uv*vec2(1.2,.42)+vec2(.11,.028*clock)).g;
	vec2 at=(p-breath.xy)*vec2(.88,1.);
	float r=length(at)+.008*sin(p.x*43.+4.*sin(p.y*19.))+.11*(trail-.24);
	float mist=breath.z*(1.-smoothstep(.025,.24+.081*breath.z,r));
	float smear=max(touch(p,left_hand,-1.),touch(p,right_hand,1.));
	float edge=length(p*vec2(1.,.81));
	float wet=damp*(1.-smoothstep(.17,.466,edge));
	float bead=smoothstep(.264,.46,frost);
	vec3 vapor=vec3(.31,.37,.375)*(.61+frost+.37*beam);
	vec3 stain=mix(vec3(.009,.016,.018),vec3(.128,.17,.17),bead);
	vec3 color=mix(vapor,stain,smear);
	color+=vec3(.134,.228,.255)*bead*(.75+.25*VIEW.x);
	ALBEDO=OUTPUT_IS_SRGB ? pow(color,vec3(.455)) : color;
	ALPHA=clamp(mist*(.23+.31*frost+.13*trail)+wet*(.012+.174*bead)+.86*smear,.0,.87);
}
