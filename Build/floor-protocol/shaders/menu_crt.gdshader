shader_type spatial;
render_mode unshaded, cull_disabled;
// One 4 fps CCTV atlas, one ghost exposure. No decoder, viewport or CPU timer.
uniform sampler2D surveillance_atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D impostor_overlay : source_color, filter_linear, repeat_disable;
uniform float animation_speed : hint_range(0.0,2.0) = 1.0;
uniform float horror_strength : hint_range(0.0,1.0) = 0.85;
uniform float preview_time = -1.0;
uniform sampler2D archive : source_color, filter_linear, repeat_disable;
uniform float archive_mix : hint_range(0.0,1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float envelope(float time,float start,float end,float feather) {
	return smoothstep(start,start+feather,time)*(1.0-smoothstep(end-feather,end,time));
}
// Grade signal and grain in display space on both renderers. Otherwise linear
// sampling on Forward+ makes the face dark while leaving synthetic grain bright.
vec3 display_signal(vec3 color) {
	return OUTPUT_IS_SRGB ? color : pow(max(color,vec3(0.0)),vec3(1.0/2.2));
}
vec3 screen_output(vec3 color) {
	return OUTPUT_IS_SRGB ? color : pow(max(color,vec3(0.0)),vec3(2.2));
}
vec3 recording(vec2 uv,float time) {
	float frame=mod(floor(time*4.0),48.0);
	vec2 cell=vec2(mod(frame,8.0),floor(frame/8.0));
	// Keep linear filtering inside each frame, including at the curved corners.
	vec2 inset=vec2(0.5/192.0,0.5/144.0);
	return texture(surveillance_atlas,(cell+clamp(uv,inset,vec2(1.0)-inset))/vec2(8.0,6.0)).rgb;
}
void fragment() {
	float time=mix(TIME*animation_speed,preview_time,step(0.0,preview_time));
	float phase=mod(time,19.5);
	float haunting=envelope(phase,9.8,13.4,0.85)*horror_strength;
	float signal_loss=envelope(phase,13.5,14.5,0.2)*horror_strength;
	float tearing=envelope(mod(time,5.7),2.7,3.25,0.12);
	float band=1.0-smoothstep(0.012,0.042,abs(UV.y-fract(time*0.37)));
	vec2 uv=UV;
	uv.x+=sin(uv.y*96.0+time*19.0)*0.0018;
	uv.x+=band*tearing*(hash(vec2(floor(time*12.0),2.0))-.5)*0.085;
	uv.y=fract(uv.y+signal_loss*0.016*sin(time*6.0));
	float noise=hash(floor(uv*vec2(192.0,144.0))+vec2(floor(time*13.0),floor(time*7.0)));
	float grey=dot(display_signal(recording(uv,time)),vec3(.299,.587,.114));
	float roll=1.0-0.28*envelope(fract(uv.y-time*.11),.08,.28,.06);
	float scan=.88+.12*sin(uv.y*144.0*3.141593);
	vec3 phosphor=vec3(.38,.80,.65)*(grey*1.7+.035)*roll*scan;
	phosphor+=(noise-.5)*vec3(.075,.12,.09);

	// A displaced second exposure shares the game's authored impostor face.
	vec2 face_uv=vec2(.24,.12)+uv*vec2(.70,.88);
	face_uv.x+=.012*sin(time*1.7)+band*.016;
	float face_grey=dot(display_signal(texture(impostor_overlay,clamp(face_uv,vec2(0.0),vec2(1.0))).rgb),vec3(.299,.587,.114));
	float face_mask=1.0-smoothstep(.60,1.0,length((uv-vec2(.55,.60))/vec2(.43,.62)));
	float face=smoothstep(.07,.59,face_grey);
	vec3 apparition=vec3(.73,.85,.72)*face;
	phosphor=mix(phosphor,apparition,haunting*face_mask*.88);
	// The loss of signal stays inside the tube: dark red bleed, not a white flash.
	phosphor=mix(phosphor,vec3(.32,.045,.025)*(noise*.55+.35),signal_loss*.72);
	phosphor+=haunting*band*vec3(.13,.035,.018);
	vec2 p=UV*2.0-1.0;
	float edge=1.0-smoothstep(.90,1.0,max(abs(p.x)*.98,abs(p.y)));
	float vignette=max(.12,1.0-.40*dot(p,p));
	phosphor=max(vec3(0.0),phosphor)*vignette;
	ALBEDO=screen_output(mix(vec3(.006,.012,.010),phosphor,edge));
	EMISSION=screen_output(phosphor)*edge*.55;
	if (archive_mix > 0.0) {
		ALBEDO=mix(ALBEDO,texture(archive,UV).rgb,archive_mix);
		EMISSION*=1.0-archive_mix;
	}
}
