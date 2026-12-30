// Veranda weave sheet: 8 x 15 real strip bricks | fan, peonies | voile.
// Keep the metre grid independent of the atlas and use the uninterrupted
// gradients at the repeat. Under minification give the mip its own margin.
uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

vec3 sample_piece(vec2 cell, vec2 p, vec2 dx, vec2 dy) {
	vec2 guard=clamp((abs(dx)+abs(dy))*.89,vec2(.006),vec2(.24));
	vec2 coord=clamp(p,guard,vec2(1.)-guard);
	return textureGrad(weave,(cell+coord)*.5,dx*.5,dy*.5).rgb;
}

vec3 fired_clay(vec2 p, vec2 dx, vec2 dy) {
	vec2 uv=p*vec2(1.0/.96,-1.0/.90);
	vec2 sx=dx*vec2(1.0/.96,-1.0/.90);
	vec2 sy=dy*vec2(1.0/.96,-1.0/.90);
	vec3 coat=sample_piece(vec2(0.),fract(uv),sx,sy);
	if (OUTPUT_IS_SRGB) coat*=coat;
	float broad=max(length(sx),length(sy));
	return mix(coat,vec3(.555,.506,.432),smoothstep(.032,.115,broad));
}
