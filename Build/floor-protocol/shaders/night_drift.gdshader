shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 ink : source_color = vec4(1.);
uniform float rise = 2.;
uniform float speed = .065;
uniform float radius = .01;
uniform float stretch = 1.;
varying float intensity;

void vertex() {
	float a=INSTANCE_CUSTOM.r;
	float t=fract(TIME*speed*(.72+INSTANCE_CUSTOM.g*.53)+a);
	float phase=t*6.283+INSTANCE_CUSTOM.b*20.;
	vec3 offset=vec3(.22*sin(phase),rise*(t-.5),.08*cos(phase*2.));
	vec4 center=MODELVIEW_MATRIX*vec4(offset,1.);
	center.xy+=VERTEX.xy*vec2(1.,stretch)*radius*(.71+INSTANCE_CUSTOM.a);
	POSITION=PROJECTION_MATRIX*center;
	intensity=smoothstep(0.,.19,t)*(1.-smoothstep(.64,1.,t))*smoothstep(.38,.97,-center.z);
}

void fragment() {
	float core=1.-smoothstep(.04,.5,length(UV-.5));
	ALBEDO=ink.rgb;
	ALPHA=intensity*core*ink.a;
}
