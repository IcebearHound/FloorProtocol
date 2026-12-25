shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D programme : source_color, filter_linear;
uniform vec2 origin;
uniform vec2 extent;
uniform bool powered=false;
varying vec2 screen_uv;

void vertex(){
	screen_uv=vec2(1.0)-(VERTEX.xz-origin)/extent;
}
void fragment(){
	vec2 sample_uv=screen_uv;
	sample_uv.x=(sample_uv.x-0.5)*1.75/(4.0/3.0)+0.5;
	// A soft reflected band moves with the viewer across the smoked glass.
	// Keep it off the transmitted picture, especially captions and forms.
	float angle=abs(dot(normalize(VIEW),normalize(NORMAL)));
	float streak=screen_uv.x+0.25*screen_uv.y+VIEW.x*0.64;
	float sky=(1.0-smoothstep(0.19,0.3,abs(streak-0.34))) * (1.0-screen_uv.y);
	vec3 glass=vec3(0.034,0.044,0.052) + vec3(0.113,0.136,0.15)*(sky*0.36+pow(1.0-angle,2.0));
	vec3 tint=OUTPUT_IS_SRGB?glass:glass*glass;
	if (powered) {
		tint=(sample_uv.x<0.0 || sample_uv.x>1.0)?tint*0.38:texture(programme,sample_uv).rgb;
	}
	ALBEDO=tint;
}
