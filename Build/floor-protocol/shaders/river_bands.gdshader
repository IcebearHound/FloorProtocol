shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D scenes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Reversed carriage uses the same orientation of print relative to its reader.
uniform vec3 roll = vec3(0.0);

void fragment() {
	float row = floor(COLOR.r * 3. + .5);
	float chosen = step(.2,COLOR.g) * (1. - step(.12,abs(roll.x - COLOR.g)));
	float y = mix(row,roll.y,chosen);
	vec2 p = vec2(.006 + UV.x*.988,(y+.018+.964*UV.y)*.25);
	vec3 page = texture(scenes,p).rgb;
	vec2 edges = min(UV,1.-UV)*vec2(6.,1.);
	float shadow = smoothstep(.0,.078,min(edges.x,edges.y));
	float tube = smoothstep(.0,.08,edges.y) * (1.-.21*UV.y);
	float crease = 1. - .47*(1.-smoothstep(.0,.012,abs(fract(p.y*4.+.5)-.5)));
	page *= (.59+.41*shadow)*crease;
	vec3 shade = vec3(1.,.916,.789);
	ALBEDO = page*.74;
	ROUGHNESS = .41 + .15*(1.-shadow);
	SPECULAR = .22;
	EMISSION = page*shade*(.12+.28*tube)*(1.-.86*roll.z);
}
