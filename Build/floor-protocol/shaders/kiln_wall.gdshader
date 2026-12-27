shader_type spatial;
render_mode specular_schlick_ggx;
// Brick and joint are registered orthographically, including the returns
// round the porch. Each course keeps its height on every imported UV island.
uniform sampler2D clay : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D pointing : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D streak : repeat_enable, filter_linear_mipmap;
uniform vec3 origin;
uniform float wetness;
varying vec3 at;
varying vec3 face;

void vertex(){
	at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz-origin;
	face=MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment(){
	bool top=abs(face.y)>.69;
	vec3 xaxis=abs(face.x)>.69 ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
	vec3 yaxis=top ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	vec2 metres=vec2(dot(xaxis,at),dot(yaxis,at));
	vec2 uv=metres/vec2(2.50,2.556);
	vec3 fired=texture(clay,uv).rgb;
	vec3 relief=texture(pointing,uv).rgb;
	vec2 coat=texture(streak,metres*vec2(.239,.377)).rg-vec2(.68,.728);
	float wash=texture(streak,metres*vec2(1.71,.184)).r-.678;
	if (OUTPUT_IS_SRGB) fired*=fired;
	float iron=texture(streak,metres*vec2(.11,.068)).r-.68;
	float y=at.y-.035;
	float shelter=step(33.65,at.z)*step(16.8,at.x);
	float foot=1.-smoothstep(.052,.879,y+.64*coat.g+wash);
	float splash=1.-smoothstep(.028,.31,y+coat.g*.63-.28*wash);
	float eave=smoothstep(3.14,4.36,y+.39*wash);
	float high=1.-smoothstep(.82,.859,relief.b);
	float salt=smoothstep(.013,.162,coat.g+wash*.52)*(.11+.19*foot);
	float drunk=clamp(wetness*(1.-.77*shelter)*(.72+.41*foot+coat.g*1.14+wash*1.7),0.,1.);
	fired*=mix(vec3(.79,.968,1.1),vec3(1.13,.91,.73),clamp(.44+iron*3.8,0.,1.));
	fired=mix(fired,vec3(.45,.413,.318),salt);
	fired*=1.+1.47*coat.g+.53*wash-.15*eave-.19*foot-.23*drunk;
	fired*=mix(vec3(1.),vec3(.54,.69,.53),splash);
	fired*=1.-.116*high;
	float edge=smoothstep(.03,.49,y);
	vec2 slope=relief.rg*2.-1.;
	vec3 n=normalize(face+xaxis*slope.x*.923+yaxis*slope.y*.923);
	NORMAL=normalize(mat3(VIEW_MATRIX)*n);
	ROUGHNESS=clamp(.817+coat.r+.052*high-.305*drunk,.33,.985);
	SPECULAR=.24+.12*drunk;
	ALBEDO=OUTPUT_IS_SRGB ? sqrt(max(fired,vec3(0.))) : fired;
	AO=.83+.13*relief.b+.04*edge;
}
