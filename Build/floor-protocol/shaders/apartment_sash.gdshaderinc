// Measured in metres around the centre of one of the cut A01 openings.
// Both passes share a pane ID and the true 550 mm bottom light.
#include "res://shaders/veranda_weave.gdshaderinc"

varying float pane_key;
varying float privacy;
uniform float wetness;

void vertex() {
	pane_key = INSTANCE_CUSTOM.r;
	privacy = INSTANCE_CUSTOM.g;
}

vec4 old_curtain(vec2 at,vec2 dx,vec2 dy) {
	float left=pane_key<.5 ? -1. : 1.;
	float width=.17+.83*fract(pane_key*11.7);
	float edge=.644+at.x*left;
	float soft=max(.012,.52*(abs(dx.x)+abs(dy.x)));
	float coverage=1.-smoothstep(width-soft,width+soft,edge);
	coverage*=privacy*smoothstep(.15,.24,pane_key)*(1.-smoothstep(.934,.988,at.y));
	vec3 cloth=vec3(0.);
	if (coverage>0.) {
		vec2 p=vec2(edge/width,.5-at.y*.505);
		vec2 rate=vec2(left/width,-.505);
		cloth=sample_piece(vec2(1.),p,dx*rate,dy*rate);
		if (OUTPUT_IS_SRGB) cloth*=cloth;
		cloth*=pane_key<.43 ? vec3(.49,.635,.692) : vec3(.939,.817,.721);
	}
	return vec4(cloth,coverage);
}

vec3 distant_glass(vec2 at, vec2 pixel, float sky, vec4 drape) {
	vec2 border = vec2(.65,1.02) - abs(at);
	float ledge = min(border.x,border.y);
	float shadow = smoothstep(.0,.19,ledge);
	float rail = 1.-smoothstep(.025-pixel.y,.025+pixel.y,abs(at.y+.47));
	float side = 1.-smoothstep(.022-pixel.x,.022+pixel.x,abs(at.x-.238));
	side *= smoothstep(-.47-pixel.y,-.47+pixel.y,at.y);
	float bead = 1.-smoothstep(.02,.086,ledge);
	vec3 tint = mix(vec3(.057,.082,.081),vec3(.156,.219,.243),sky);
	tint *= (.48+.77*pane_key)*(.62+.38*shadow)*(1.-.1*wetness);
	tint=mix(tint,drape.rgb*(.51+.36*shadow),.81*drape.a);
	vec3 frame = mix(vec3(.29,.29,.254),vec3(.124,.153,.133),bead);
	float grid = max(rail*min(1.,.03/pixel.y),side*min(1.,.026/pixel.x));
	return mix(tint,frame,max(bead*.65,grid*.67));
}
