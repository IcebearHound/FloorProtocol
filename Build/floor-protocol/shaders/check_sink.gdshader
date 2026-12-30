shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Two independent prints registered to the same drafting grid. Move the
// slabs, not the case: keep the lintel, papers' borders and street still.
uniform sampler2D original : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D later : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float travel : hint_range(0.,1.) = 0.;
uniform float backlight = .28;

float remap_row(float y, vec3 seam, vec3 target) {
	if (y<=seam.x) return y*target.x/seam.x;
	if (y<=seam.y) return mix(target.x,target.y,(y-seam.x)/(seam.y-seam.x));
	if (y<=seam.z) return mix(target.y,target.z,(y-seam.y)/(seam.z-seam.y));
	if (y<801.) return mix(target.z,801.,(y-seam.z)/(801.-seam.z));
	return y;
}

void fragment() {
	vec3 was=vec3(447.,600.,760.);
	vec3 now=vec3(445.,563.,674.);
	vec3 floor_line=mix(was,now,travel);
	float y=UV.y*827.;
	vec2 uv_a=vec2(UV.x,remap_row(y,floor_line,was)/827.);
	vec2 uv_b=vec2(UV.x,remap_row(y,floor_line,now)/827.);
	vec3 a=texture(original,uv_a).rgb;
	vec3 b=texture(later,uv_b).rgb;
	float extra=smoothstep(floor_line.z-1.,floor_line.z+4.,y);
	float reveal=mix(smoothstep(.31,.76,travel),smoothstep(.04,.27,travel),extra);
	vec3 pigment=mix(a,b,reveal)*COLOR.rgb;
	ALBEDO=pigment;
	ROUGHNESS=.528;
	SPECULAR=.19;
	EMISSION=pigment*backlight;
}
