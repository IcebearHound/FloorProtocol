shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, shadows_disabled;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform sampler2D silver : source_color, filter_linear_mipmap, repeat_enable;
uniform float ready = 0.;
uniform float eclipse = 0.;
void fragment() {
	vec2 q=vec2(1.-UV.x,UV.y);
	vec3 oxide=texture(silver,UV*vec2(1.12,3.41)).rgb;
	float edge=min(min(q.x,1.-q.x),min(q.y,1.-q.y)*3.);
	float eaten=(1.-smoothstep(0.,.036,edge))*(.61+smoothstep(.19,.63,oxide.g)*.39);
	vec3 tarnish=oxide*vec3(.073,.078,.075)+vec3(.008,.009,.007);
	vec3 room=texture(reflection,q).rgb*vec3(.83,.936,.933);
	vec3 surface=mix(tarnish*2.,room+tarnish*.38,ready*(1.-eaten));
	surface+=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.)*vec3(.021,.026,.03);
	ALBEDO=surface*(1.-eclipse*.86);
}