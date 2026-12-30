shader_type canvas_item;
render_mode unshaded, blend_mix;

// Four moving banks cross the lens from its edges. The middle is the
// very last patch of open air, and the first to clear on the other side.
uniform sampler2D ash : repeat_enable, filter_linear_mipmap;
uniform vec4 breath; // obscurity, event time, yaw, pitch
uniform float retreat;

void fragment() {
	vec2 p=UV*2.-1.;
	vec2 v=p;
	v.x*=SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x;
	float strength=breath.x;
	float clock=breath.y;
	vec2 pan=vec2(.17*breath.z,-.19*breath.w);
	vec2 advect=normalize(v+vec2(.0001))*(strength*.22+.057*clock);
	vec2 a=v*.227+pan+advect;
	vec2 curl=vec2(texture(ash,a).r,texture(ash,a.yx+.53).r)-.5;
	vec2 path=v*(.179+.09*strength)+pan+advect+curl*.41;
	float broad=texture(ash,path+vec2(.0,.049*clock)).r;
	float fine=texture(ash,path*1.91+curl*.29-vec2(.054*clock,.02*clock)).r;
	float soot=mix(broad,fine,.36);
	float rim=length(p*vec2(.92,.86));
	float column=1.5*strength+.51*rim+.79*(soot-.5)-.92;
	float opacity=smoothstep(-.27,.36,column);
	opacity=mix(opacity,1.,smoothstep(.78,.98,strength));
	opacity*=smoothstep(.0,.19,strength);
	float fringe=smoothstep(-.28,.036,column)*(1.-smoothstep(.04,.38,column));
	vec3 steel=mix(vec3(.12,.171,.19),vec3(.196,.121,.079),retreat);
	vec3 hue=vec3(.004,.006,.008)+steel*(fringe*.62+.07*soot)*(1.-strength);
	COLOR=vec4(hue,opacity);
}
