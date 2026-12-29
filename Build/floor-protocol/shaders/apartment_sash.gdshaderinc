// Measured in metres around the centre of one of the cut A01 openings.
// Both passes share a pane ID and the true 550 mm bottom light.
varying float pane_key;
uniform float wetness;

void vertex() {
	pane_key = INSTANCE_CUSTOM.r;
}

vec3 distant_glass(vec2 at, vec2 pixel, float sky) {
	vec2 border = vec2(.65,1.02) - abs(at);
	float ledge = min(border.x,border.y);
	float shadow = smoothstep(.0,.19,ledge);
	float rail = 1.-smoothstep(.025-pixel.y,.025+pixel.y,abs(at.y+.47));
	float side = 1.-smoothstep(.022-pixel.x,.022+pixel.x,abs(at.x-.238));
	side *= smoothstep(-.47-pixel.y,-.47+pixel.y,at.y);
	float bead = 1.-smoothstep(.02,.086,ledge);
	vec3 tint = mix(vec3(.055,.079,.076),vec3(.13,.20,.226),sky);
	tint *= (.72+.39*pane_key)*(.62+.38*shadow)*(1.-.1*wetness);
	vec3 frame = mix(vec3(.29,.29,.254),vec3(.124,.153,.133),bead);
	float grid = max(rail*min(1.,.03/pixel.y),side*min(1.,.026/pixel.x));
	return mix(tint,frame,max(bead*.65,grid*.67));
}
