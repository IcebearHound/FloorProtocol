shader_type spatial;
uniform sampler2D source_texture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D quarry : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D shade : repeat_disable, filter_linear_mipmap;
uniform vec4 region;
void fragment() {
	// Retain the neighbourhood's metre tiles and material atlas. Derive
	// gradients *before* wrapping across a joint: otherwise a row of dots
	// is lit from a distant atlas mip, especially on the long walk home.
	vec2 p=UV;
	vec2 g=p*vec2(1./3.,.333327);
	vec2 uv=vec2(g.x,.665663+clamp(fract(p.y),.004,.996)*.333327);
	vec3 base=textureGrad(source_texture,uv,dFdx(g),dFdy(g)).rgb;
	vec3 chalk=texture(quarry,p*.27).rgb;
	float ao=texture(shade,(p-region.xy)/region.zw).r;
	if (OUTPUT_IS_SRGB) { base*=base; chalk*=chalk; }
	vec2 gap=.5-abs(fract(p)-.5);
	vec2 grout=1.-smoothstep(vec2(.001),vec2(.004)+fwidth(p)*.45,gap);
	grout*=1.-smoothstep(vec2(.008),vec2(.05),fwidth(p));
	// Cool tide marks on the traffic side of the stone, grass and
	// footings share a root shadow map in the survey coordinate system.
	vec3 slab=base*(vec3(.72,.724,.78)+chalk*.48)*(1.-ao*.79);
	slab*=1.-.38*max(grout.x,grout.y);
	ALBEDO=OUTPUT_IS_SRGB ? .925*sqrt(slab) : slab;
	ROUGHNESS=.81+chalk.r*.12;
}
