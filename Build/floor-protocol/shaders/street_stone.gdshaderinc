#include "res://shaders/wet_walk.gdshaderinc"
uniform sampler2D source_texture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mineral : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

vec3 paving_seed(vec2 id) {
	vec3 n=fract(id.xyx*vec3(.16731,.15747,.22101));
	n+=dot(n,n.yzx+19.73);
	return fract((n.xxy+n.yzz)*n.zyx);
}

// One metre grid from the street corners right through the garden gates.
// Work in linear colour until the court has laid down shade and leaves.
vec3 street_stone(vec2 p, vec2 dx, vec2 dy, out vec2 slope, out float rough, out vec2 grain, out float level) {
	vec2 pixel=abs(dx)+abs(dy);
	vec2 part=fract(p);
	vec3 seed=paving_seed(floor(p))-.5;
	// The atlas bakes wide rolled edges into each block. Use the interior
	// of each of its three faces, with a mip guard on the upper strip.
	vec2 guard=clamp(.032+pixel*.4,vec2(.032),vec2(.115));
	vec2 inner=mix(guard,1.-guard,part);
	vec2 uv=vec2(floor(p.x),2.)/3.+inner/3.;
	vec3 stone=textureGrad(source_texture,uv,dx/3.,dy/3.).rgb;
	if (OUTPUT_IS_SRGB) stone*=stone;

	float seam,rim,seam_wear;
	slope=joint_profile(part,pixel,vec2(1.),seam,rim,seam_wear);
	rough=.76+.07*seam-.04*rim;
	grain=vec2(0.);
	level=0.;
	if (dressed) {
		vec3 grit=textureGrad(aggregate,p*.522,dx*.575,dy*.575).rgb;
		if (OUTPUT_IS_SRGB) grit*=grit;
		vec2 pores=textureGrad(mineral,uv,dx/3.,dy/3.).rg;
		vec2 normal_xz=textureGrad(relief,uv,dx/3.,dy/3.).rg*2.-1.;
		float bleed=water_table(p,dx,dy,grain);
		float silt=seam_wear*smoothstep(-.04,.08,bleed+seed.z*.048);
		stone=mix(stone,grit,.31)*(.91+.09*pores.x);
		stone*=clamp(1.+bleed*.73+grain.x*.23,.89,1.1);
		stone*=mix(vec3(1.),vec3(.79,.82,.71),silt);
		rough+=.17*(pores.y-.92)+grain.y*.19+.04*silt;
		slope+=(normal_xz*vec2(.19,-.19)+grain*.11)*(1.-smoothstep(.008,.07,max(pixel.x,pixel.y)));
		level=bleed+grain.x*.31+.016*seed.z+.034*seam_wear;
	}
	stone*=1.+(seed.x*.096+vec3(.079,.017,-.071)*seed.y)*(1.-smoothstep(.1,.6,max(pixel.x,pixel.y)));
	return stone*(1.-.41*seam+.081*rim);
}

// A film masks the fine relief first. Windfall can cover the stone but
// must not change the shape of the puddle it sits in.
vec3 wet_stone(vec3 at, vec3 eye, vec2 footprint, vec2 grain, float level, float cover,
		inout vec3 stone, inout vec2 slope, inout float rough) {
	if (!dressed || wetness<=.01) return vec3(0.);
	vec4 pools=rain_pool(at,eye,footprint,grain,level);
	float film=pools.a*(1.-cover*.79);
	stone*=1.-film*.48;
	rough=mix(rough,.21,film);
	slope*=1.-film*.57;
	return pools.rgb*(1.-cover);
}
