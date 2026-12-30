shader_type spatial;
render_mode unshaded, fog_disabled;

// One continuous procession behind the two runs of lattice on a side.
// The same actor passes behind the solid corner instead of respawning in it.
uniform sampler2D puppet : filter_linear_mipmap, repeat_disable;
uniform vec2 run;
uniform float side;
uniform float seconds;
uniform vec3 company;
uniform float stride;
uniform float player_depth;
uniform float bow;
uniform float escape;

void fragment() {
	float depth=run.x+(.5-UV.x)*run.y*side;
	float index=step((company.x+company.y)*.5,depth)+step((company.y+company.z)*.5,depth);
	float center=company[int(index)];
	float phase=index*1.85+side*.52;
	float step_phase=center*9.7+phase;
	float distance_to_player=player_depth-center;
	float leap=stride*(.5+.5*sin(step_phase));
	float x=depth-center;
	float y=UV.y;
	// A thin pool of lamplight travels with each paper actor. After the
	// last runner passes there is only the dark plaster behind the bars.
	float glow=exp(-.91*x*x-3.56*(y-.46)*(y-.46));
	float grain=fract(52.982*fract(dot(floor(vec2(depth,y)*vec2(305.,440.)),vec2(.0671,.00584))));
	float fibre=.95+.05*grain+.021*cos(y*394.)+.012*sin(depth*312.);
	vec3 dark=vec3(.105,.035,.033);
	vec3 lamp=mix(vec3(.98,.51,.163),vec3(1.04,.778,.458),glow);
	float flinch=.065*sin(seconds*3.84+phase)+.029*sin(seconds*14.);
	vec3 paper=mix(dark,lamp,.063+(.69+flinch)*glow);
	float face=escape>.06 ? 1. : (distance_to_player>0. ? -1. : 1.);
	float turn=mix(.36+.64*smoothstep(.0,.47,abs(distance_to_player)),1.,escape);
	float lean=bow*(.79+.16*cos(phase))+.06*sin(seconds*1.73+phase);
	float waist=1.-smoothstep(.32,.57,y);
	float dip=lean*waist;
	float sway=.036*sin(seconds*2.8+phase)+.046*stride*sin(step_phase);
	vec2 p=vec2(-face*(x+sway*waist)/turn+.5,y*1.054-.036+.052*leap);
	float angle=-dip*.89;
	p=mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*(p-.5)+.5;
	float hem=smoothstep(.52,.97,y);
	p.x+=.084*hem*stride*sin(step_phase+y*3.);
	vec4 cut=texture(puppet,p);
	float ink=cut.a*(1.-smoothstep(.52,.71,abs(x)));
	// The bridge no longer has side walls. Each dancer carries only a
	// ragged, lit patch of paper; the audience stays visible in the gaps.
	float fringe=abs(x)*.89+abs(y-.51)*.55+.07*sin(31.*y+phase)+grain*.22;
	float gap=mix(.94,.53,escape)-fringe;
	if (gap<0. && ink<.47) { discard; }
	paper+=vec3(.51,.22,.067)*(1.-smoothstep(.0,.043,abs(gap)));
	vec3 lacquer=vec3(.024,.009,.021)+cut.rgb*vec3(.24,.16,.123);
	paper=mix(paper,lacquer,.97*ink);
	paper*=fibre*(1.-.74*smoothstep(.41,.51,abs(y-.5)));
	ALBEDO=OUTPUT_IS_SRGB ? paper : pow(max(paper,vec3(.0)),vec3(2.2));
}
