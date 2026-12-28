shader_type spatial;
render_mode unshaded;

uniform sampler2D daylight : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D homecoming : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float elapsed = 0.;
uniform bool indoors = false;

// Each dab follows one printed tread (heel and toe together), from the
// balcony to the frame. No wipe or dissolve across the stationary lettering.
float tread(vec2 p, vec2 center, vec2 radius, float when) {
	vec2 local = p-center;
	local.x += .94*local.y;
	float inside = 1.-smoothstep(.71,1.,length(local/radius));
	return inside*smoothstep(when,when+.19,elapsed);
}

void fragment() {
	vec2 p = UV*vec2(1774.,887.);
	vec3 sun = texture(daylight,UV).rgb;
	vec3 wet = texture(homecoming,UV).rgb;
	float prints = tread(p,vec2(1379.,575.),vec2(25.,14.),.68);
	prints = max(prints,tread(p,vec2(1334.,597.),vec2(27.,17.),1.27));
	prints = max(prints,tread(p,vec2(1341.,627.),vec2(30.,18.),1.97));
	prints = max(prints,tread(p,vec2(1277.,655.),vec2(35.,25.),2.64));
	prints = max(prints,tread(p,vec2(1296.,698.),vec2(38.,31.),3.48));
	prints = max(prints,tread(p,vec2(1212.,746.),vec2(44.,38.),4.18));
	prints = max(prints,tread(p,vec2(1244.,819.),vec2(54.,49.),5.47));
	prints = max(prints,tread(p,vec2(1143.,889.),vec2(61.,52.),6.48));
	// Change only the two umbrella locations while the resident's back
	// is turned. Counting footsteps never depends on the direction of view.
	float umbrella = indoors ? max(1.-smoothstep(521.,568.,p.x),smoothstep(1414.,1464.,p.x)) : 0.;
	// Dense wet ink has to survive the backlight and the timber's glare
	// at platform viewing distance. Leave the floor between treads alone.
	float damp = prints*smoothstep(.085,.33,sun.r-wet.r);
	vec3 ink = mix(sun,wet,max(prints,umbrella))*(1.-.49*damp);
	vec2 frame = min(UV,1.-UV)*vec2(2.,1.);
	ALBEDO = ink * vec3(1.05,1.005,.917)*(.86+.14*smoothstep(0.,.039,min(frame.x,frame.y)));
}
