shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// World-space banks erase a teammate from the feet up. Each eye also has
// an innermost layer on its own lens to cover the actual floor crossing.
uniform sampler2D ash : repeat_enable, filter_linear_mipmap;
uniform vec3 breath; // obscurity, event seconds, direction
varying vec2 seed;
varying float envelope;

void vertex() {
	float n=float(INSTANCE_ID);
	seed=fract(vec2(.723,.381)*n);
	float a=n*2.39996+breath.y*breath.z*(.81+seed.x);
	float spread=(1.-breath.x)*1.92+.23+.57*seed.y;
	vec3 centre=MODEL_MATRIX[3].xyz;
	centre+=vec3(cos(a)*spread,.21+seed.x*1.96*breath.x,sin(a)*spread);
	float size=(.81+.89*seed.y)*(.68+.58*breath.x);
	vec3 view=(VIEW_MATRIX*vec4(centre,1.)).xyz;
	envelope=smoothstep(.06,.42,breath.x)*smoothstep(.09,.54,-view.z);
	view.xy+=VERTEX.xy*size;
	POSITION=PROJECTION_MATRIX*vec4(view,1.);
}

void fragment() {
	vec2 p=UV-.5;
	vec2 flow=seed+vec2(.025*breath.y,.14*breath.y);
	float roll=texture(ash,p*.34+flow).r;
	float curl=texture(ash,p*.703+flow.yx*.41+roll*.26).r;
	float edge=length(p)+.21*(roll-.5)+.147*(curl-.5);
	float core=1.-smoothstep(.11,.47,edge);
	vec3 soot=mix(vec3(.071,.097,.109),vec3(.003,.006,.011),core);
	ALBEDO=OUTPUT_IS_SRGB?soot:soot*soot;
	ALPHA=core*envelope*(.57+.36*breath.x);
}
