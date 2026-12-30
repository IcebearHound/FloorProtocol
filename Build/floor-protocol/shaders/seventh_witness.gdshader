shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, skip_vertex_transform;
#include "res://shaders/seventh_fold.gdshaderinc"

uniform sampler2D face : filter_linear_mipmap,repeat_disable;
uniform float scrutiny = 0.;
uniform float hinge = 0.;
uniform float approach = 0.;
uniform vec2 glance;
uniform float lamp_energy = 1.;
varying vec3 skin;
varying float angle_light;

void vertex() {
	// The print stretches across bowed ribs, with a projecting brow, nose
	// and hanging edges. Its lower edge is free to follow the head late.
	vec2 q = UV-.5;
	float edge = smoothstep(.15,.49,abs(q.x));
	float droop = smoothstep(.19,.92,UV.y);
	float sway = sin(q.y*6.2+seconds*1.77+q.x*2.2);
	vec3 v = VERTEX;
	v.z += .133-.56*q.x*q.x-.26*q.y*q.y;
	v.z += .048*exp(-260.*q.x*q.x-52.*q.y*q.y);
	v.z += edge*droop*.031*cos(q.x*56.+seconds*1.53);
	v.x += .024*sway*edge*droop+.011*glance.x*droop;
	v.y += .007*sway*edge;
	if (night==2) {
		v.z += .042*hinge*smoothstep(.52,.96,UV.y);
		v.y -= .023*sin(5.*q.x)*hinge;
	} else if (night==3) {
		v.y -= .095*hinge*smoothstep(.64,.86,UV.y);
	} else {
		float jaw = smoothstep(.61,.69,UV.y)*(1.-smoothstep(.18,.297,abs(q.x)));
		v.y -= jaw*(.071+.019*sin(7.*seconds))*hinge;
		v.z -= .053*jaw*hinge;
	}
	vec3 p = (MODEL_MATRIX*vec4(v,1.)).xyz-anchor;
	vec4 pushed = fold_point(p,CAMERA_POSITION_WORLD-anchor);
	skin = vec3(UV,1.)*pushed.w;
	angle_light = .89-.31*edge+.09*sin(q.x*5.+seconds*.8);
	VERTEX = (VIEW_MATRIX*vec4(anchor+pushed.xyz,1.)).xyz;
}

void fragment() {
	vec2 uv = skin.xy/skin.z;
	float side = uv.x<.5 ? -1. : 1.;
	float lower = smoothstep(.26,.54,uv.y);
	float outside = smoothstep(.216,.465,abs(uv.x-.5));
	vec2 tap = uv;
	// Wet rice paper creases under the smile. The hinged mouth on the
	// carved mask opens on the cut; the silk has no face underneath it.
	if (night==3) {
		vec2 lip = (uv-vec2(.5,.585))*vec2(2.7,5.2);
		tap.y += .098*hinge*lip.x*lip.x*(1.-smoothstep(.22,.61,length(lip)));
		tap.y += .006*lower*outside*sin(uv.y*24.+seconds*2.8);
	} else if (night==2) {
		tap.x += .006*lower*sin(uv.x*58.+seconds*2.31+uv.y*5.);
	} else {
		tap.x += side*.015*hinge*smoothstep(.58,.92,uv.y);
	}
	vec4 dye = texture(face,tap);
	if (dye.a < .41) { discard; }
	// The edges break into narrow strips rather than showing the edge
	// of the printed sheet when a visitor looks up under the costume.
	float fray = .51+.49*sin(floor(uv.x*248.)*117.73);
	if (night!=4 && uv.y>.84+.158*fray) { discard; }
	if (uv.y<.018*fray) { discard; }
	vec3 tint = night==2 ? vec3(1.14,.787,.66) : (night==3 ? vec3(.84,1.,1.04) : vec3(1.,.872,.739));
	float skim = .38+.61*smoothstep(.03,.21,uv.y)*(1.-.69*smoothstep(.63,1.,uv.y));
	vec3 lit = dye.rgb*tint*angle_light*skim;
	if (night!=2) {
		vec2 socket = night==3 ? vec2(.114,.382) : vec2(.124,.447);
		vec2 offset = uv-vec2(.5+side*socket.x,socket.y)-glance*vec2(.018,.008);
		float dark = 1.-smoothstep(.06,.225,max(dye.g,dye.r));
		float spark = 1.-smoothstep(.002,.006+fwidth(uv.x),length(offset));
		vec3 gleam = night==3 ? vec3(1.32,.95,.68) : vec3(1.4,.244,.034);
		lit += gleam*scrutiny*dark*(spark+.67*exp(-length(offset)*69.));
	} else {
		// A single red thread lifts between the hands. Do not put eyes on her.
		lit += vec3(.31,.044,.018)*hinge*exp(-abs(uv.y-.507+.15*abs(uv.x-.5))*101.);
	}
	float fibre = .98+.02*sin(uv.y*1654.);
	lit *= lamp_energy*fibre*(1.+shock*.21);
	float hem = night==4 ? 0. : smoothstep(.77,.997,uv.y);
	lit = mix(lit,vapour()*.35,max(hem,.53*(1.-approach)));
	ALBEDO = OUTPUT_IS_SRGB ? lit : pow(max(lit,vec3(.0)),vec3(2.2));
}
