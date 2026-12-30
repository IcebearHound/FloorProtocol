// Veranda weave sheet: 8 x 15 real strip bricks | fan, peonies | voile.
// Keep the metre grid independent of the atlas and use the uninterrupted
// gradients at the repeat. Under minification give the mip its own margin.
#include "res://shaders/residential_atlas.gdshaderinc"

uniform sampler2D weave : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

vec3 sample_piece(vec2 cell, vec2 p, vec2 dx, vec2 dy) {
	vec3 address=atlas_guard(p,abs(dx)+abs(dy),.006);
	float rate=address.z*.5;
	return textureGrad(weave,(cell+address.xy)*.5,dx*rate,dy*rate).rgb;
}

// Offset the water marks only by whole bricks. This breaks up the repeated
// stain without ever shifting a bed joint or sampling a second texture.
vec4 fired_clay(vec2 p, vec2 dx, vec2 dy) {
	vec3 distant=vec3(.555,.506,.432);
	vec2 uv=p*vec2(1.0/.96,-1.0/.90);
	vec2 sx=dx*vec2(1.0/.96,-1.0/.90);
	vec2 sy=dy*vec2(1.0/.96,-1.0/.90);
	float broad=max(length(sx),length(sy));
	if (broad>=.115) return vec4(distant,0.);
	vec2 layout_size=vec2(8.,15.);
	vec2 brick_uv=uv*layout_size;
	vec2 group_id=floor(brick_uv/vec2(4.,8.));
	vec2 index=fract(vec2(dot(group_id,vec2(.755,.57)),dot(group_id,vec2(-.414,.309))));
	vec2 shifted=uv+floor(index*layout_size)/layout_size;
	vec3 coat=sample_piece(vec2(0.),fract(shifted),sx,sy);
	if (OUTPUT_IS_SRGB) coat*=coat;
	// The clamped outside edge of the scan needs the same 3.6 mm
	// pointing as the inboard joints. Alpha carries the recess to A01.
	vec2 px=max(.5*(abs(dx)+abs(dy)),vec2(.0001));
	vec2 edge=abs(fract(brick_uv+.5)-.5)*vec2(.12,.06);
	vec2 line=1.-smoothstep(vec2(.0018)-px,vec2(.0018)+px,edge);
	line*=min(vec2(1.),vec2(.0024)/px);
	float joint=max(line.x,line.y);
	coat=mix(coat,min(coat,vec3(.145,.132,.109)),.81*joint);
	float fine=1.-smoothstep(.032,.115,broad);
	return vec4(mix(distant,coat,fine),joint*fine);
}
