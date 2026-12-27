shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never;

// Only water is painted on the pane. Sidestepping reveals the real
// figure and wall at their own depths behind the fingerprints.
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D salt : repeat_disable, filter_linear_mipmap;
uniform vec3 sky;
uniform vec2 press;
uniform vec2 mouth;
uniform vec2 trails;
uniform float age;
uniform float wet;
uniform float away;
uniform float beam;
varying vec2 pane;

void vertex() {
	pane=VERTEX.xy;
}

// Metres below one pad. The glint travels with the meniscus; the
// irregular edge is fixed to the pane, even when a rivulet runs back.
vec2 rivulet(vec2 offset, float extent, float fleck, float aa) {
	float y=-offset.y;
	float x=offset.x+.0022*sin(y*92.+offset.x)+.0014*sin(y*149.)+.003*(fleck-.27);
	float track=1.-smoothstep(.0007,.0026+aa,abs(x));
	track*=smoothstep(-.004,.002,y)*(1.-smoothstep(extent,extent+.003,y));
	vec2 bulb=vec2(x,(y-extent)*.69);
	float bead=1.-smoothstep(.0033,.0059+aa,length(bulb));
	float light=1.-smoothstep(.0006,.0032+aa,length(bulb-vec2(-.0019,.0016)));
	float ridge=1.-smoothstep(.0002,.0014+aa,abs(x-.0016));
	return vec2(max(.63*track,bead),max(light,.47*ridge*track))*smoothstep(.0,.009,extent);
}

void fragment() {
	vec2 uv=pane*vec2(.73,.63)+vec2(.65,.3);
	float mist=texture(grain,uv).r;
	float bead=texture(grain,uv*vec2(1.7,1.2)).g;
	float run=texture(grain,uv*vec2(1.35,.71)+vec2(.21,age*.017)).r;
	vec2 p=pane+vec2(mist-.22,run-.24)*.009;
	float vapor=length((p-mouth)*vec2(1.,1.25))+.119*(mist-.19);
	float cloud=1.-smoothstep(.04,.287+.068*wet,vapor);
	float rim=1.-smoothstep(.35,.46,abs(p.x));
	vec2 print_uv=(p-press)*vec2(-1.,1.)/vec2(.154,.214)+.5;
	float mark=texture(salt,print_uv).r;
	float peel=texture(salt,print_uv-vec2(.009,.106*away)).r;
	float trace=clamp(.92*smoothstep(.027,.39,mark)+.26*smoothstep(.038,.36,peel),0.,1.);
	float oil=1.-smoothstep(.042,.203,length(p-press)+.092*(run-.26));
	float moisture=max(cloud,.88*oil);
	float drop=smoothstep(.275,.425,bead);
	// Use the local sky shared by dark TV glass; no luminous cut-out
	// at night. A torch can still catch the ridges after she lets go.
	vec3 falloff=vec3(.21,.24,.23)*(.4+.86*mist+.43*run+.4*drop);
	float daylight=smoothstep(.066,.38,sky.g);
	vec3 cold=falloff*(.17+.8*daylight+.52*beam);
	vec3 deposit=mix(vec3(.01,.016,.02),cold*1.7,drop);
	float film=moisture*(.143+.24*mist+.084*drop);
	float oil_mark=trace*(.52+.23*away);
	float opacity=film*(1.-oil_mark)+oil_mark;
	vec3 color=(cold*film*(1.-oil_mark)+deposit*oil_mark)/max(opacity,.0001);
	float aa=clamp(fwidth(pane.x),.0003,.004);
	vec2 pad=pane-press;
	if (abs(pad.x)<.055 && pad.y<-.05 && pad.y>-.33) {
		vec2 drip=max(rivulet(pad-vec2(-.025,-.078),trails.x,bead,aa),
				rivulet(pad-vec2(.029,-.077),trails.y,bead,aa));
		vec3 sheen=mix(vec3(.006,.012,.013),vec3(.82,.92,.96),drip.y*(.24+.63*daylight+.53*beam));
		color=mix(color,sheen,drip.x);
		opacity=max(opacity,.89*drip.x);
	}
	ALBEDO=OUTPUT_IS_SRGB ? pow(color,vec3(.455)) : color;
	ALPHA=clamp(rim*wet*opacity,0.,.87);
}
