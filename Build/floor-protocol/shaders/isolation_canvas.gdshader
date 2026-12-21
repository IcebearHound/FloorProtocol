shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The bound cross section is the finished mesh. Unroll each free edge
// from the lower fold, first the outer wing, then the overlapping one.
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic;
uniform float cinch : hint_range(0.,1.) = 0.;
varying float show_at;
void vertex() {
	float f=cinch;
	float type_id=UV2.y;
	show_at=-1.;
	if (type_id<.5) {
		float arc=PI-UV2.x;
		float d=abs(arc);
		float wing=sign(arc);
		float sweep=wing>0. ? smoothstep(.084,.485,f) : smoothstep(.338,.746,f);
		float angle=min(d,sweep*(wing>0. ? 3.65 : 2.69));
		float free_part=d-angle;
		float radius=.116;
		vec2 root=vec2(.117*(1.-cos(angle)),sin(angle)*.14);
		vec2 loose=root+free_part*radius*vec2(sin(angle),cos(angle));
		float laying=smoothstep(.0,.134,f);
		loose.y*=wing*laying;
		float ripple=sin(61.*VERTEX.x+arc*5.)+.75*sin(34.*VERTEX.x-arc*7.);
		loose.x+=.012+.006*ripple*clamp(free_part,0.,1.);
		loose.y+=.006*sin(47.*VERTEX.x+arc*3.1);
		loose.x=max(.002,loose.x);
		float slack=smoothstep(.0,.75,free_part);
		VERTEX.yz=mix(VERTEX.yz,loose,slack);
		VERTEX.x+=slack*(.004*ripple+.017*sin(arc*6.7)*abs(VERTEX.x));
		NORMAL=normalize(mix(NORMAL,vec3(.16*ripple,-cos(angle),wing*sin(angle)),slack));
	} else if (type_id<1.5) {
		float gather=smoothstep(.206,.675,f);
		VERTEX.y*=gather;
		VERTEX.x*=1.+.31*(1.-gather);
	} else if (type_id<2.5) {
		show_at=.68;
	} else if (type_id<3.5) {
		// Tighten each of the two bands from bottom to top.
		show_at=(VERTEX.x<0. ? .71 : .76)+.127*abs(3.1415926-UV2.x)/PI;
	} else {
		show_at=.887+.037*UV2.x;
	}
}
void fragment() {
	if (cinch<show_at) { discard; }
	// The loose ends first show the inside, then roll over to show
	// the outside. Receive the player's light on either face.
	NORMAL=faceforward(NORMAL,-VIEW,NORMAL);
	vec3 pigment=COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		pigment=mix(pigment/12.92,pow((pigment+vec3(.055))/1.055,vec3(2.4)),step(vec3(.04045),pigment));
	}
	ALBEDO=texture(weave,UV).rgb*pigment;
	ROUGHNESS=.91;
}
