shader_type spatial;
uniform sampler2D archive_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 paper_size = vec2(.31,.25);
varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	local_point=VERTEX;
	local_normal=NORMAL;
}
void fragment() {
	// Project the alternate paper asset once across the preserved archive cover.
	vec2 paper_uv=vec2(local_point.x/paper_size.x+.5,local_point.z/paper_size.y+.5);
	vec3 paper=texture(archive_texture,clamp(paper_uv,vec2(0.0),vec2(1.0))).rgb;
	float face=smoothstep(.65,.90,abs(local_normal.y));
	ALBEDO=mix(vec3(.35,.30,.21),paper*.88,face);
	ROUGHNESS=.95;
	METALLIC=0.0;
}
