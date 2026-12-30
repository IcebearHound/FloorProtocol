shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// An unbroken 1.1 km ring. Both rows close on a whole number of plots.
// Profile in metres: unlit stair towers behind lower, occupied walk-ups.
uniform float daylight=1.;
uniform float lit_fraction=0.;
uniform vec4 air_horizon : source_color = vec4(.48,.62,.69,1.);
const float RUN=6911.504;
varying float half_turn;
varying float north;
varying float height;

void vertex() {
	// Fold at +/- X before interpolation. Unfold below, rather than
	// interpolating the entire city across a single 360/0 degree seam.
	half_turn=acos(clamp(VERTEX.x/1100.,-1.,1.))/TAU;
	north=VERTEX.z;
	height=VERTEX.y;
}

vec3 keys(vec3 p) {
	vec3 v=fract(p*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yxz+23.21);
	return fract((v.xxy+v.yzz)*v.zyx);
}

float profile(float x,float y,float half_span,float roof,float px) {
	return 1.-smoothstep(-px,px,max(abs(x)-half_span,y-roof));
}

vec4 skyline(float turn,float plots,float offset,float px,bool rear) {
	float linear=turn*plots+offset;
	float id=mod(floor(linear),plots);
	vec3 seed=keys(vec3(id,plots,17.7));
	float pitch=RUN/plots;
	float x=(fract(linear)-.5)*pitch;
	float suburb=keys(vec3(floor(id*.2),plots,37.4)).x;
	float count=rear ? 10.+floor(7.*seed.x+6.*suburb) : 5.+floor(5.*seed.x+4.*suburb);
	float roof=count*3.1;
	float end=pitch*(rear ? .268+.164*seed.z : .372+.102*seed.y);
	float centre=(seed.y-.5)*end*.86;
	float room=profile(x,height,end,roof,px);
	float core=profile(x-centre,height,rear ? 4.4 : 2.73,roof+3.67,px);
	float flue=profile(x+end*.645,height,1.12,roof+1.78,px);
	float solid=max(room,max(flue,core));
	if (rear) solid*=smoothstep(.09,.31,suburb+seed.y*.21);
	// Large grouped stair shadows survive at two pixels per floor.
	vec3 sky=air_horizon.rgb;
	float returns=smoothstep(end*.57,end,abs(x+end*.21));
	float stair=1.-smoothstep(1.14,2.94,abs(x-centre));
	vec2 grid=vec2((x+end)/3.22,height/3.1);
	vec2 gap=abs(fract(grid)-.5);
	float soft=min(.38,px*.309);
	vec2 glass=1.-smoothstep(vec2(.279,.245)-soft,vec2(.279,.245)+soft,gap);
	float window=glass.x*glass.y*room*(1.-smoothstep(.81,2.3,px));
	float depth=(rear ? .107 : .196)+.052*seed.z+.036*returns+.037*stair;
	vec3 tint=mix(vec3(.032,.054,.061),vec3(.295,.314,.292),daylight);
	vec3 colour=mix(sky*(1.-depth),tint,.067+.072*seed.x);
	colour*=1.-window*(rear ? .052 : .135);
	if (lit_fraction>0. && !rear && window>.01) {
		vec3 home=keys(vec3(floor(grid),id));
		float on=smoothstep(home.x,home.x+.022,lit_fraction*.61);
		vec3 lamps=home.z>.28 ? vec3(1.,.56,.246) : vec3(.394,.693,.869);
		colour+=lamps*(on*window*.153);
	}
	return vec4(colour*solid,solid);
}

void fragment() {
	float turn=north<0. ? 1.-half_turn : half_turn;
	float px=clamp(.559*max(fwidth(half_turn)*RUN,fwidth(height)),.073,4.1);
	vec4 back=skyline(turn,127.,.149,px,true);
	vec4 front=skyline(turn,187.,.713,px,false);
	vec4 combined=front+(1.-front.a)*back;
	ALBEDO=combined.rgb/max(.0001,combined.a);
	ALPHA=combined.a*smoothstep(-17.,3.,height)*.867;
}
