shader_type spatial;
render_mode unshaded, cull_disabled;
// A sodden silhouette gives way along the warp of the fabric. The umbrella
// is held shut above it and is the last part to go out.
uniform sampler2D fibre : repeat_enable, filter_linear_mipmap;
uniform float lift;
uniform float grade;
uniform bool pale;
varying vec3 point;

void vertex(){
	point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y+=.154*lift*lift*sin(18.*point.x+29.*point.z);
}
void fragment(){
	vec2 strand=vec2(2.32*point.x+1.85*point.z,.15*point.y);
	float wet=texture(fibre,strand).r;
	float salt=texture(fibre,point.xy*3.+point.zz).g;
	float edge=point.y-grade+.82*(wet-.38)+.416*(salt-.5)-3.21*lift;
	if(edge<-.09){discard;}
	float split=1.-smoothstep(.03,.16,abs(edge));
	vec3 dye=pale?vec3(.43,.41,.293):vec3(.473,.056,.019);
	ALBEDO=vec3(.007,.008,.012)*(.64+salt)+dye*split*(.61+.39*wet);
	if(OUTPUT_IS_SRGB){ALBEDO=pow(ALBEDO,vec3(.4545));}
}
