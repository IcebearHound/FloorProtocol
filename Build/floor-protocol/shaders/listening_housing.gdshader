shader_type spatial;
render_mode cull_back;
uniform vec3 enamel:source_color;
uniform vec3 half_extent;
uniform float rim;
varying vec3 p;
varying float edge;

float grain(vec3 v) {
	v=fract(v*vec3(.1417,.1631,.1523)); v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
void vertex() {
	vec3 q=clamp(VERTEX,rim-half_extent,half_extent-rim);
	vec3 n=normalize(VERTEX-q);
	VERTEX=q+n*rim; NORMAL=n;
	edge=1.-max(abs(n.x),max(abs(n.z),abs(n.y)));
	p=VERTEX;
}
void fragment(){
	float dust=grain(floor(p*210.));
	float wear=grain(floor(p*79.));
	float stain=grain(floor(p*36.));
	float value=.81+.17*dust+.075*wear+.035*stain;
	ALBEDO=mix(enamel*value,vec3(.08,.056,.034),smoothstep(.22,.37,edge*wear)*.9);
	ROUGHNESS=.62+dust*.23;
}
