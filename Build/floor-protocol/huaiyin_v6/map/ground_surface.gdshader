shader_type spatial;
#include "res://shaders/wet_walk.gdshaderinc"

uniform sampler2D source_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float meters_per_repeat = 3.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float variation = 0.0;
uniform float saturation = 1.0;

// 0 lawn, 1 brick, 2 dressed granite, 3 service concrete, 4 asphalt,
// 5 the authored bay markings and tyre wear on the shop parking sheet.
uniform int finish = 0;
varying vec3 here;
varying vec3 bearing;

void vertex() {
	here=mat3(MODEL_MATRIX)*VERTEX+(MODEL_MATRIX[3].xyz-map_origin);
	bearing=MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	bool top=bearing.y>.5;
	float run=abs(bearing.x)>abs(bearing.z) ? here.z : here.x;
	vec2 p=top ? here.xz : vec2(run,-here.y);
	vec2 uv=p/meters_per_repeat;
	vec2 world_dx=dFdx(p),world_dy=dFdy(p);
	vec2 dx=world_dx/meters_per_repeat,dy=world_dy/meters_per_repeat;
	vec2 pixel=abs(world_dx)+abs(world_dy);
	vec2 slope=vec2(0.);
	float seam=0.,rim=0.,wear=0.;
	float rough=.82;
	vec3 base;
	if (finish==0) {
		// A second, rotated span breaks the four metre lawn repeat. Turf
		// stays matte, including the feathered shoulders at the road ends.
		vec2 tuft=mat2(vec2(.54,.24),vec2(-.24,.54))*uv;
		base=mix(texture(source_texture,uv).rgb,texture(source_texture,tuft).rgb,.32);
		base=mix(vec3(dot(base,vec3(.2126,.7152,.0722))),base,saturation);
		float broad=sin(p.x*.047+sin(p.y*.063))*sin(p.y*.039);
		base*=1.+variation*broad;
		rough=.95;
	} else if (finish==2) {
		// The photograph is two square blocks, not a square tile. Cut
		// inside its heavy black border and align the bevel to each edge.
		vec2 grid=uv*2.;
		vec2 part=fract(grid);
		vec2 guard=clamp(.028+.38*fwidth(grid),vec2(.028),vec2(.12));
		vec2 face=vec2(floor(grid.x),0.)+mix(guard,1.-guard,part);
		vec2 sheet=face*vec2(.5,1.);
		vec2 scale=vec2(1.,2.);
		base=textureGrad(source_texture,sheet,dx*scale,dy*scale).rgb;
		vec3 honed=textureGrad(source_texture,sheet,dx*scale*5.,dy*scale*5.).rgb;
		base=mix(base,honed,.59);
		slope=joint_profile(part,pixel,vec2(meters_per_repeat*.5),seam,rim,wear);
		rough=.68+.09*seam;
	} else if (finish==5 || (finish==4 && here.y>.9)) {
		// Do not project metre UVs over the bay paint or over the
		// sign hardware which shares the diner's asphalt material.
		base=texture(source_texture,UV).rgb;
		rough=finish==5 ? .75 : .94;
	} else if (finish==1) {
		// Preserve the herringbone and its grout, not the noisy pixels
		// in the scan. Filter in the long direction at a grazing angle.
		base=textureGrad(source_texture,uv,dx,dy).rgb;
		base=mix(base,textureGrad(source_texture,uv,dx*3.7,dy*3.7).rgb,.42);
		rough=.77;
	} else {
		vec2 grain_uv=mat2(vec2(.62,.53),vec2(-.53,.62))*uv;
		base=mix(texture(source_texture,uv).rgb,texture(source_texture,grain_uv).rgb,.34);
		rough=finish==4 ? .83 : .79;
	}
	base*=tint.rgb;
	if (finish!=0 && top && here.y<.74 && dressed) {
		vec2 grain;
		float bleed=water_table(p,world_dx,world_dy,grain);
		vec4 pools=rain_pool(here,CAMERA_POSITION_WORLD-map_origin,pixel,grain,bleed+grain.x*.31+.034*wear);
		float cast=clamp(1.+.84*bleed+grain.x*.55,.86,1.16);
		cast*=(1.-.41*seam+.081*rim)*(1.-pools.a*.48);
		base*=OUTPUT_IS_SRGB ? sqrt(cast) : cast;
		slope+=grain*.16*(1.-smoothstep(.008,.07,max(pixel.x,pixel.y)));
		slope*=1.-pools.a*.57;
		rough=mix(rough+.23*grain.y,.21,pools.a);
		EMISSION=pools.rgb;
		NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y));
	}
	ALBEDO=base;
	ROUGHNESS=rough;
	SPECULAR=.37;
}
