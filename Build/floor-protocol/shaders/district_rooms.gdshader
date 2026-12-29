shader_type spatial;
#include "res://shaders/paving_joint.gdshaderinc"

uniform sampler2D source_texture : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tooth : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.);
uniform vec3 map_origin;
uniform vec2 sill;
uniform vec2 pitch;
uniform vec2 atlas_edge;
uniform float count;
uniform float hone;
uniform float satin;
uniform bool boards;
varying vec2 here;

void vertex() {
	here=(mat3(MODEL_MATRIX)*VERTEX).xz+(MODEL_MATRIX[3].xz-map_origin.xz);
}

void fragment() {
	vec2 p=here-sill;
	vec2 pixel=fwidth(p);
	vec2 dx=dFdx(p),dy=dFdy(p);
	vec2 grid=p/pitch;
	if (boards) grid.x+=fract(floor(grid.y)*.381966);
	vec2 id=floor(grid);
	vec2 part=fract(grid);
	vec3 roll=fract(id.xyx*vec3(.173,.149,.117));
	roll+=dot(roll,roll.zxy+19.71);
	vec2 seed=fract((roll.xx+roll.yz)*roll.zy);
	vec2 uv;
	if (boards) {
		// Stagger the butt joints. Pick a different length of the original
		// timber for each board, always running with the grain.
		uv=part*vec2(1.,.125)+seed;
		dx*=vec2(1.,.125)/pitch;
		dy*=vec2(1.,.125)/pitch;
	} else {
		// Skip the dark baked borders of the low resolution scan; one
		// physical joint replaces both of the neighbouring painted lines.
		vec2 trim=clamp(.054+pixel*.38/pitch,vec2(.054),vec2(.14));
		uv=atlas_edge+(id+mix(trim,1.-trim,part))/count;
		dx/=pitch*count;
		dy/=pitch*count;
	}
	vec3 base=textureGrad(source_texture,uv,dx,dy).rgb;
	vec3 soft=textureGrad(source_texture,uv,dx*3.6,dy*3.6).rgb;
	base=mix(base,soft,hone)*tint.rgb;
	float seam,rim,wear;
	vec2 slope=joint_profile(part,pixel,pitch,seam,rim,wear);
	vec2 grain=texture(tooth,here*.83).rg-vec2(.608,.641);
	float close=1.-smoothstep(.012,.071,max(pixel.x,pixel.y));
	float tone=1.+(.056*(seed.x-.5)+.23*grain.x)*close;
	tone*=1.-.39*seam+.07*rim-.031*wear;
	ALBEDO=base*(OUTPUT_IS_SRGB ? sqrt(tone) : tone);
	slope=slope*.76+grain*.103*close;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y));
	ROUGHNESS=satin+.13*seam+.16*grain.y-.055*rim;
	SPECULAR=.32;
}
