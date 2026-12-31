shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/tenement_bay.gdshaderinc"

// x: house number, y: parapet, z: elbow. Same overlay on all blocks.
instance uniform vec3 floor_plan;
uniform float lit_fraction;
// Clock, exterior presence, stillness. The same pane coordinates and
// mullions as normal; the reserved seventh return stays untouched.
uniform vec3 roll_call;
varying vec3 here;
varying vec3 bearing;

void vertex() {
	here=VERTEX;
	bearing=NORMAL;
}

void fragment() {
	bool elbow=floor_plan.z>.5;
	vec2 wall=vec2(abs(bearing.x)>.7 ? here.z : here.x,here.y);
	vec2 px=clamp(fwidth(wall)*.55,vec2(.001),vec2(.29));
	float d=length(VERTEX);
	if (d>201. || abs(bearing.y)>.1 || here.y<4. || here.y>floor_plan.y-.94) discard;
	vec3 seed;
	bool glazed;
	vec2 pane=locate_bay(here,bearing,elbow,floor_plan.x,seed,glazed);
	float glass=fill(pane,vec2(elbow ? .948 : .758,.94),px);
	// The seventh window belongs to the return signal, even at dusk.
	bool reserved=floor_plan.x==8. && bearing.z<-.7 && here.z< -8. && abs(here.x-16.5)<1.4 && abs(here.y-10.38)<1.2;
	float meter=fract(seed.x*1.37+seed.y*7.11+seed.z*3.8);
	if(!glazed || reserved || glass<.001 || (meter>=lit_fraction && roll_call.y<.001)) discard;
	float warmth=seed.y;
	vec3 tube=vec3(.33,.64,.74);
	vec3 bulb=mix(vec3(1.,.41,.105),vec3(1.,.77,.45),seed.z);
	vec3 tint=mix(tube,bulb,smoothstep(.17,.21,warmth));
	// High kitchen light, the cord of a roller blind and a stack of
	// books against the sill. Vary the silhouette, not just the colour.
	float ceiling=.46+.54*smoothstep(-.84,.76,pane.y);
	float detail=1.-smoothstep(30.,69.,d);
	float strength=ceiling*(.24+.45*seed.x);
	if(detail>0.) {
		vec3 eye=transpose(mat3(MODEL_MATRIX))*(mat3(INV_VIEW_MATRIX)*VIEW);
		vec2 ray=room_ray(eye,bearing,detail);
		vec2 inside=pane-ray*.165;
		vec2 lamp=inside-vec2(seed.x-.5,.61);
		float hot=exp(-dot(lamp,lamp)*4.);
		float cord=fill(inside-vec2(.24,.26),vec2(.012,.84),px)*step(.61,seed.z);
		float shelf=fill(inside+vec2(.36,-.05),vec2(.48,.03),px)*step(.7,seed.y);
		float ledge=-.87+seed.z*.19+.16*step(.57,seed.z)*step(.05,inside.x);
		float shape=smoothstep(ledge-px.y,ledge+px.y,inside.y);
		float shade=mix(1.,pleat_at(inside,px)*.55,drape(inside,seed));
		float reveal=fill(pane-ray*.089,vec2(elbow ? .948 : .758,.94),px);
		float room=shade*shape*ceiling*(.25+.52*seed.x+.38*hot);
		room*=1.-.76*max(shelf,cord);
		strength=mix(strength,room*reveal,detail);
	}
	strength*=.93-.93*sash_at(pane,px);
	// Air is drawn earlier. Lose the glow with distance as well.
	strength*=1.-smoothstep(28.,201.,d);
	vec3 lamp_color=meter<lit_fraction ? tint*strength : vec3(0.);
	if(roll_call.y>.001 && d<89.) {
		vec3 center=here-vec3(0.,pane.y,0.)-(abs(bearing.x)>.7 ? vec3(0.,0.,pane.x) : vec3(pane.x,0.,0.));
		vec3 offset=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(center,1.)).xyz;
		vec3 tangent=abs(bearing.x)>.7 ? MODEL_MATRIX[2].xyz : MODEL_MATRIX[0].xyz;
		float turned=clamp(dot(tangent,normalize(offset)),-.8,.8);
		float near_row=1.-smoothstep(24.,78.,length(offset));
		float held=roll_call.z*near_row;
		float breath=cos(roll_call.x*.9239978-max(length(offset)-6.,0.)*.205+center.y*.19);
		float on=max(smoothstep(-.41,.67,breath),held*.91);
		float wave=roll_call.y*(1.-smoothstep(53.,89.,d));
		vec2 q=pane-vec2((seed.y-.5)*.65*(1.-held)+turned*.21,.41*on+.27*held-.55);
		q/=1.+.4*held;
		q.x-=(.61-q.y)*.087*sin(seed.x*29.+breath);
		float aa=px.y+.016;
		float skull=length(q*vec2(.83,.71))-.165;
		float neck=abs(q.x)-.064;
		float shoulders=abs(q.x)-.068-.28*smoothstep(.23,.434,-q.y);
		float shape_sdf=min(skull,max(q.y,min(neck,shoulders)));
		float figure=1.-smoothstep(-aa,aa,shape_sdf);
		vec2 gaze_pt=vec2(abs(q.x-.04*turned)-.075,q.y-.009);
		float shine=1.-smoothstep(.015,.038+aa,length(gaze_pt));
		float shutter=smoothstep(-.82,-.01,pane.y+on-1.);
		float lit=on*(.23+.77*shutter)*(1.-.96*sash_at(pane,px));
		vec3 wake_color=mix(vec3(1.36,.33,.116),vec3(1.07,.62,.31),seed.z)*lit;
		wake_color*=1.-.99*figure;
		// The first outage wakes silhouettes, not an entire lit tower.
		wake_color*=.028;
		wake_color+=vec3(.12,.073,.039)*shine*held;
		lamp_color=mix(lamp_color,wake_color,wave);
	}
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(max(lamp_color,vec3(0.)))*.81 : lamp_color;
	ALPHA=glass;
}
