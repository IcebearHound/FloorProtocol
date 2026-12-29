shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// One sheet through all four junctions, the stretched road modules and the
// crescent-shaped gutters. The paint and the rain pass stay independent.
uniform vec3 map_origin;
uniform vec4 axes;
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fines : filter_linear_mipmap, repeat_enable;
varying vec2 metres;

void vertex() {
	metres=(MODEL_MATRIX*vec4(VERTEX,1.)).xz-map_origin.xz;
}

void fragment() {
	vec2 p=metres;
	vec2 distance_to_axis=min(abs(p-axes.xy),abs(p-axes.zw));
	float lane=min(distance_to_axis.x,distance_to_axis.y);
	float straight=smoothstep(2.8,5.8,max(distance_to_axis.x,distance_to_axis.y));
	vec2 wear=texture(fines,p.yx*vec2(.075,.053)).rg-vec2(.608,.641);
	// Two softly burnished wheel paths per lane; fade them out where
	// traffic turns. Let silt collect in the last handspan by the curb.
	float tyre=abs(abs(lane-1.5+wear.g*.32)-.73);
	float polish=straight*(1.-smoothstep(.04,.28,tyre));
	float gutter=1.-smoothstep(.04,.27,abs(lane-3.+wear.x*.43));
	vec2 uv=p*.32;
	vec3 stone=texture(aggregate,uv).rgb;
	vec2 slope=texture(relief,uv).rg*2.-1.;
	float cast=clamp(1.04+wear.x*1.32-.13*polish-.21*gutter,.66,1.28);
	ALBEDO=stone*(OUTPUT_IS_SRGB ? sqrt(cast) : cast);
	ROUGHNESS=clamp(.823+wear.g*.45-.078*polish+.042*gutter,.66,.94);
	SPECULAR=.31;
	float close=1.-smoothstep(.012,.084,length(fwidth(p)));
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,-slope.y)*(.26*close));
}
