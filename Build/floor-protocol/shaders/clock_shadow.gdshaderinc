// In the plane of the clock, Y up. All receivers see the same joints;
// the finger that touches the spindle is the last to straighten.
uniform vec4 flex; // thumb, middle, ring, little

float taper(vec2 p, vec2 a, vec2 b, float base, float tip) {
	vec2 axis=b-a;
	float w=clamp(dot(p-a,axis)/dot(axis,axis),0.,1.);
	return length(p-a-w*axis)-mix(base,tip,w);
}

float finger(vec2 p, vec2 root, vec2 one, vec2 two, vec2 nail, float r) {
	float d=taper(p,root,one,r*1.22,r*.96);
	d=min(d,taper(p,one,two,r*1.035,r*.77));
	return min(d,taper(p,two,nail,r*.83,r*.72));
}

float reach(vec2 p, float curl) {
	float d=taper(p,vec2(-.42,1.64),vec2(-.42,1.08),.207,.179);
	d=min(d,taper(p,vec2(-.424,1.03),vec2(-.411,.857),.212,.286));
	d=min(d,taper(p,vec2(-.582,.851),vec2(-.207,.752),.134,.183));
	// A curling thumb, crook of the index, three trailing fingers.
	d=min(d,finger(p,vec2(-.151,.894),vec2(.061,.782),
			vec2(.176-.038*curl,.616)+vec2(-.049,.037)*flex.x,
			vec2(.18-.056*curl,.458+.098*curl)+vec2(-.112,.117)*flex.x,.075));
	d=min(d,finger(p,vec2(-.221,.666),vec2(-.158-.072*curl,.399+.043*curl),
			vec2(-.115-.049*curl,.184+.151*curl),vec2(-.044-.072*curl,.022+.243*curl),.065));
	d=min(d,finger(p,vec2(-.366,.717),vec2(-.373-.063*curl,.438+.054*curl),
			vec2(-.412-.039*curl,.252+.117*curl)+vec2(.012,.07)*flex.y,
			vec2(-.39-.032*curl,.119+.204*curl)+vec2(.096,.164)*flex.y,.066));
	d=min(d,finger(p,vec2(-.516,.78),vec2(-.553-.054*curl,.513+.058*curl),
			vec2(-.616-.057*curl,.378+.047*curl)+vec2(.017,.073)*flex.z,
			vec2(-.613-.02*curl,.229+.119*curl)+vec2(.108,.146)*flex.z,.06));
	d=min(d,finger(p,vec2(-.617,.833),vec2(-.711-.067*curl,.648),
			vec2(-.793-.068*curl,.543+.034*curl)+vec2(-.011,.067)*flex.w,
			vec2(-.826-.022*curl,.423+.091*curl)+vec2(.092,.14)*flex.w,.049));
	return d;
}
