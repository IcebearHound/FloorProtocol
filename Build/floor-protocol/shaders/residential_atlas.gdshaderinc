// Coordinates and filter footprint in ONE panel, before the atlas scale.
// Clamping UV alone cannot keep an oblique anisotropic tap or a coarse
// trilinear mip out of the next household. At most half a cell per axis
// is useful, even when the entire frontage is less than a pixel wide.
vec3 atlas_guard(vec2 uv, vec2 span, float border) {
	float wide=max(span.x,span.y);
	float limit=min(wide,.35);
	vec2 inset=clamp(max(.9*span,vec2(.75*limit)),vec2(border),vec2(.5));
	return vec3(clamp(uv,inset,1.-inset),.35/max(.35,wide));
}
