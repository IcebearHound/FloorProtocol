shader_type spatial;
render_mode specular_schlick_ggx;

// The original doorways, brick and render come from the block's own atlas.
// Above the shops the two local floor plans use the same 4m storey.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D lime : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 wash : source_color;
uniform vec4 band : source_color;
uniform float height;
uniform float block;
uniform bool elbow;
varying vec3 here;
varying vec3 bearing;

float fill(vec2 at, vec2 radius, vec2 pixel) {
	vec2 box = 1.0 - smoothstep(radius - pixel, radius + pixel, abs(at));
	return box.x * box.y;
}

vec3 occupants(vec3 bay) {
	vec3 h = fract(bay * vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx + 19.19);
	return fract((h.xxy+h.yzz)*h.zyx);
}

void vertex() {
	here=VERTEX;
	bearing=NORMAL;
}

void fragment() {
	bool side=abs(bearing.x)>.7;
	float span=side ? here.z : here.x;
	vec2 wall=vec2(span,here.y);
	vec2 px=clamp(fwidth(wall)*.55,vec2(.004),vec2(.18));
	vec3 base=texture(atlas,UV).rgb;
	vec3 patina=texture(lime,(wall+block*3.2)*vec2(.215,-.111)).rgb;
	float floor_no=floor(wall.y*.25);
	float local_y=wall.y-floor_no*4.;
	float top=height-here.y;
	float interval=elbow ? 6. : 3.;
	// Two sides of the L return three metres off the primary grid.
	float first=elbow ? (side ? -7.5 : 1.5) : 2.5;
	if(elbow && !side && bearing.z<-.7 && here.z< -8.) first=10.5;
	float bay=floor((span-first)/interval+.5);
	vec2 pane=vec2(span-(first+bay*interval),local_y-2.38);
	bool end_wall=!elbow && !side;
	bool has_pane=!end_wall || abs(wall.x-8.5)<2.;
	if(end_wall) pane.x=span-8.5;
	vec3 seed=occupants(vec3(bay+47.0,floor_no+21.0,block+dot(bearing,vec3(13.,0.,5.))));
	float rough=.89;
	vec3 paint=mix(base,wash.rgb,.42);
	float face=step(abs(bearing.y),.1);
	float upper=face*step(3.995,here.y);
	float edge=1.-smoothstep(.32,.4,top);
	float skirt=1.-smoothstep(.28,.34,abs(local_y-.35));
	float corner=elbow ? 1.-smoothstep(1.30,1.34,abs(pane.x)) : 0.;
	if (end_wall) corner=1.-smoothstep(1.73,1.78,abs(pane.x));
	paint=mix(paint,band.rgb,.63*max(corner,skirt));
	paint=mix(paint,band.rgb,edge);
	paint*=.68+patina*.77;
	paint*=.64+.36*smoothstep(.0,.58,top);
	// Rain beneath the sill and the top edge of the projecting sun hood.
	float streak=1.-smoothstep(.02,.085,abs(abs(pane.x)-.83));
	paint*=1.-.22*streak*smoothstep(-2.2,-1.3,pane.y)*step(pane.y,-.92);
	float half_w=elbow ? 1.02 : .83;
	float lip=fill(pane-vec2(.1,-.13),vec2(half_w+.19,1.20),px);
	float rim=fill(pane,vec2(half_w+.10,1.10),px);
	float inset=fill(pane,vec2(half_w,1.02),px);
	float glass=fill(pane,vec2(half_w-.072,.94),px);
	vec3 shade=vec3(.032,.055,.072)*(.48+seed.x*1.2);
	vec3 cloth=mix(vec3(.46,.32,.214),vec3(.4,.51,.53),seed.z);
	// A curtain hangs on one side; the opposite room reflects sky or brick.
	float blind=step(.48,seed.x)*(1.-smoothstep(.01,.12,pane.x*sign(seed.y-.5)+.76-seed.y*.89));
	float pleat=.78+.18*cos(pane.x*41.)*(1.-smoothstep(.02,.083,px.x));
	vec3 room=mix(shade,cloth*pleat,blind*.77);
	room*=.52+.48*smoothstep(-.98,.85,pane.y);
	float transom=1.-smoothstep(.028,.045+px.y,abs(pane.y-.48));
	float mullion=1.-smoothstep(.027,.041+px.x,abs(pane.x-.42));
	float frame=max(mullion,transom);
	vec3 iron=vec3(.21,.214,.18);
	vec3 sash=vec3(.027,.039,.037);
	if (OUTPUT_IS_SRGB) {
		room=pow(room,vec3(.455));
		iron=pow(iron,vec3(.455));
		sash=pow(sash,vec3(.455));
	}
	if(has_pane && top>.94) {
		paint*=1.-.52*lip;
		paint=mix(paint,iron,rim);
		paint=mix(paint,sash,inset);
		paint=mix(paint,mix(room,iron,frame),glass);
		rough=mix(rough,.31,glass*upper*(1.-frame));
	}
	// Lower-storey concrete remains the authored wall (including the
	// ground-floor openings). Pick up the spray line at the paving stones.
	float damp=1.-smoothstep(.03,.83,here.y-patina.g*.76);
	base*=mix(vec3(1.),vec3(.45,.54,.48)+patina*.34,damp*face);
	if(block>17.5 && bearing.z<-.7 && here.z<.2) {
		vec3 oxide=texture(lime,wall*vec2(.723,.392)).rgb;
		vec2 vent=wall-(span<7. ? vec2(3.1,1.64) : vec2(11.19,1.82));
		float apron=fill(vent+vec2(0.,.063),vec2(.414,.592),px+.052);
		float vertical=min(min(abs(span-1.24),abs(span-8.73)),abs(span-15.98));
		float drop=1.-smoothstep(.036,.176,vertical);
		float conduit=fill(wall-vec2(9.44,2.98),vec2(3.81,.113),px+.073);
		float scale=step(.41,-vent.y)*(1.-smoothstep(.024,.108,abs(abs(vent.x)-.322)));
		base*=.78+.48*oxide;
		base*=1.-.61*apron-.33*drop-.26*conduit-.19*scale;
	}
	ALBEDO=mix(base,paint,upper);
	ROUGHNESS=rough;
	SPECULAR=.26;
}
