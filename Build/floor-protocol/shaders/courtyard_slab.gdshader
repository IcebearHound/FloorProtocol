shader_type spatial;
#include "res://shaders/street_stone.gdshaderinc"

uniform sampler2D quarry : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D windfall : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D shade : repeat_disable, filter_linear_mipmap;
uniform vec4 region;
varying vec3 here;

void vertex() {
	here=mat3(MODEL_MATRIX)*VERTEX+(MODEL_MATRIX[3].xyz-map_origin);
}

void fragment() {
	vec2 p=here.xz;
	vec2 dx=dFdx(p),dy=dFdy(p);
	vec2 slope,grain;
	float level,rough;
	vec3 slab=street_stone(p,dx,dy,slope,rough,grain,level);
	float ao=texture(shade,(p-region.xy)/region.zw).r;
	vec3 chalk=texture(quarry,p*.174).rgb;
	if (OUTPUT_IS_SRGB) chalk*=chalk;
	slab*=1.+(chalk-vec3(.44,.49,.46))*.15;
	slab*=mix(vec3(1.),vec3(.247,.259,.208),ao);

	// The wind leaves pockets of litter, not a repeating leaf carpet. Reuse
	// the same albedo and alpha for the leaf's lifted, soft contact edge.
	vec2 scatter=mat2(vec2(.7826,.6225),vec2(-.6225,.7826))*p*.742;
	vec3 roll=paving_seed(floor(scatter)+vec2(.33,8.2));
	vec2 leaf=fract(scatter)-.5;
	vec2 gx=dFdx(scatter), gy=dFdy(scatter);
	float coverage=0.;
	if (roll.z<.117+min(.49,ao*.96)) {
		if (roll.x>.5) {leaf=leaf.yx;gx=gx.yx;gy=gy.yx;}
		vec2 scale=vec2(roll.y>.5 ? 1.:-1.,fract(roll.x*2.)>.5 ? 1.:-1.)*(1.14+roll.y*.34);
		vec2 at=leaf*scale+.5;
		gx*=scale;
		gy*=scale;
		vec4 flake=textureGrad(windfall,at,gx,gy);
		float foot=textureGrad(windfall,at+vec2(.003,.004),gx*1.7,gy*1.7).a;
		if (OUTPUT_IS_SRGB) {flake.rgb*=flake.rgb;}
		coverage=flake.a;
		slab=mix(slab*(1.-foot*.64),flake.rgb*(.91-.56*ao),coverage);
	}
	rough=mix(rough,.55,coverage);
	EMISSION=wet_stone(here,CAMERA_POSITION_WORLD-map_origin,abs(dx)+abs(dy),grain,level,coverage,slab,slope,rough);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y)*(1.-coverage));
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(slab) : slab;
	ROUGHNESS=rough;
	SPECULAR=.37;
}
