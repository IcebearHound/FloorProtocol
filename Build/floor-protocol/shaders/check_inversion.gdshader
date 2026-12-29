shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx;

// The room seen *in* the spill is the other floor of the observation
// well. A reflected ray nudges the image as the witness changes sides.
uniform sampler2D queue : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D beads : filter_linear_mipmap, repeat_enable;
uniform bool overhead = true;
uniform float tide = 0.;
uniform float clock = 0.;
uniform float bleed = 0.;
varying vec3 ray;

void vertex(){
	ray = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz - CAMERA_POSITION_WORLD;
}

vec3 wave(vec2 q,float age) {
	float len=length(q);
	float dist=len-age*.578;
	float w=exp(-26.*dist*dist)*(1.-smoothstep(.4,1.,age))*smoothstep(.0,.09,age);
	return vec3(q/max(len,.004)*w*sin(63.*dist),w*(.49+.49*cos(63.*dist)));
}

void fragment() {
	vec2 p=UV-.5;
	vec2 map=p*vec2(1.,.81);
	vec2 offset=vec2(clock*.014,-clock*.023);
	float film=texture(beads,UV*1.26+offset).r;
	vec2 film2=texture(beads,UV*3.76-offset*1.49).rg;
	float boundary=length(map)+.018*sin(28.*p.x-7.*p.y)+.021*cos(19.*p.y-8.*p.x)
		+.134*(film-.5)+.048*(film2.r-.52);
	float a=tide*.418-boundary;
	if (a<-.01) discard;
	vec3 rings=wave(map-vec2(-.164,.087),fract(clock*.65+.71))
		+wave(map-vec2(.148,-.108),fract(clock*.786+.29))
		+wave(map-vec2(-.081,-.119),fract(clock*.517))
		+wave(map-vec2(.191,.063),fract(clock*.927));
	rings+=wave(map,clamp(bleed*.59,0.,1.))*2.;
	vec2 distort=.0165*rings.xy+.014*(film2-.5);
	vec2 lens=.5+map*1.22+distort+.086*normalize(ray).xz;
	vec3 reflection=texture(queue,lens).rgb;
	float rim=1.-smoothstep(.002,.015,abs(a));
	float fr=pow(1.-abs(normalize(ray).y),3.);
	vec3 tint = overhead ? vec3(.078,.118,.172) : vec3(.049,.041,.038);
	vec3 image = overhead ? reflection*vec3(.39,.578,.873) : tint;
	ALBEDO = tint*.5+image*.19;
	EMISSION=image*(.67+.38*fr)+vec3(.34,.53,.753)*(.163*rim+.194*rings.z+.14*fr);
	if (!FRONT_FACING) NORMAL=-NORMAL;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(distort.x,0.,distort.y)*7.);
	ROUGHNESS=.107+film*.137;
	SPECULAR=.95;
	METALLIC=.287;
	ALPHA=smoothstep(-.009,.006,a)*smoothstep(.005,.21,tide)*(overhead ? .92 : .69);
}
