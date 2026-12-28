shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// The footing and the wind phase are identical at all three lens scales.
uniform float wetness;
uniform sampler2D pore : repeat_enable, filter_linear_mipmap;
varying vec3 paint;
varying vec3 normal_ws;
varying float flower;
varying float blade;
varying float light;

void vertex(){
	vec3 base=MODEL_MATRIX[3].xyz;
	float age=INSTANCE_CUSTOM.w;
	float drift=dot(base.xz,vec2(.62,-.34));
	float gust=sin(drift+TIME*1.3)*.68+sin(drift*2.9+TIME*3.31)*.32;
	float height=clamp(VERTEX.y,0.,1.);
	float sway=gust*(.047+.011*wetness)+.016*sin(TIME*2.14+age*7.27);
	sway+=.048*(age-.5);
	VERTEX.xz+=height*height*vec2(sway,.48*sway+.042*(.5-age));
	VERTEX.y-=wetness*.023*height*height;
	flower=step(.8,COLOR.a);
	blade=step(.3,COLOR.a)*(1.-flower);
	light=height;
	vec3 ink=COLOR.rgb;
	if(flower>.5) {
		vec3 petal=INSTANCE_CUSTOM.rgb;
		ink=mix(petal,vec3(1.,.933,.816),COLOR.g)*COLOR.r;
	} else {
		ink*=vec3(.97+.12*age,1.,.958+.111*age);
	}
	paint=pow(max(vec3(.001),ink),vec3(2.13));
	// The lower pairs sit under all the leaves above them.
	paint*=mix(.28,1.,smoothstep(.05,.82,height));
	normal_ws=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
	float fine=1.-smoothstep(.019,.294,max(fwidth(UV.x),fwidth(UV.y)));
	float ribs=abs(UV.x);
	float spine=(1.-smoothstep(.013,.076,ribs))*blade;
	float fibre=sin(ribs*8.24-42.6*UV.y);
	float vein=sin((ribs+.143*UV.y)*26.71);
	float speck=texture(pore,vec2(UV.x*.21,UV.y*.43)).g-.728;
	float relief=(spine*.446+.113*fibre*blade+vein*.075*flower+1.74*speck)*fine;
	float rim=pow(ribs,3.)*.104*flower;
	vec3 colour=paint*(1.+relief+rim)*(.954-.17*wetness+.099*light);
	ALBEDO=OUTPUT_IS_SRGB ? .90*sqrt(max(vec3(0.),colour)) : colour;
	vec3 n=normalize(normal_ws);
	n=normalize(n+vec3(.0,.153,0.));
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	if(NORMAL.z<-.02) NORMAL=-NORMAL;
	BACKLIGHT=ALBEDO*(flower*.32+blade*.175);
	ROUGHNESS=.718-.196*wetness+.066*flower;
	SPECULAR=.19+.149*wetness;
}
