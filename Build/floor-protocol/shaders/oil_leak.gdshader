shader_type spatial;
render_mode cull_disabled, unshaded;

uniform vec2 speed;
varying float light;

void vertex() {
	float phase=fract(INSTANCE_CUSTOM.r+speed.x*(.34+INSTANCE_CUSTOM.g*.221));
	light=INSTANCE_CUSTOM.b;
	VERTEX.y*=.32+.55*phase;
	VERTEX*=smoothstep(.0,.1,phase)*smoothstep(.0,.11,1.-phase)*speed.y;
	VERTEX.y+=phase*4.99;
	VERTEX.x+=.13*sin(phase*5.+INSTANCE_CUSTOM.g*13.);
}
void fragment() {
	vec3 oil=mix(vec3(.071,.04,.026),vec3(1.,.338,.109),light*light*light);
	ALBEDO=OUTPUT_IS_SRGB?oil:pow(oil,vec3(2.2));
}
