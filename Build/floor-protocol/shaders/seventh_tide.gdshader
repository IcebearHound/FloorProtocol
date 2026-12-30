shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, skip_vertex_transform;
#include "res://shaders/seventh_fold.gdshaderinc"

uniform sampler2D face : filter_linear_mipmap,repeat_disable;
uniform vec4 idol; // centre and width of the effigy above the return door
uniform float drowned = 0.;
varying vec4 ripple;

void vertex() {
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz-anchor;
	vec4 pushed = fold_point(p,CAMERA_POSITION_WORLD-anchor);
	ripple = vec4(p*pushed.w,pushed.w);
	VERTEX = (VIEW_MATRIX*vec4(anchor+pushed.xyz,1.)).xyz;
}

void fragment() {
	vec3 p = ripple.xyz/ripple.w;
	vec3 eye = CAMERA_POSITION_WORLD-anchor;
	vec3 ray = normalize(p-eye);
	vec2 current = p.xz+vec2(.317,-.54)*seconds;
	float run = length(p.xz-vec2(0.,-9.35));
	float crest = sin(4.8*run-seconds*12.)*exp(-.088*run);
	float wave = sin(9.6*current.x+6.13*current.y)+.61*sin(current.x*5.49-current.y*13.9);
	float fret = sin(42.*current.y+15.*current.x+.83*wave);
	float band = wave+.46*fret+.67*crest;
	float mirror = pow(clamp(1.+ray.y,0.,1.),3.);
	vec3 lit = mix(vec3(.013,.035,.048),vec3(.158,.248,.27),mirror);
	lit += vec3(.08,.14,.16)*smoothstep(1.56,2.18,band)*mirror;
	// A long, broken reflection from the funeral moon and each boat lamp.
	float moon = exp(-21.*abs(ray.x+.51+band*.11))*smoothstep(.16,.74,-ray.z);
	lit += vec3(.52,.71,.74)*moon*mirror;
	float wick = smoothstep(.72,.99,sin(2.75*p.x+.18*band))*smoothstep(.45,.98,cos(.96*p.z+band));
	lit += vec3(.53,.284,.09)*wick*mirror*(1.-drowned);
	// Reflect the apparition in the same moving plane, without a viewport.
	if (ray.z>.01) {
		vec3 reflected = p+vec3(ray.x,-ray.y,ray.z)*(idol.z-p.z)/ray.z;
		vec2 uv = vec2(.5)-(reflected.xy-idol.xy)/max(.01,idol.w);
		uv += vec2(.016*band,.025*wave);
		vec4 portrait = texture(face,uv);
		float frame = 1.-smoothstep(.43,.5,max(abs(uv.x-.5),abs(uv.y-.5)));
		lit = mix(lit,portrait.rgb*vec3(.47,.57,.6),frame*portrait.a*mirror*step(p.z,idol.z));
	}
	float wake = abs(abs(p.x)-1.54)+.05*wave;
	lit += vec3(.16,.26,.28)*(1.-smoothstep(.0,.19,wake))*(.31+shock)*(1.-drowned);
	lit = mix(lit,vapour()*.53,smoothstep(18.,65.,length(eye-p)));
	ALBEDO = OUTPUT_IS_SRGB ? lit : pow(max(lit,vec3(.0)),vec3(2.2));
}
