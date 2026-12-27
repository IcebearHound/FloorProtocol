float fill(vec2 at, vec2 radius, vec2 pixel) {
	vec2 box = 1.0 - smoothstep(radius - pixel, radius + pixel, abs(at));
	return box.x * box.y;
}

vec3 occupants(vec3 bay) {
	vec3 h = fract(bay * vec3(.1031,.11369,.13787));
	h += dot(h,h.yzx + 19.19);
	return fract((h.xxy+h.yzz)*h.zyx);
}

// Keep the lit room, its plaster reveal and the adjoining curtain on
// one 4 m storey grid. The elbow returns 3 m off the main elevation.
vec2 locate_bay(vec3 pos, vec3 axis, bool corner_plan, float house_no, out vec3 seed, out bool glazed) {
	bool side=abs(axis.x)>.7;
	float span=side ? pos.z : pos.x;
	float storey=floor(pos.y*.25);
	float interval=corner_plan ? 6. : 3.;
	float first=corner_plan ? (side ? -7.5 : 1.5) : 2.5;
	if(corner_plan && !side && axis.z<-.7 && pos.z< -8.) first=10.5;
	float bay=floor((span-first)/interval+.5);
	bool end_wall=!corner_plan && !side;
	glazed=!end_wall || abs(span-8.5)<2.;
	seed=occupants(vec3(bay+47.,storey+21.,house_no+dot(axis,vec3(13.,0.,5.))));
	float center=end_wall ? 8.5 : first+bay*interval;
	return vec2(span-center,pos.y-storey*4.-2.38);
}

float drape(vec2 pane, vec3 seed) {
	return step(.48,seed.x)*(1.-smoothstep(.01,.12,pane.x*sign(seed.y-.5)+.76-seed.y*.89));
}

float pleat_at(vec2 pane,vec2 px) {
	return .78+.18*cos(pane.x*41.)*(1.-smoothstep(.02,.083,px.x));
}

float sash_at(vec2 pane,vec2 px) {
	float transom=1.-smoothstep(.028,.045+px.y,abs(pane.y-.48));
	float mullion=1.-smoothstep(.027,.041+px.x,abs(pane.x-.42));
	return max(mullion,transom);
}
