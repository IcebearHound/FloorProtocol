shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
#include "res://shaders/clock_shadow.gdshaderinc"

uniform vec4 paper : source_color;
uniform vec2 hands;
uniform float shadow_angle;
uniform vec3 touch; // descent, crook, side
uniform float separation;
varying vec2 dial;

void vertex() {
	// The face is the front cap of the original horizontal-axis cylinder.
	dial=VERTEX.xz*vec2(1.,-1.)/.228;
}

float shade(vec2 p, float angle, float a, float b, float r, float penumbra) {
	vec2 u=vec2(-sin(angle),cos(angle));
	float t=clamp(dot(p,u),a,b);
	return 1.-smoothstep(r-penumbra,r+penumbra,length(p-t*u));
}

void fragment() {
	vec2 p=dial;
	float r=length(p);
	float aa=max(.002,.54*fwidth(r));
	// The turned-down edge and a narrow printed chapter ring.
	float border=1.-smoothstep(.002,.003+aa,abs(r-.793));
	float patina=.93-.22*smoothstep(.81,1.,r)-.23*border;
	float grain=fract(52.982*fract(dot(floor(p*255.),vec2(.06711,.00584))));
	patina+=.024*(grain-.5);
	vec2 fall=vec2(-.037,.061);
	float hour=shade(p+fall*.45,hands.x,-.11,.47,.035,.019+aa);
	float minute=shade(p+fall*.73,hands.y,-.122,.758,.024,.024+aa);
	float second=shade(p+fall,shadow_angle,-.23,.857,.015+.009*separation,.015+aa);
	patina*=1.-.34*max(hour,minute);
	patina*=1.-(.56+.30*separation)*second;
	if (touch.x>.001) {
		vec2 q=p*vec2(touch.z,1.)-vec2(.29,1.18)*(1.-touch.x);
		float blur=.021+.075*(1.-touch.x)+.034*max(.0,q.y)+aa;
		float hand=1.-smoothstep(-blur,blur,reach(q,touch.y));
		patina*=1.-.887*hand;
	}
	vec3 tint=paper.rgb*vec3(1.,.974,.918);
	ALBEDO=tint*patina;
	ROUGHNESS=.73;
	SPECULAR=.26;
	// Old phosphor: enough for a dark-adapted eye, never a light source.
	EMISSION=vec3(.011,.014,.011)*patina;
}
