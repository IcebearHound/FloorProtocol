shader_type spatial;
render_mode cull_disabled;

uniform sampler2D wardrobe : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec4 dye : source_color = vec4(1.);
uniform vec4 copy; // clock, height of feet, developing, rupture
varying float row;
varying float drift;
void vertex() {
	vec3 at=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	row=at.y-copy.y;
	float seam=fract(sin(floor(row*53.)*73.37)*46.38);
	drift=copy.w*step(.76,seam);
	float bow=smoothstep(.67,1.79,row);
	float shiver=(.042+copy.w*.27)*sin(copy.x*5.+row*7.1);
	vec3 shift=vec3((bow*shiver+drift*.122),copy.w*bow*.16,drift*.051);
	VERTEX+=(inverse(mat3(MODEL_MATRIX))*shift);
}
void fragment() {
	vec4 tex=texture(wardrobe,UV)*dye;
	float edge=fract(sin(floor(row*213.)*72.3)*63.82);
	if (tex.a<.16 || row>copy.z*2.27-edge*.18 || edge<copy.w*.47) { discard; }
	float low=.55+smoothstep(.2,1.63,row)*.34;
	float band=step(.71,fract(row*164.));
	vec3 print=tex.rgb*mix(vec3(.76,.92,.9),vec3(.11,.064,.063),copy.w)*low;
	ALBEDO=print;
	float line=pow(.5+.5*sin(row*4.-copy.x*3.7),18.);
	EMISSION=(band+.6*edge+.45*line)*vec3(.008,.019,.017)+drift*vec3(.21,.071,.038);
	ROUGHNESS=.67;
}
