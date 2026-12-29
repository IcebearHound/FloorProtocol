shader_type spatial;
// The same sodium pole and red shelter reflect in every 14-metre stretch.
// Object-local coordinates make the wet glints continuous during rebasing.
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
uniform float passing = 0.0;
varying vec2 at;
void vertex() {
	at = VERTEX.xz;
}
void fragment() {
	vec2 p=at;
	vec3 tooth=texture(stone,p*vec2(.48,3.0/14.)).rgb;
	float fine=texture(stone,p*vec2(5.,22./14.)).g;
	float n=clamp((tooth.r+fine*.3)*1.8,0.,1.);
	vec2 drift=vec2(tooth.g-.27,fine-.31);
	vec2 a=p+drift*vec2(.42,1.7);
	float warm=exp(-abs(a.x+.72)*2.3-abs(a.y-2.10)*.52);
	float red=exp(-abs(a.x-2.16)*1.5-abs(a.y-1.13)*.37);
	float beam=exp(-abs(abs(a.x)-.88)*4.4);
	float stripe=smoothstep(.17,.48,n);
	vec3 spill=vec3(.87,.37,.094)*warm+vec3(1.,.058,.013)*red*.7+vec3(.8,.89,1.)*beam*passing;
	ALBEDO=vec3(.042,.055,.062)*(.44+.95*n);
	EMISSION=spill*(.07+.78*stripe)*(.31+fine*.99);
	ROUGHNESS=.13+.57*abs(fine-.39);
	METALLIC=.24;
	SPECULAR=.67;
}
