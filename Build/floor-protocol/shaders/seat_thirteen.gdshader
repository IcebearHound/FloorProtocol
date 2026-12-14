shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;

// Coordinates on the canteen wall, in metres. The host's meal clock
// supplies the gesture; even the last tilt stops on pause.
uniform float density;
uniform float lift;
uniform float turn;

float limb(vec2 p, vec2 a, vec2 b, float r, float s) {
	vec2 v=b-a;
	float t=clamp(dot(p-a,v)/dot(v,v),0.,1.);
	return length(p-mix(a,b,t))-mix(r,s,t);
}

void fragment() {
	vec2 p=vec2(UV.x-.5,.5-UV.y)*vec2(2.5,2.25);
	vec2 n=vec2(-.09+.097*turn,.151+.06*turn);
	vec2 ear=n+vec2(-.088+.15*turn,.189-.012*lift);
	float body=limb(p,vec2(.04,-.63),vec2(-.019,.005),.38,.376);
	body=min(body,limb(p,vec2(-.31,-.024),vec2(.303,-.088),.145,.162));
	body=min(body,limb(p,vec2(.06,.02),ear,.16,.098));
	float a=.36-.65*turn;
	vec2 h=mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a)))*(p-ear);
	body=min(body,(length((h-vec2(.0,.054))*vec2(1.,.83))-.158));
	body=min(body,limb(h,vec2(-.037,.05),vec2(-.017,-.10),.128,.102));
	body=min(body,limb(p,vec2(.305,-.09),vec2(.539,-.52),.14,.092));
	vec2 elbow=vec2(-.586,-.394);
	vec2 wrist=vec2(-.666+.207*lift,-.231+.518*lift);
	body=min(body,limb(p,vec2(-.326,-.043),elbow,.129,.092));
	body=min(body,limb(p,elbow,wrist,.10,.048));
	vec2 knuckle=wrist+vec2(.047,.074);
	float hand=limb(p,wrist,knuckle,.051,.063);
	for(int i=0;i<4;i++) {
		float f=float(i);
		vec2 end=knuckle+vec2(.131-.019*f,.049-.032*f);
		hand=min(hand,limb(p,knuckle+vec2(.004,.042-.023*f),end,.019,.013));
		hand=min(hand,limb(p,end,end+vec2(.009,-.062+.012*f),.014,.009));
	}
	vec2 tip=vec2(-.262,-.379+.609*lift);
	for(int i=-1;i<=1;i+=2) {
		vec2 off=vec2(.0,float(i)*.023);
		hand=min(hand,limb(p,knuckle+1.2*off-.4*(tip-knuckle),tip+off*.41,.010,.005));
	}
	float umbra=1.-smoothstep(-.038,.041,body);
	umbra=max(umbra,1.-smoothstep(-.008,.019,hand));
	ALBEDO=vec3(.009,.012,.01);
	ALPHA=density*umbra*smoothstep(-.65,-.14,p.y);
}
