shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;

// One light behind T08's existing north sash. +U runs west, so the
// mullion is on the left. The print is on the glass, not on the figure.
uniform sampler2D umbrella : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D wet_hand : filter_linear_mipmap, repeat_disable;
uniform float warmth : hint_range(0.,1.);
uniform float retreat : hint_range(0.,1.);
uniform float condensation : hint_range(0.,1.);
uniform bool last;

void fragment(){
	vec2 v=UV-.5;
	vec2 ray=vec2(dot(VIEW,TANGENT),dot(VIEW,BINORMAL));
	vec2 back=v+ray*vec2(.19,-.18);
	float d=max(fwidth(v.x),.003);
	float u=back.x;
	// The open side of the curtain shifts as the viewer passes the kiosk.
	float drape=smoothstep(.305,.36,abs(u+.074));
	float fluting=.72+.24*cos(48.*u)+.04*sin(81.*u);
	float lamp=exp(-2.85*dot(back-vec2(-.14,-.12),back-vec2(-.14,-.12)));
	vec3 bulb=mix(vec3(.84,.41,.17),vec3(1.9,1.35,.71),lamp);
	bulb*=mix(1.,.33*fluting,drape)*(.94-.42*v.y);
	vec3 shade=mix(vec3(.032,.048,.064),vec3(.14,.15,.13)*fluting,drape);

	if(last){
		// Only the upper body fits. A reflection moves in the opposite
		// direction to the room. The rain print does not move at all.
		vec2 person=(v+ray*vec2(.081,-.078)-vec2(.075,.42-retreat*.042))
			*vec2(1.25,.494)*(1.-.18*retreat)+.5;
		vec4 cloak=texture(umbrella,person);
		vec3 pigment=OUTPUT_IS_SRGB ? pow(cloak.rgb,vec3(2.2)) : cloak.rgb;
		vec3 crimson=pigment*vec3(2.2,1.15,1.12)+vec3(.007,.009,.01);
		bulb=mix(bulb,crimson,cloak.a*(1.-smoothstep(.43,.8,retreat))*(1.-drape*.88));
		float print_mask=texture(wet_hand,(v-vec2(.063,.008))*vec2(3.7,2.33)+.5).r;
		bulb=mix(bulb,vec3(.043,.049,.042),clamp(print_mask*2.15,0.,1.)*condensation);
	}
	vec3 inside=mix(shade,bulb,warmth);
	float reflected=smoothstep(.004,.012+2.*d,abs(v.x+.3*v.y-ray.x*.16-.24));
	inside+=vec3(.054,.088,.11)*(1.-reflected)*.29;
	float frame=min(abs(v.x+.42/1.896),abs(v.y+.48/1.88));
	vec3 room=mix(vec3(.07,.085,.089),inside,smoothstep(.016-d,.022+d,frame));
	ALBEDO=OUTPUT_IS_SRGB ? pow(room,vec3(.455)) : room;
}
