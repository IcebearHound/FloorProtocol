shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The planting terrain carries metre coordinates, not normalised UVs.
uniform sampler2D turf : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D litter : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D cover : repeat_disable, filter_linear_mipmap;
uniform vec4 region;
varying float undulation;
void vertex() { undulation=COLOR.r; }
void fragment() {
	vec2 r=mat2(vec2(.8,.6),vec2(-.6,.8))*UV;
	vec3 blade=texture(turf,UV*.67).rgb;
	vec3 dry=texture(litter,vec2(.19,.24)*r).rgb;
	float variation=texture(turf,r*.065).g;
	if (OUTPUT_IS_SRGB) {
		blade*=blade;
		dry*=dry;
		variation*=variation;
	}
	float shade=texture(cover,(UV-region.xy)/region.zw).r;
	float hot=smoothstep(.11,.25,variation);
	vec3 straw=blade*vec3(.70,.73,.72);
	vec3 grass=mix(straw*vec3(.57,.71,.76),straw*vec3(1.11,1.02,.8),hot);
	vec3 compost=dry*vec3(.68,.89,.95)+vec3(.022,.026,.019);
	float roots=clamp(.10+.73*shade+.32*(1.-hot),0.,.82);
	vec3 turf_albedo=mix(grass,compost,roots)*undulation*(1.-shade*.49);
	ALBEDO=OUTPUT_IS_SRGB ? .75*sqrt(max(turf_albedo,vec3(0.))) : turf_albedo;
	ROUGHNESS=.96; SPECULAR=.17;
}
