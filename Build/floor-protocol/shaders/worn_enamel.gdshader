shader_type spatial;
uniform vec4 paint : source_color = vec4(.28,.36,.32,1.);
float hash(vec2 v) {
	vec3 p=fract(v.xyx*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float grime(vec2 x) {
	vec2 q=floor(x),s=smoothstep(vec2(0.),vec2(1.),fract(x));
	return mix(mix(hash(q),hash(q+vec2(1.,0.)),s.x),mix(hash(q+vec2(0.,1.)),hash(q+1.),s.x),s.y);
}
void fragment() {
	vec2 uv=UV;
	float stains=.6*grime(uv*18.)+.4*grime(uv*vec2(97.,12.));
	float dust=grime(uv*394.);
	vec2 edge=min(uv,1.-uv);
	float wear=.9*grime(uv*67.)+.33*dust-29.*min(edge.x,edge.y);
	float chip=smoothstep(.56,.66,wear);
	vec3 rust=mix(vec3(.08,.021,.006),vec3(.24,.18,.13),smoothstep(.64,.84,wear));
	ALBEDO=mix(paint.rgb*(.61+.59*stains+.16*dust),rust,chip);
	METALLIC=.14+.56*chip;
	ROUGHNESS=.59+.23*dust-.34*chip;
}
