// One solid playing surface, one lens. Leave the floor, the actors and all
// interactables at physical depth. Fold only distant scenery towards the
// outside of the room, along the viewing ray. The virtual point may be
// seventy metres overhead; its depth must never hit the street above.
uniform vec3 anchor;
uniform int night = 2;
uniform float seconds = 0.;
uniform float pall = 0.;
uniform float shock = 0.;
uniform float opening = 0.;

vec4 fold_point(vec3 p, vec3 eye) {
	vec3 high = (p-vec3(3.6,4.1,14.8)) / max(vec3(.1),vec3(15.,6.9,26.)-eye);
	vec3 low = (-p-vec3(3.6,.72,12.)) / max(vec3(.1),vec3(15.,13.,23.)+eye);
	vec3 extra = max(high,low);
	float scale = 1. / (1.+max(0.,max(extra.x,max(extra.y,extra.z))));
	return vec4(mix(eye,p,scale),scale);
}

vec3 vapour() {
	if (night == 3) { return vec3(.175,.286,.319); }
	if (night == 4) { return vec3(.192,.077,.115); }
	return mix(vec3(.282,.049,.038),vec3(.152,.214,.242),pall);
}

vec3 lantern_fire() {
	if (night == 3) { return vec3(.97,.72,.43); }
	if (night == 4) { return vec3(1.23,.654,.201); }
	return mix(vec3(1.2,.225,.052),vec3(.77,.95,1.09),pall);
}
